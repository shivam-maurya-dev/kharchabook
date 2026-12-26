import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../domain/budget.dart';
import '../domain/goal.dart';
import '../domain/reminder.dart';
import '../domain/transaction.dart';
import '../domain/wallet.dart';

/// Single SQLite database, offline-first. All data stays on the device.
/// Schema history: v1/v2 initial; v3 attachmentPath/recurringParentId;
/// v4 feature tables + payee/tags; v5 attach-bill upgrade (merchant_rules,
/// scan_drafts, utr/vpa/gstin/source/imageHash on transactions);
/// v6 merchant_rules.preferredAmountLabel (learned amount label);
/// v7 voice_rules (learned voice keyword -> category).
class DbHelper {
  DbHelper._();
  static final DbHelper instance = DbHelper._();
  static const schemaVersion = 7;
  Database? _db;
  Future<Database> get db async => _db ??= await _open();

  Future<Database> _open() async {
    final path = join(await getDatabasesPath(), 'kharchabook.db');
    return openDatabase(path,
        version: schemaVersion, onCreate: _create, onUpgrade: _upgrade);
  }

  static Future<void> _createTables(Database d) async {
    await d.execute('CREATE TABLE IF NOT EXISTS transactions('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL NOT NULL, '
        'category TEXT NOT NULL, type TEXT NOT NULL, date TEXT NOT NULL, '
        'note TEXT, paymentMode TEXT, wallet TEXT, toWallet TEXT, '
        'isRecurring INTEGER, recurrence TEXT, attachmentPath TEXT, '
        'recurringParentId INTEGER, payee TEXT, tags TEXT, utr TEXT, vpa TEXT, '
        'gstin TEXT, source TEXT, imageHash TEXT)');
    await d.execute(
        'CREATE TABLE IF NOT EXISTS custom_categories(name TEXT PRIMARY KEY)');
    await d.execute('CREATE TABLE IF NOT EXISTS wallets('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'name TEXT UNIQUE NOT NULL, type TEXT, openingBalance REAL)');
    await d.execute('CREATE TABLE IF NOT EXISTS budgets('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'category TEXT NOT NULL, limitAmount REAL NOT NULL, '
        'month INTEGER NOT NULL, year INTEGER NOT NULL)');
    await d.execute('CREATE TABLE IF NOT EXISTS goals('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'name TEXT NOT NULL, target REAL NOT NULL, saved REAL, deadline TEXT)');
    await d.execute('CREATE TABLE IF NOT EXISTS reminders('
        'id INTEGER PRIMARY KEY AUTOINCREMENT, '
        'title TEXT NOT NULL, amount REAL NOT NULL, dueDate TEXT NOT NULL, '
        'isPaid INTEGER, recurrence TEXT)');
    // v4 feature tables (generic rows, see features_screens)
    for (final sql in [
      'CREATE TABLE IF NOT EXISTS people(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT UNIQUE NOT NULL, phone TEXT, upiId TEXT)',
      'CREATE TABLE IF NOT EXISTS udhaar(id INTEGER PRIMARY KEY AUTOINCREMENT, person TEXT NOT NULL, lent INTEGER, amount REAL, repaid REAL, date TEXT, note TEXT)',
      'CREATE TABLE IF NOT EXISTS split_groups(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, members TEXT)',
      'CREATE TABLE IF NOT EXISTS split_expenses(id INTEGER PRIMARY KEY AUTOINCREMENT, groupId INTEGER, title TEXT, amount REAL, paidBy TEXT, participants TEXT, settled TEXT, date TEXT)',
      'CREATE TABLE IF NOT EXISTS cards(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, limitAmount REAL, dueAmount REAL, statementDay INTEGER, dueDay INTEGER)',
      'CREATE TABLE IF NOT EXISTS emis(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, monthly REAL, totalMonths INTEGER, paidMonths INTEGER, dueDay INTEGER)',
      'CREATE TABLE IF NOT EXISTS subscriptions(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, amount REAL, cycle TEXT, nextDate TEXT)',
      'CREATE TABLE IF NOT EXISTS drafts(id INTEGER PRIMARY KEY AUTOINCREMENT, amount REAL, isDebit INTEGER, payee TEXT, source TEXT, raw TEXT, dedupeKey TEXT UNIQUE, date TEXT)',
      'CREATE TABLE IF NOT EXISTS templates(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, amount REAL, category TEXT, type TEXT, note TEXT, payee TEXT, tags TEXT, wallet TEXT)',
      // v5 attach-bill: learned merchant->category rules + scan inbox
      'CREATE TABLE IF NOT EXISTS merchant_rules(id INTEGER PRIMARY KEY AUTOINCREMENT, keyType TEXT NOT NULL, key TEXT NOT NULL, displayName TEXT, category TEXT, paymentMode TEXT, preferredAmountLabel TEXT, hitCount INTEGER, UNIQUE(keyType, key))',
      'CREATE TABLE IF NOT EXISTS scan_drafts(id INTEGER PRIMARY KEY AUTOINCREMENT, imagePath TEXT, kind TEXT, amount REAL, merchant TEXT, date TEXT, source TEXT, raw TEXT, parsedJson TEXT, dedupeKey TEXT UNIQUE, createdAt TEXT)',
      // v7 voice entry: learned keyword -> category corrections
      'CREATE TABLE IF NOT EXISTS voice_rules(id INTEGER PRIMARY KEY AUTOINCREMENT, keyword TEXT UNIQUE NOT NULL, category TEXT NOT NULL, hitCount INTEGER)',
    ]) { await d.execute(sql); }
  }

  static Future<void> _create(Database d, int v) async {
    await _createTables(d);
    for (final w in const [
      Wallet(name: 'Cash', type: 'Cash'),
      Wallet(name: 'Bank', type: 'Bank'),
      Wallet(name: 'UPI', type: 'UPI'),
    ]) {
      await d.insert('wallets', w.toMap()..remove('id'),
          conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  static Future<bool> _hasColumn(Database d, String table, String col) async {
    final rows = await d.rawQuery('PRAGMA table_info($table)');
    return rows.any((r) => r['name'] == col);
  }

  /// Migrations must never drop user data: only add tables/columns.
  static Future<void> _upgrade(Database d, int oldV, int newV) async {
    await _createTables(d); // creates any table missing from old versions
    if (oldV < 3) {
      if (!await _hasColumn(d, 'transactions', 'attachmentPath')) {
        await d.execute(
            "ALTER TABLE transactions ADD COLUMN attachmentPath TEXT DEFAULT ''");
      }
      if (!await _hasColumn(d, 'transactions', 'recurringParentId')) {
        await d.execute(
            'ALTER TABLE transactions ADD COLUMN recurringParentId INTEGER');
      }
    }
    if (oldV < 4) {
      for (final col in ['payee', 'tags']) {
        if (!await _hasColumn(d, 'transactions', col)) {
          await d.execute(
              "ALTER TABLE transactions ADD COLUMN $col TEXT DEFAULT ''");
        }
      }
    }
    if (oldV < 5) {
      for (final col in ['utr', 'vpa', 'gstin', 'source', 'imageHash']) {
        if (!await _hasColumn(d, 'transactions', col)) {
          await d.execute(
              "ALTER TABLE transactions ADD COLUMN $col TEXT DEFAULT ''");
        }
      }
    }
    if (oldV < 6) {
      if (!await _hasColumn(d, 'merchant_rules', 'preferredAmountLabel')) {
        await d.execute(
            "ALTER TABLE merchant_rules ADD COLUMN preferredAmountLabel TEXT DEFAULT ''");
      }
    }
  }

  Future<int> insertTxn(Txn t) async =>
      (await db).insert('transactions', t.toMap()..remove('id'));
  Future<void> insertTxns(List<Txn> list) async {
    final d = await db;
    await d.transaction((txn) async {
      for (final t in list) {
        await txn.insert('transactions', t.toMap()..remove('id'));
      }
    });
  }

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

  /// Updates a wallet; on rename, transaction wallet references follow.
  Future<void> updateWallet(Wallet w, String oldName) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.update('wallets', w.toMap(), where: 'id=?', whereArgs: [w.id]);
      if (oldName != w.name) {
        await txn.update('transactions', {'wallet': w.name},
            where: 'wallet=?', whereArgs: [oldName]);
        await txn.update('transactions', {'toWallet': w.name},
            where: 'toWallet=?', whereArgs: [oldName]);
      }
    });
  }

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

  static const featureTables = [
    'people','udhaar','split_groups','split_expenses','cards','emis',
    'subscriptions','drafts','templates','merchant_rules','scan_drafts','voice_rules',
  ];
  Future<List<Map<String, Object?>>> rows(String table) async =>
      (await db).query(table, orderBy: 'id DESC');
  Future<int> insertRow(String table, Map<String, Object?> row) async =>
      (await db).insert(table, Map.of(row)..remove('id'),
          conflictAlgorithm: ConflictAlgorithm.ignore);
  Future<void> updateRow(String table, Map<String, Object?> row) async =>
      (await db).update(table, row, where: 'id=?', whereArgs: [row['id']]);
  Future<void> deleteRow(String table, int id) async =>
      (await db).delete(table, where: 'id=?', whereArgs: [id]);

  Future<List<String>> customCategories() async {
    final rows = await (await db).query('custom_categories', orderBy: 'name');
    return rows.map((r) => r['name'] as String).toList();
  }

  Future<void> addCustomCategory(String name) async => (await db).insert(
        'custom_categories',
        {'name': name},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );

  Future<void> deleteCustomCategory(String name) async => (await db)
      .delete('custom_categories', where: 'name=?', whereArgs: [name]);
  Future<void> renameCustomCategory(String oldName, String newName) async =>
      (await db).update('custom_categories', {'name': newName},
          where: 'name=?', whereArgs: [oldName]);

  Future<void> replaceAll({
    required List<Txn> txns,
    required List<Wallet> wallets,
    required List<Budget> budgets,
    required List<SavingsGoal> goals,
    required List<BillReminder> reminders,
    List<String> customCategories = const [],
    Map<String, List<Map<String, Object?>>> featureRows = const {},
  }) async {
    final d = await db;
    await d.transaction((txn) async {
      for (final table in [
        'transactions',
        'wallets',
        'budgets',
        'goals',
        'reminders',
        'custom_categories',
        ...featureTables,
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
      for (final c in customCategories) {
        await txn.insert('custom_categories', {'name': c},
            conflictAlgorithm: ConflictAlgorithm.ignore);
      }
      for (final entry in featureRows.entries) {
        if (!featureTables.contains(entry.key)) continue;
        for (final row in entry.value) {
          await txn.insert(entry.key, Map.of(row)..remove('id'),
              conflictAlgorithm: ConflictAlgorithm.ignore);
        }
      }
    });
  }
}
