import 'package:flutter/foundation.dart';
import '../../core/app_strings.dart';
import '../../core/calculations.dart';
import '../../core/currency.dart';
import '../../data/db_helper.dart';
import '../../data/notification_service.dart';
import '../../data/settings_service.dart';
import '../../domain/budget.dart';
import '../../domain/goal.dart';
import '../../domain/reminder.dart';
import '../../domain/transaction.dart';
import '../../domain/wallet.dart';

class AppState extends ChangeNotifier {
  final _db = DbHelper.instance;
  bool loading = true;
  String? error;
  bool darkMode = false;
  AppCurrency currency = currencies.first;
  String language = 'en';
  List<Txn> txns = [];
  List<Wallet> wallets = [];
  List<Budget> budgets = [];
  List<SavingsGoal> goals = [];
  List<BillReminder> reminders = [];
  List<String> customCategories = [];

  AppStrings get strings => AppStrings(language);
  String t(String key) => strings.t(key);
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
    error = null;
    notifyListeners();
    try {
      darkMode = await SettingsService.darkMode();
      currency = currencyByCode(await SettingsService.currencyCode());
      language = await SettingsService.languageCode();
      await _reload();
      await _autoPostRecurring();
      await NotificationService.instance.rescheduleAll(reminders, money);
    } catch (e) {
      error = 'Could not load your data. Please restart the app.\n$e';
      debugPrint('AppState.load failed: $e');
    }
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

  /// Auto-posts missed occurrences of recurring transactions on app start.
  /// Each generated copy is a normal (non-recurring) entry linked to its
  /// template via recurringParentId, so it is never posted twice.
  Future<int> _autoPostRecurring() async {
    final today = DateTime(now.year, now.month, now.day);
    final existing = <String>{
      for (final t in txns)
        if (t.recurringParentId != null)
          '${t.recurringParentId}@${t.date.year}-${t.date.month}-${t.date.day}',
    };
    final generated = <Txn>[];
    for (final template in txns.where((t) => t.isRecurring && t.id != null)) {
      var cursor = template.date;
      for (var i = 0; i < 366; i++) {
        final next = template.nextDueFrom(cursor);
        if (next == null) break;
        cursor = next;
        final day = DateTime(next.year, next.month, next.day);
        if (day.isAfter(today)) break;
        final key = '${template.id}@${day.year}-${day.month}-${day.day}';
        if (existing.contains(key)) continue;
        existing.add(key);
        generated.add(template.copyWith(
          date: next,
          isRecurring: false,
          recurrence: 'none',
          recurringParentId: template.id,
          note: template.note.isEmpty
              ? 'Auto (${template.recurrence})'
              : '${template.note} (auto)',
        ));
      }
    }
    // copyWith keeps id when null is passed, so rebuild without id:
    final toInsert = generated
        .map((t) => Txn(
              amount: t.amount,
              category: t.category,
              type: t.type,
              date: t.date,
              note: t.note,
              paymentMode: t.paymentMode,
              wallet: t.wallet,
              toWallet: t.toWallet,
              attachmentPath: t.attachmentPath,
              recurringParentId: t.recurringParentId,
            ))
        .toList();
    if (toInsert.isNotEmpty) {
      await _db.insertTxns(toInsert);
      txns = await _db.allTxns();
    }
    return toInsert.length;
  }

  Future<void> refresh() async {
    try {
      await _reload();
      error = null;
    } catch (e) {
      error = 'Could not refresh data.\n$e';
    }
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

  Future<void> setLanguage(String code) async {
    language = code;
    await SettingsService.setLanguageCode(code);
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

  Future<void> importTxns(List<Txn> list) async {
    await _db.insertTxns(list);
    await refresh();
  }

  Future<void> addWallet(Wallet w) async {
    await _db.insertWallet(w);
    await refresh();
  }

  Future<void> updateWallet(Wallet w, String oldName) async {
    await _db.updateWallet(w, oldName);
    await refresh();
  }

  bool walletInUse(String name) =>
      txns.any((t) => t.wallet == name || t.toWallet == name);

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
    int? id = r.id;
    if (r.id == null) {
      id = await _db.insertReminder(r);
    } else {
      await _db.updateReminder(r);
    }
    await refresh();
    final saved = reminders.where((x) => x.id == id);
    if (saved.isNotEmpty) {
      await NotificationService.instance
          .scheduleReminder(saved.first, money(saved.first.amount));
    }
  }

  /// Marking a bill paid records the expense; recurring bills roll
  /// forward to the next due date instead of staying paid forever.
  Future<void> setReminderPaid(BillReminder r, bool paid) async {
    if (!paid) {
      await saveReminder(r.copyWith(isPaid: false));
      return;
    }
    await _db.insertTxn(Txn(
      amount: r.amount,
      category: 'Bills',
      type: TxnType.expense,
      date: now,
      note: r.title,
      paymentMode: 'Cash',
      wallet: wallets.isEmpty ? 'Cash' : wallets.first.name,
    ));
    if (r.recurrence == 'monthly' || r.recurrence == 'yearly') {
      var next = r.recurrence == 'monthly'
          ? DateTime(r.dueDate.year, r.dueDate.month + 1, r.dueDate.day)
          : DateTime(r.dueDate.year + 1, r.dueDate.month, r.dueDate.day);
      while (!next.isAfter(now)) {
        next = r.recurrence == 'monthly'
            ? DateTime(next.year, next.month + 1, next.day)
            : DateTime(next.year + 1, next.month, next.day);
      }
      await saveReminder(r.copyWith(isPaid: false, dueDate: next));
    } else {
      await saveReminder(r.copyWith(isPaid: true));
    }
  }

  Future<void> deleteReminder(BillReminder r) async {
    await NotificationService.instance.cancelReminder(r);
    if (r.id != null) await _db.deleteReminder(r.id!);
    await refresh();
  }

  Future<void> addCustomCategory(String name) async {
    await _db.addCustomCategory(name);
    await refresh();
  }
}
