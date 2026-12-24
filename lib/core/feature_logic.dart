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
  /// Returns null when no amount or no debit/credit direction is read —
  /// callers must tell the user instead of failing silently.
  static ({double amount, bool isDebit, String payee, String source})?
      parsePaymentText(String text) {
    final t = text.replaceAll(',', '').trim();
    if (t.isEmpty) return null;
    final lower = t.toLowerCase();

    // Direction: explicit credit words win over generic "payment";
    // explicit debit words win over a stray "credited" (cashback lines).
    final strongDebit = RegExp(
            r'\b(debited|debit|paid|sent|spent|withdrawn|deducted|purchase[ds]?)\b')
        .hasMatch(lower);
    final strongCredit = RegExp(
            r'\b(credited|credit|received|deposited|refund(ed)?)\b')
        .hasMatch(lower);
    final weakDebit = RegExp(r'payment of|transferred|transfer to')
        .hasMatch(lower);
    final bool isDebit;
    if (strongDebit && !strongCredit) {
      isDebit = true;
    } else if (strongCredit && !strongDebit) {
      isDebit = false;
    } else if (strongDebit && strongCredit) {
      // Both present: whichever direction word comes first is the txn.
      final dAt = RegExp(r'debited|paid|sent|spent|withdrawn|deducted')
          .firstMatch(lower)!
          .start;
      final cAt = RegExp(r'credited|received|deposited|refund')
          .firstMatch(lower)!
          .start;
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
            r'\b(?:debited|credited|paid|sent|received|spent|deducted|transferred|withdrawn|deposited)(?:\s+(?:by|with|of|for))?\s+(?:rs\.?|inr|₹)?\s*([0-9]+(?:\.[0-9]{1,2})?)',
            caseSensitive: false),
        // Amt: 500 / Amount 500 / Txn amount 500
        RegExp(r'\b(?:amt|amount)\s*[:\-]?\s*(?:rs\.?|inr|₹)?\s*([0-9]+(?:\.[0-9]{1,2})?)',
            caseSensitive: false),
        // 500.00 debited / 500 credited
        RegExp(
            r'([0-9]+(?:\.[0-9]{1,2})?)\s*(?:rs\.?|inr)?\s+(?:debited|credited|deducted|deposited)\b',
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
                r'(?:paid to|sent to|transfer(?:red)? to|payment to|to|at|towards)\s+([A-Za-z][A-Za-z0-9 .&_-]{1,40}?)(?:\s+on\b|\s+via\b|\s+ref\b|\s+upi\b|\.|,|$)',
                caseSensitive: false),
          ]
        : [
            RegExp(
                r'(?:received from|credited by|from|by)\s+([A-Za-z][A-Za-z0-9 .&_-]{1,40}?)(?:\s+on\b|\s+via\b|\s+ref\b|\s+upi\b|\.|,|$)',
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
    final source = lower.contains('phonepe')
        ? 'PhonePe'
        : lower.contains('paytm')
            ? 'Paytm'
            : lower.contains('gpay') || lower.contains('google pay')
                ? 'Google Pay'
                : 'Bank/UPI';
    return (amount: amount, isDebit: isDebit, payee: payee, source: source);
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
