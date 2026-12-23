import 'package:flutter/foundation.dart';
import '../../core/calculations.dart';
import '../../core/currency.dart';
import '../../data/db_helper.dart';
import '../../data/settings_service.dart';
import '../../domain/budget.dart';
import '../../domain/goal.dart';
import '../../domain/reminder.dart';
import '../../domain/transaction.dart';
import '../../domain/wallet.dart';

class AppState extends ChangeNotifier {
  final _db = DbHelper.instance;
  bool loading = true;
  bool darkMode = false;
  AppCurrency currency = currencies.first;
  List<Txn> txns = [];
  List<Wallet> wallets = [];
  List<Budget> budgets = [];
  List<SavingsGoal> goals = [];
  List<BillReminder> reminders = [];
  List<String> customCategories = [];

  String money(double v) => formatMoney(v, currency);
  DateTime get now => DateTime.now();
  List<Txn> get thisMonth => Calculations.inMonth(txns, now.year, now.month);
  double get monthIncome => Calculations.totalIncome(thisMonth);
  double get monthExpense => Calculations.totalExpense(thisMonth);
  double get monthBalance => monthIncome - monthExpense;
  double get totalBalance =>
      wallets.fold(0.0, (s, w) => s + Calculations.walletBalance(w, txns));
  List<BillReminder> get upcomingBills =>
      reminders.where((r) => !r.isPaid).toList();

  Future<void> load() async {
    loading = true;
    notifyListeners();
    darkMode = await SettingsService.darkMode();
    currency = currencyByCode(await SettingsService.currencyCode());
    await _reload();
    loading = false;
    notifyListeners();
  }

  Future<void> _reload() async {
    txns = await _db.allTxns();
    wallets = await _db.allWallets();
    budgets = await _db.allBudgets();
    goals = await _db.allGoals();
    reminders = await _db.allReminders();
    customCategories = await _db.customCategories();
  }

  Future<void> refresh() async {
    await _reload();
    notifyListeners();
  }

  Future<void> setDarkMode(bool v) async {
    darkMode = v;
    await SettingsService.setDarkMode(v);
    notifyListeners();
  }

  Future<void> setCurrency(String code) async {
    currency = currencyByCode(code);
    await SettingsService.setCurrencyCode(code);
    notifyListeners();
  }

  Future<void> saveTxn(Txn t) async {
    if (t.id == null) {
      await _db.insertTxn(t);
    } else {
      await _db.updateTxn(t);
    }
    await refresh();
  }

  Future<void> deleteTxn(int id) async {
    await _db.deleteTxn(id);
    await refresh();
  }

  Future<void> addWallet(Wallet w) async {
    await _db.insertWallet(w);
    await refresh();
  }

  Future<void> deleteWallet(int id) async {
    await _db.deleteWallet(id);
    await refresh();
  }

  double walletBalance(Wallet w) => Calculations.walletBalance(w, txns);

  Future<void> saveBudget(Budget b) async {
    await _db.upsertBudget(b);
    await refresh();
  }

  Future<void> deleteBudget(int id) async {
    await _db.deleteBudget(id);
    await refresh();
  }

  double spentForBudget(Budget b) {
    final month = Calculations.inMonth(txns, b.year, b.month);
    if (b.category == 'Overall') return Calculations.totalExpense(month);
    return Calculations.expenseByCategory(month)[b.category] ?? 0;
  }

  Future<void> saveGoal(SavingsGoal g) async {
    if (g.id == null) {
      await _db.insertGoal(g);
    } else {
      await _db.updateGoal(g);
    }
    await refresh();
  }

  Future<void> deleteGoal(int id) async {
    await _db.deleteGoal(id);
    await refresh();
  }

  Future<void> saveReminder(BillReminder r) async {
    if (r.id == null) {
      await _db.insertReminder(r);
    } else {
      await _db.updateReminder(r);
    }
    await refresh();
  }

  Future<void> deleteReminder(int id) async {
    await _db.deleteReminder(id);
    await refresh();
  }

  Future<void> addCustomCategory(String name) async {
    await _db.addCustomCategory(name);
    await refresh();
  }
}
