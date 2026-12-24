import 'bill_parser.dart';
/// Pure logic for v2 features. No Flutter dependencies; fully unit-tested.
class FeatureLogic {
  /// Salary-day period containing [now]: starts on salaryDay.
  static ({DateTime start, DateTime end}) period(DateTime now, int salaryDay) {
    final d = salaryDay.clamp(1, 28);
    var start = DateTime(now.year, now.month, d);
    if (now.day < d) start = DateTime(now.year, now.month - 1, d);
    final end = DateTime(start.year, start.month + 1, d);
    return (start: start, end: end);
  }

  static double safeToSpendPerDay(
      {required double budget,
      required double spent,
      required DateTime now,
      required DateTime periodEnd,
      double rollover = 0}) {
    final days = periodEnd.difference(DateTime(now.year, now.month, now.day)).inDays;
    final left = budget + rollover - spent;
    if (days <= 0) return left;
    return left / days;
  }

  static double rolloverAmount(double prevBudget, double prevSpent) =>
      prevBudget > prevSpent ? prevBudget - prevSpent : 0;

  static bool crossed80(double before, double after, double limit) =>
      limit > 0 && before < limit * 0.8 && after >= limit * 0.8;

  /// Equal split shares, remainder paise to first people.
  static Map<String, double> equalSplit(double amount, List<String> people) {
    if (people.isEmpty) return {};
    final paise = (amount * 100).round();
    final base = paise ~/ people.length;
    var rem = paise - base * people.length;
    return {
      for (final p in people) p: (base + (rem-- > 0 ? 1 : 0)) / 100,
    };
  }

  /// Net balances: positive = should receive, negative = should pay.
  static Map<String, double> splitBalances(
      List<({String paidBy, double amount, List<String> participants, Set<String> settled})>
          expenses) {
    final bal = <String, double>{};
    for (final e in expenses) {
      final shares = equalSplit(e.amount, e.participants);
      bal[e.paidBy] = (bal[e.paidBy] ?? 0) + e.amount;
      shares.forEach((p, share) {
        if (p != e.paidBy && e.settled.contains(p)) {
          // settled: payer already got share back, cancel both sides
          bal[e.paidBy] = bal[e.paidBy]! - share;
        } else {
          bal[p] = (bal[p] ?? 0) - share;
        }
      });
    }
    bal.removeWhere((_, v) => v.abs() < 0.005);
    return bal;
  }

  /// Simplify debts into minimum transfers (greedy).
  static List<({String from, String to, double amount})> simplifyDebts(
      Map<String, double> balances) {
    final debtors = balances.entries.where((e) => e.value < -0.005).toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    final creditors = balances.entries.where((e) => e.value > 0.005).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final d = debtors.map((e) => [e.key, -e.value]).toList();
    final c = creditors.map((e) => [e.key, e.value]).toList();
    final out = <({String from, String to, double amount})>[];
    var i = 0, j = 0;
    while (i < d.length && j < c.length) {
      final pay = (d[i][1] as double) < (c[j][1] as double)
          ? d[i][1] as double
          : c[j][1] as double;
      out.add((from: d[i][0] as String, to: c[j][0] as String, amount: _r2(pay)));
      d[i][1] = (d[i][1] as double) - pay;
      c[j][1] = (c[j][1] as double) - pay;
      if ((d[i][1] as double) < 0.005) i++;
      if ((c[j][1] as double) < 0.005) j++;
    }
    return out;
  }

  static double _r2(double v) => (v * 100).round() / 100;

  /// Udhaar: lent positive (they owe me), borrowed negative.
  static double udhaarBalance(
          List<({bool lent, double amount, double repaid})> entries) =>
      entries.fold(
          0.0, (s, e) => s + (e.lent ? 1 : -1) * (e.amount - e.repaid));

  static double netWorth(
          {required double assets,
          required double cardDue,
          required double emiLeft,
          required double borrowed}) =>
      assets - cardDue - emiLeft - borrowed;

  static double emiLeft(double monthly, int totalMonths, int paidMonths) =>
      monthly * (totalMonths - paidMonths).clamp(0, totalMonths);

  /// Safe calculator: numbers, + - * / ( ) . only.
  static double? evalExpression(String input) {
    final s = input.replaceAll('×', '*').replaceAll('÷', '/').replaceAll(',', '');
    if (!RegExp(r'^[0-9+\-*/(). ]+$').hasMatch(s)) return null;
    try {
      final tokens = _tokenize(s);
      final parser = _Parser(tokens);
      final v = parser.expr();
      if (!parser.atEnd || v.isNaN || v.isInfinite) return null;
      return _r2(v);
    } catch (_) {
      return null;
    }
  }

  static List<Object> _tokenize(String s) {
    final out = <Object>[];
    var i = 0;
    while (i < s.length) {
      final ch = s[i];
      if (ch == ' ') { i++; continue; }
      if ('+-*/()'.contains(ch)) { out.add(ch); i++; continue; }
      final m = RegExp(r'\d+(\.\d+)?').matchAsPrefix(s, i);
      if (m == null) throw const FormatException('bad');
      out.add(double.parse(m.group(0)!));
      i = m.end;
    }
    return out;
  }

  /// Parse UPI/bank SMS or notification text into a draft.
  /// Handles the formats Indian banks/UPI apps actually send, with or
  /// without a currency prefix:
  ///   "Rs.450 debited from A/c XX1234 to SWIGGY via UPI"
  ///   "A/c XX1234 debited by 500.00 on 24-12-26"
  ///   "You paid 500 to Ramesh via UPI" / "500.00 credited to your A/c"
  ///   "Amt: 1,250.50 spent at DMART. Avl Bal Rs.9,000" (balance ignored)
  ///   "Rs.250.00 Dr. from A/C XXXXXX1234 and Cr. to someshop@okbank.
  ///    Ref:111122223333. AvlBal:Rs999.00(2026:01:02 03:04:05) ...-BOB"
  ///    (abbreviated Dr./Cr.; the first one is the account direction,
  ///    the second is the other side — payee/ref/date are read too)
  /// Returns null when no amount or no debit/credit direction is read —
  /// callers must tell the user instead of failing silently.
  static ({
    double amount,
    bool isDebit,
    String payee,
    String source,
    String vpa,
    String ref,
    DateTime? date
  })? parsePaymentText(String text) {
    final t = text.replaceAll(',', '').trim();
    if (t.isEmpty) return null;
    final lower = t.toLowerCase();

    // Direction: explicit credit words win over generic "payment";
    // explicit debit words win over a stray "credited" (cashback lines).
    // Banks also abbreviate: "Dr. from A/C ... and Cr. to <vpa>" (debit)
    // and "Cr. to A/C ... and Dr. from <vpa>" (credit) — both
    // abbreviations appear, so the FIRST one is the account direction.
    final debitWords = RegExp(
        r'\b(debited|debit|dr|paid|sent|spent|withdrawn|deducted|purchase[ds]?)\b');
    final creditWords =
        RegExp(r'\b(credited|credit|cr|received|deposited|refund(ed)?)\b');
    final strongDebit = debitWords.hasMatch(lower);
    final strongCredit = creditWords.hasMatch(lower);
    final weakDebit = RegExp(r'payment of|transferred|transfer to')
        .hasMatch(lower);
    final bool isDebit;
    if (strongDebit && !strongCredit) {
      isDebit = true;
    } else if (strongCredit && !strongDebit) {
      isDebit = false;
    } else if (strongDebit && strongCredit) {
      // Both present: whichever direction word comes first is the txn.
      final dAt = debitWords.firstMatch(lower)!.start;
      final cAt = creditWords.firstMatch(lower)!.start;
      isDebit = dAt < cAt;
    } else if (weakDebit) {
      isDebit = true;
    } else {
      return null;
    }

    // Amount: currency amounts first (skipping balance amounts), then
    // bare amounts next to a direction/amount word.
    double? amount;
    bool isBalanceContext(int matchStart) {
      final from = matchStart > 28 ? matchStart - 28 : 0;
      final before = lower.substring(from, matchStart);
      return RegExp(r'bal(ance)?|avl|available|limit').hasMatch(before);
    }

    for (final m in RegExp(r'(?:rs\.?|inr|₹)\s*([0-9]+(?:\.[0-9]{1,2})?)',
            caseSensitive: false)
        .allMatches(t)) {
      if (isBalanceContext(m.start)) continue;
      amount = double.tryParse(m.group(1)!);
      if (amount != null && amount > 0) break;
      amount = null;
    }
    amount ??= () {
      final patterns = [
        // debited by 500 / credited with 500 / paid 500 / sent 500
        RegExp(
            r'\b(?:debited|credited|dr|cr|paid|sent|received|spent|deducted|transferred|withdrawn|deposited)(?:\s+(?:by|with|of|for))?\s+(?:rs\.?|inr|₹)?\s*([0-9]+(?:\.[0-9]{1,2})?)',
            caseSensitive: false),
        // Amt: 500 / Amount 500 / Txn amount 500
        RegExp(r'\b(?:amt|amount)\s*[:\-]?\s*(?:rs\.?|inr|₹)?\s*([0-9]+(?:\.[0-9]{1,2})?)',
            caseSensitive: false),
        // 500.00 debited / 500 credited
        RegExp(
            r'([0-9]+(?:\.[0-9]{1,2})?)\s*(?:rs\.?|inr)?\s+(?:debited|credited|dr|cr|deducted|deposited)\b',
            caseSensitive: false),
      ];
      for (final p in patterns) {
        for (final m in p.allMatches(t)) {
          if (isBalanceContext(m.start)) continue;
          final v = double.tryParse(m.group(1)!);
          if (v != null && v > 0 && v < 10000000) return v;
        }
      }
      return null;
    }();
    if (amount == null || amount <= 0) return null;

    var payee = '';
    final payeePatterns = isDebit
        ? [
            RegExp(
                r'(?:paid to|sent to|transfer(?:red)? to|payment to|to|at|towards)\s+([A-Za-z][A-Za-z0-9 .&_-]{1,40}?)(?:\s+on\b|\s+via\b|\s+ref\b|\s+upi\b|@|\.|,|$)',
                caseSensitive: false),
          ]
        : [
            RegExp(
                r'(?:received from|credited by|from|by)\s+([A-Za-z][A-Za-z0-9 .&_-]{1,40}?)(?:\s+on\b|\s+via\b|\s+ref\b|\s+upi\b|@|\.|,|$)',
                caseSensitive: false),
          ];
    for (final p in payeePatterns) {
      final m = p.firstMatch(t);
      if (m != null) {
        payee = m.group(1)!.trim();
        // "to your account" / "to A/c" is not a payee name.
        if (RegExp(r'^(your|a/c|account|the bank)\b', caseSensitive: false)
            .hasMatch(payee)) {
          payee = '';
        }
        if (payee.isNotEmpty) break;
      }
    }
    // Bank SMS names the other side only as a UPI id
    // ("Cr. to someshop.98765432@okbank") — derive the payee from it.
    // An explicit multi-word name in the text still wins.
    final vpa = _extractVpa(t);
    final vpaPayee = _payeeFromVpa(vpa);
    if (vpaPayee.isNotEmpty &&
        (payee.isEmpty ||
            (!payee.contains(' ') &&
                vpa.split('@').first.toLowerCase().startsWith(
                    payee.toLowerCase())))) {
      payee = vpaPayee;
    }
    return (
      amount: amount,
      isDebit: isDebit,
      payee: payee,
      source: _paymentSource(lower),
      vpa: vpa,
      ref: _extractRef(t),
      date: _extractSmsDate(t),
    );
  }

  static String _extractVpa(String t) =>
      RegExp(r'([A-Za-z0-9._-]{2,}@[A-Za-z]{2,}[A-Za-z0-9]*)')
          .firstMatch(t)
          ?.group(1) ??
      '';

  static String _extractRef(String t) =>
      RegExp(r'(?:ref(?:erence)?(?:\s*no)?|utr|rrn|txn(?:\s*id)?)\s*[:#-]?\s*([0-9]{6,})',
              caseSensitive: false)
          .firstMatch(t)
          ?.group(1) ??
      '';

  /// Date from an SMS tail: banks use "(yyyy:MM:dd HH:mm:ss)"; also
  /// accept the usual dd-MM-yyyy / dd/MM/yy forms.
  static DateTime? _extractSmsDate(String t) {
    DateTime? checked(int y, int m, int d) {
      if (m < 1 || m > 12 || d < 1 || d > 31) return null;
      final date = DateTime(y, m, d);
      return (date.year == y && date.month == m && date.day == d)
          ? date
          : null;
    }

    final isoLike =
        RegExp(r'(\d{4})[:/-](\d{1,2})[:/-](\d{1,2})').firstMatch(t);
    if (isoLike != null) {
      return checked(int.parse(isoLike.group(1)!),
          int.parse(isoLike.group(2)!), int.parse(isoLike.group(3)!));
    }
    final dmy =
        RegExp(r'\b(\d{1,2})[-/](\d{1,2})[-/](\d{2,4})\b').firstMatch(t);
    if (dmy != null) {
      var year = int.parse(dmy.group(3)!);
      if (year < 100) year += 2000;
      return checked(
          year, int.parse(dmy.group(2)!), int.parse(dmy.group(1)!));
    }
    return null;
  }

  /// Payee name from a UPI id's local part: drop trailing digit runs
  /// and separators ("someshop.12345678" -> "Someshop"). Masked ids
  /// ("******2718@...") and PSP names ("paytm.s123@...") yield nothing.
  static String _payeeFromVpa(String vpa) {
    if (vpa.isEmpty) return '';
    var local = vpa.split('@').first;
    local = local.replaceAll(RegExp(r'[0-9]+$'), '');
    local = local.replaceAll(RegExp(r'[._-]+'), ' ').trim();
    local = local.replaceAll(RegExp(r'\b[0-9]+\b'), '').trim();
    if (local.length < 2 || !RegExp(r'[A-Za-z]').hasMatch(local)) return '';
    final name = local
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => w.length <= 3
            ? w.toUpperCase()
            : '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
    const pspNames = {'paytm', 'phonepe', 'gpay', 'google pay', 'bhim', 'upi'};
    return pspNames.contains(name.toLowerCase()) ? '' : name;
  }

  static String _paymentSource(String lower) {
    if (RegExp(r'bank of baroda|bobsms|(^|[\s\-])bob\b').hasMatch(lower)) {
      return 'BOB';
    }
    return lower.contains('phonepe')
        ? 'PhonePe'
        : lower.contains('paytm')
            ? 'Paytm'
            : lower.contains('gpay') || lower.contains('google pay')
                ? 'Google Pay'
                : 'Bank/UPI';
  }

  /// Salvage what can be read from a *partial* bank/UPI SMS — e.g. the
  /// user copied from the middle, so the amount + debited/credited line
  /// at the start is missing but the payee UPI id, reference number and
  /// date/time tail are there:
  ///   "someshop.12345678@okbank. Ref:111122223333.
  ///    AvlBal:Rs999.00(2026:01:02 03:04:05). Not you? Call ...-BANK"
  /// Returns null when neither a UPI id nor a reference is present
  /// (nothing worth salvaging). The balance amount is never used as
  /// the transaction amount — the caller asks the user for it.
  static ({
    String payee,
    String vpa,
    String ref,
    DateTime? date,
    String source
  })? parsePartialPaymentText(String text) {
    final t = text.trim();
    if (t.isEmpty) return null;
    final lower = t.toLowerCase();

    final vpa = _extractVpa(t);
    final ref = _extractRef(t);
    if (vpa.isEmpty && ref.isEmpty) return null;

    final payee = _payeeFromVpa(vpa);
    final date = _extractSmsDate(t);
    final source = _paymentSource(lower);

    return (payee: payee, vpa: vpa, ref: ref, date: date, source: source);
  }

  static String dedupeKey(double amount, String payee, DateTime day) =>
      '${amount.toStringAsFixed(2)}|${payee.toLowerCase().trim()}|${day.year}-${day.month}-${day.day}';

  /// Receipt OCR (legacy entry point; full logic in BillParser).
  static ({double? amount, DateTime? date}) parseReceipt(String text) {
    final parsed = BillParser.parse(text);
    return (amount: parsed.amount, date: parsed.date);
  }

  static String upiSettleLink(
          {required String upiId, required String name, required double amount}) =>
      'upi://pay?pa=${Uri.encodeComponent(upiId)}&pn=${Uri.encodeComponent(name)}'
      '&am=${amount.toStringAsFixed(2)}&cu=INR';

  /// What a scan should write into the Add form for the tab the user is
  /// on ('expense' / 'income' / 'transfer'). The tab never changes: a
  /// received-money screenshot scanned on the Expense tab fills the
  /// expense form and says so in [warning], instead of silently
  /// switching tabs. [category] is the caller's guess (learned/seed),
  /// kept only when it exists in that tab's [categories]; transfers
  /// have no category. [toWallet] is set for transfers when the scanned
  /// name matches one of the user's wallets.
  static ({
    double? amount,
    String payee,
    DateTime? date,
    String paymentMode,
    String? category,
    String? toWallet,
    String warning,
  }) scanAutofill(
    ParsedBill bill, {
    required String tab,
    String? categoryGuess,
    List<String> categories = const [],
    List<String> wallets = const [],
    String fromWallet = '',
  }) {
    var warning = '';
    if (bill.kind == BillKind.upi && tab != 'transfer') {
      if (bill.isIncome && tab == 'expense') {
        warning = 'This screenshot looks like money received, but you are '
            'on the Expense tab. Switch to Income if that is wrong.';
      } else if (!bill.isIncome && tab == 'income') {
        warning = 'This screenshot looks like money paid, but you are '
            'on the Income tab. Switch to Expense if that is wrong.';
      }
    }
    String? toWallet;
    if (tab == 'transfer' && bill.merchant.isNotEmpty) {
      final merchant = bill.merchant.toLowerCase();
      for (final w in wallets) {
        if (w == fromWallet) continue;
        final name = w.toLowerCase();
        if (merchant.contains(name) || name.contains(merchant)) {
          toWallet = w;
          break;
        }
      }
    }
    return (
      amount: bill.amount,
      payee: bill.merchant,
      date: bill.date,
      paymentMode: bill.paymentMode,
      category: tab != 'transfer' &&
              categoryGuess != null &&
              categories.contains(categoryGuess)
          ? categoryGuess
          : null,
      toWallet: toWallet,
      warning: warning,
    );
  }
}

class _Parser {
  final List<Object> tokens;
  int pos = 0;
  _Parser(this.tokens);
  bool get atEnd => pos >= tokens.length;
  Object? get _peek => atEnd ? null : tokens[pos];
  double expr() {
    var v = term();
    while (_peek == '+' || _peek == '-') {
      final op = tokens[pos++];
      final r = term();
      v = op == '+' ? v + r : v - r;
    }
    return v;
  }

  double term() {
    var v = factor();
    while (_peek == '*' || _peek == '/') {
      final op = tokens[pos++];
      final r = factor();
      v = op == '*' ? v * r : v / r;
    }
    return v;
  }

  double factor() {
    final t = _peek;
    if (t == '-') { pos++; return -factor(); }
    if (t == '(') {
      pos++;
      final v = expr();
      if (_peek != ')') throw const FormatException('paren');
      pos++;
      return v;
    }
    if (t is double) { pos++; return t; }
    throw const FormatException('factor');
  }
}
