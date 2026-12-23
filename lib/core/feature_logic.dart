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
  static ({double amount, bool isDebit, String payee, String source})?
      parsePaymentText(String text) {
    final t = text.replaceAll(',', '');
    final amtMatch = RegExp(
            r'(?:rs\.?|inr|₹)\s*([0-9]+(?:\.[0-9]{1,2})?)', caseSensitive: false)
        .firstMatch(t);
    if (amtMatch == null) return null;
    final amount = double.parse(amtMatch.group(1)!);
    final lower = t.toLowerCase();
    final isDebit = RegExp(r'debit|paid|sent|spent|purchase|withdrawn|payment of')
        .hasMatch(lower);
    final isCredit = RegExp(r'credit|received|deposited|refund').hasMatch(lower);
    if (!isDebit && !isCredit) return null;
    var payee = '';
    final toMatch = RegExp(r'(?:to|at|towards)\s+([A-Za-z][A-Za-z0-9 .&_-]{1,40}?)(?:\s+on|\s+via|\s+ref|\.|,|$)')
        .firstMatch(t);
    if (toMatch != null) payee = toMatch.group(1)!.trim();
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

  /// Receipt OCR: largest plausible total + first date.
  static ({double? amount, DateTime? date}) parseReceipt(String text) {
    final clean = text.replaceAll(',', '');
    double? amount;
    final totalLine = RegExp(r'(?:grand\s*total|total|amount\s*due|net\s*amount)[^\d]{0,20}([0-9]+(?:\.[0-9]{1,2})?)',
            caseSensitive: false)
        .firstMatch(clean);
    if (totalLine != null) {
      amount = double.tryParse(totalLine.group(1)!);
    } else {
      final nums = RegExp(r'([0-9]+(?:\.[0-9]{1,2})?)')
          .allMatches(clean)
          .map((m) => double.parse(m.group(1)!))
          .where((v) => v >= 1 && v <= 1000000)
          .toList()
        ..sort();
      if (nums.isNotEmpty) amount = nums.last;
    }
    DateTime? date;
    final dm = RegExp(r'(\d{1,2})[/-](\d{1,2})[/-](\d{2,4})').firstMatch(clean);
    if (dm != null) {
      var y = int.parse(dm.group(3)!);
      if (y < 100) y += 2000;
      final d = int.parse(dm.group(1)!), mo = int.parse(dm.group(2)!);
      if (mo >= 1 && mo <= 12 && d >= 1 && d <= 31) date = DateTime(y, mo, d);
    }
    return (amount: amount, date: date);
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
