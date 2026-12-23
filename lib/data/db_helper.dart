import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../domain/budget.dart';
import '../domain/goal.dart';
import '../domain/reminder.dart';
import '../domain/transaction.dart';
import '../domain/wallet.dart';

/// Single SQLite database, offline-first. All data stays on the device.
class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();
  Database? _db;
  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'kharchabook.db');
    return openDatabase(path, version: 2, onCreate: (d, v) async {
      await d.execute('CREATE TABLE transactions('
          'id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL NOT NULL, '
          'category TEXT NOT NULL, type TEXT NOT NULL, date TEXT NOT NULL, '
          'note TEXT, paymentMode TEXT, wallet TEXT, toWallet TEXT, '
          'isRecurring INTEGER, recurrence TEXT)');
      await d.execute('CREATE TABLE custom_categories(name TEXT PRIMARY KEY)');
      await d.execute('CREATE TABLE wallets(id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'name TEXT UNIQUE NOT NULL, type TEXT, openingBalance REAL)');
      await d.execute('CREATE TABLE budgets(id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'category TEXT NOT NULL, limitAmount REAL NOT NULL, '
          'month INTEGER NOT NULL, year INTEGER NOT NULL)');
      await d.execute('CREATE TABLE goals(id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'name TEXT NOT NULL, target REAL NOT NULL, saved REAL, deadline TEXT)');
      await d.execute('CREATE TABLE reminders(id INTEGER PRIMARY KEY AUTOINCREMENT, '
          'title TEXT NOT NULL, amount REAL NOT NULL, dueDate TEXT NOT NULL, '
          'isPaid INTEGER, recurrence TEXT)');
      for (final w in const [
        Wallet(name: 'Cash', type: 'Cash'),
        Wallet(name: 'Bank', type: 'Bank'),
        Wallet(name: 'UPI', type: 'UPI'),
      ]) {
        await d.insert('wallets', w.toMap()..remove('id'));
      }
    });
  }

  Future<int> insertTxn(Txn t) async =>
      (await db).insert('transactions', t.toMap()..remove('id'));
  Future<int> updateTxn(Txn t) async => (await db)
      .update('transactions', t.toMap(), where: 'id=?', whereArgs: [t.id]);
  Future<int> deleteTxn(int id) async =>
      (await db).delete('transactions', where: 'id=?', whereArgs: [id]);
  Future<List<Txn>> allTxns() async {
    final rows =
        await (await db).query('transactions', orderBy: 'date DESC, id DESC');
    return rows.map(Txn.fromMap).toList();
  }

  Future<List<Wallet>> allWallets() async {
    final rows = await (await db).query('wallets', orderBy: 'id');
    return rows.map(Wallet.fromMap).toList();
  }

  Future<void> insertWallet(Wallet w) async => (await db).insert(
      'wallets', w.toMap()..remove('id'),
      conflictAlgorithm: ConflictAlgorithm.ignore);
  Future<void> deleteWallet(int id) async =>
      (await db).delete('wallets', where: 'id=?', whereArgs: [id]);

  Future<List<Budget>> allBudgets() async {
    final rows =
        await (await db).query('budgets', orderBy: 'year DESC, month DESC');
    return rows.map(Budget.fromMap).toList();
  }

  Future<void> upsertBudget(Budget b) async {
    final d = await db;
    await d.delete('budgets',
        where: 'category=? AND month=? AND year=?',
        whereArgs: [b.category, b.month, b.year]);
    await d.insert('budgets', b.toMap()..remove('id'));
  }

  Future<void> deleteBudget(int id) async =>
      (await db).delete('budgets', where: 'id=?', whereArgs: [id]);

  Future<List<SavingsGoal>> allGoals() async {
    final rows = await (await db).query('goals', orderBy: 'id DESC');
    return rows.map(SavingsGoal.fromMap).toList();
  }

  Future<int> insertGoal(SavingsGoal g) async =>
      (await db).insert('goals', g.toMap()..remove('id'));
  Future<void> updateGoal(SavingsGoal g) async => (await db)
      .update('goals', g.toMap(), where: 'id=?', whereArgs: [g.id]);
  Future<void> deleteGoal(int id) async =>
      (await db).delete('goals', where: 'id=?', whereArgs: [id]);

  Future<List<BillReminder>> allReminders() async {
    final rows = await (await db).query('reminders', orderBy: 'dueDate');
    return rows.map(BillReminder.fromMap).toList();
  }

  Future<int> insertReminder(BillReminder r) async =>
      (await db).insert('reminders', r.toMap()..remove('id'));
  Future<void> updateReminder(BillReminder r) async => (await db)
      .update('reminders', r.toMap(), where: 'id=?', whereArgs: [r.id]);
  Future<void> deleteReminder(int id) async =>
      (await db).delete('reminders', where: 'id=?', whereArgs: [id]);

  Future<List<String>> customCategories() async {
    final rows = await (await db).query('custom_categories', orderBy: 'name');
    return rows.map((r) => r['name'] as String).toList();
  }

  Future<void> addCustomCategory(String name) async => (await db).insert(
        'custom_categories',
        {'name': name},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

  Future<void> replaceAll({
    required List<Txn> txns,
    required List<Wallet> wallets,
    required List<Budget> budgets,
    required List<SavingsGoal> goals,
    required List<BillReminder> reminders,
  }) async {
    final d = await db;
    await d.transaction((txn) async {
      for (final table in [
        'transactions',
        'wallets',
        'budgets',
        'goals',
        'reminders'
      ]) {
        await txn.delete(table);
      }
      for (final t in txns) {
        await txn.insert('transactions', t.toMap()..remove('id'));
      }
      for (final w in wallets) {
        await txn.insert('wallets', w.toMap()..remove('id'),
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      for (final b in budgets) {
        await txn.insert('budgets', b.toMap()..remove('id'));
      }
      for (final g in goals) {
        await txn.insert('goals', g.toMap()..remove('id'));
      }
      for (final r in reminders) {
        await txn.insert('reminders', r.toMap()..remove('id'));
      }
    });
  }
}
