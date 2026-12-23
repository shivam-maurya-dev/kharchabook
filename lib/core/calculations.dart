import '../domain/transaction.dart';
import '../domain/wallet.dart';

/// Pure, testable money calculations. No Flutter / DB dependencies.
class Calculations {
  static double totalIncome(List<Txn> list) => list
      .where((t) => t.type == TxnType.income)
      .fold(0.0, (s, t) => s + t.amount);

  static double totalExpense(List<Txn> list) => list
      .where((t) => t.type == TxnType.expense)
      .fold(0.0, (s, t) => s + t.amount);

  static double balance(List<Txn> list) => totalIncome(list) - totalExpense(list);

  static List<Txn> inMonth(List<Txn> list, int year, int month) =>
      list.where((t) => t.date.year == year && t.date.month == month).toList();

  static Map<String, double> expenseByCategory(List<Txn> list) {
    final map = <String, double>{};
    for (final t in list.where((t) => t.type == TxnType.expense)) {
      map[t.category] = (map[t.category] ?? 0) + t.amount;
    }
    return map;
  }

  /// Monthly expense totals for the last [months] months, oldest first.
  static List<double> monthlyExpenses(List<Txn> list, DateTime now, {int months = 6}) {
    return List.generate(months, (i) {
      final d = DateTime(now.year, now.month - (months - 1 - i));
      return totalExpense(inMonth(list, d.year, d.month));
    });
  }

  static double walletBalance(Wallet w, List<Txn> list) {
    var bal = w.openingBalance;
    for (final t in list) {
      if (t.type == TxnType.income && t.wallet == w.name) bal += t.amount;
      if (t.type == TxnType.expense && t.wallet == w.name) bal -= t.amount;
      if (t.type == TxnType.transfer && t.wallet == w.name) bal -= t.amount;
      if (t.type == TxnType.transfer && t.toWallet == w.name) bal += t.amount;
    }
    return bal;
  }

  /// 0..1+ usage of a budget; >1 means over budget.
  static double budgetUsage(double spent, double limit) =>
      limit <= 0 ? 0 : spent / limit;

  static bool isOverBudget(double spent, double limit) =>
      limit > 0 && spent > limit;

  static bool isNearBudget(double spent, double limit) =>
      limit > 0 && spent >= limit * 0.8 && spent <= limit;
}
