import 'dart:convert';
import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../core/calculations.dart';
import '../core/mega_logic.dart';
import '../domain/budget.dart';
import '../domain/goal.dart';
import '../domain/reminder.dart';
import '../domain/transaction.dart';
import '../domain/wallet.dart';
import '../presentation/state/app_state.dart';
import 'db_helper.dart';

typedef BackupData = ({
  List<Txn> txns,
  List<Wallet> wallets,
  List<Budget> budgets,
  List<SavingsGoal> goals,
  List<BillReminder> reminders,
  List<String> customCategories,
  Map<String, dynamic> settings,
  Map<String, List<Map<String, Object?>>> featureRows,
});

class ExportService {
  static String _csvCell(String v) => '"${v.replaceAll('"', '""')}"';

  static Future<void> shareCsv(List<Txn> list) async {
    final b = StringBuffer(
        'Date,Type,Category,Amount,Wallet,ToWallet,Payment Mode,Note,Recurring,Payee,UTR\n');
    for (final t in list) {
      b.writeln('${DateFormat('yyyy-MM-dd').format(t.date)},${t.type.name},'
          '${_csvCell(t.category)},${t.amount.toStringAsFixed(2)},'
          '${_csvCell(t.wallet)},${_csvCell(t.toWallet)},${t.paymentMode},'
          '${_csvCell(t.note)},${t.recurrence},${_csvCell(t.payee)},${t.utr}');
    }
    final f = await _tempFile('kharchabook.csv', b.toString());
    await Share.shareXFiles([XFile(f.path)], text: 'KharchaBook export');
  }

  /// Parses CSV in KharchaBook export format (old 7-column files also work).
  /// Returns parsed rows and count of skipped invalid rows.
  static ({List<Txn> txns, int skipped}) parseCsv(String content) {
    final rows = _parseCsvRows(content);
    if (rows.isEmpty) throw const FormatException('CSV file is empty');
    final header = rows.first.map((h) => h.trim().toLowerCase()).toList();
    int col(String name) => header.indexOf(name);
    final iDate = col('date'), iType = col('type'), iCat = col('category');
    final iAmt = col('amount'), iWallet = col('wallet');
    final iTo = col('towallet'), iMode = col('payment mode');
    final iNote = col('note'), iRec = col('recurring');
    final iPayee = col('payee'), iUtr = col('utr');
    if (iDate < 0 || iAmt < 0) {
      throw const FormatException(
          'Not a KharchaBook CSV: Date and Amount columns are required');
    }
    String cell(List<String> r, int i) =>
        (i >= 0 && i < r.length) ? r[i].trim() : '';
    final txns = <Txn>[];
    var skipped = 0;
    for (final r in rows.skip(1)) {
      if (r.every((c) => c.trim().isEmpty)) continue;
      try {
        final amount = double.parse(cell(r, iAmt).replaceAll(',', ''));
        if (amount <= 0) throw const FormatException('bad amount');
        final date = DateTime.parse(cell(r, iDate));
        final typeName = cell(r, iType).toLowerCase();
        final type = TxnType.values.firstWhere((t) => t.name == typeName,
            orElse: () => TxnType.expense);
        final rec = cell(r, iRec).toLowerCase();
        txns.add(Txn(
          amount: amount,
          category: cell(r, iCat).isEmpty ? 'Other' : cell(r, iCat),
          type: type,
          date: date,
          note: cell(r, iNote),
          paymentMode: cell(r, iMode).isEmpty ? 'Cash' : cell(r, iMode),
          wallet: cell(r, iWallet).isEmpty ? 'Cash' : cell(r, iWallet),
          toWallet: cell(r, iTo),
          isRecurring: rec.isNotEmpty && rec != 'none',
          recurrence: rec.isEmpty ? 'none' : rec,
          payee: cell(r, iPayee),
          utr: cell(r, iUtr),
        ));
      } catch (_) {
        skipped++;
      }
    }
    if (txns.isEmpty) {
      throw const FormatException('No valid rows found in CSV');
    }
    return (txns: txns, skipped: skipped);
  }

  /// Minimal RFC-4180 CSV reader (quoted cells, embedded commas/newlines).
  static List<List<String>> _parseCsvRows(String content) {
    final rows = <List<String>>[];
    var row = <String>[];
    final cell = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < content.length; i++) {
      final ch = content[i];
      if (inQuotes) {
        if (ch == '"') {
          if (i + 1 < content.length && content[i + 1] == '"') {
            cell.write('"');
            i++;
          } else {
            inQuotes = false;
          }
        } else {
          cell.write(ch);
        }
      } else if (ch == '"') {
        inQuotes = true;
      } else if (ch == ',') {
        row.add(cell.toString());
        cell.clear();
      } else if (ch == '\n' || ch == '\r') {
        if (ch == '\r' && i + 1 < content.length && content[i + 1] == '\n') i++;
        row.add(cell.toString());
        cell.clear();
        rows.add(row);
        row = <String>[];
      } else {
        cell.write(ch);
      }
    }
    if (cell.isNotEmpty || row.isNotEmpty) {
      row.add(cell.toString());
      rows.add(row);
    }
    return rows;
  }

  /// Backup JSON (version 8), param style like [shareBackupJson]:
  /// callers pass state.backupTxns (live + trashed) so
  /// trashed entries are backed up too, and state.features as
  /// [featureRows] (includes all v8 mega tables).
  static String buildBackupJson({
    required List<Txn> txns,
    required List<Wallet> wallets,
    required List<Budget> budgets,
    required List<SavingsGoal> goals,
    required List<BillReminder> reminders,
    List<String> customCategories = const [],
    Map<String, dynamic> settings = const {},
    Map<String, List<Map<String, Object?>>> featureRows = const {},
  }) =>
      jsonEncode({
        'app': 'KharchaBook',
        'version': 8,
        'exportedAt': DateTime.now().toIso8601String(),
        'transactions': txns.map((t) => t.toJson()).toList(),
        'wallets': wallets.map((w) => w.toJson()).toList(),
        'budgets': budgets.map((b) => b.toJson()).toList(),
        'goals': goals.map((g) => g.toJson()).toList(),
        'reminders': reminders.map((r) => r.toJson()).toList(),
        'customCategories': customCategories,
        'settings': settings,
        'featureRows': featureRows,
      });

  static Future<void> shareBackupJson({
    required List<Txn> txns,
    required List<Wallet> wallets,
    required List<Budget> budgets,
    required List<SavingsGoal> goals,
    required List<BillReminder> reminders,
    List<String> customCategories = const [],
    Map<String, dynamic> settings = const {},
    Map<String, List<Map<String, Object?>>> featureRows = const {},
  }) async {
    final json = buildBackupJson(
      txns: txns,
      wallets: wallets,
      budgets: budgets,
      goals: goals,
      reminders: reminders,
      customCategories: customCategories,
      settings: settings,
      featureRows: featureRows,
    );
    final f = await _tempFile('kharchabook-backup.json', json);
    await Share.shareXFiles([XFile(f.path)], text: 'KharchaBook backup');
  }

  /// Password-encrypted backup (same params as [shareBackupJson]).
  /// Restore flow: [decryptBackup] with the password, then
  /// [parseBackup] on the result.
  static Future<void> shareEncryptedBackup({
    required List<Txn> txns,
    required List<Wallet> wallets,
    required List<Budget> budgets,
    required List<SavingsGoal> goals,
    required List<BillReminder> reminders,
    List<String> customCategories = const [],
    Map<String, dynamic> settings = const {},
    Map<String, List<Map<String, Object?>>> featureRows = const {},
    required String password,
  }) async {
    final plain = buildBackupJson(
      txns: txns,
      wallets: wallets,
      budgets: budgets,
      goals: goals,
      reminders: reminders,
      customCategories: customCategories,
      settings: settings,
      featureRows: featureRows,
    );
    final encrypted = EncryptedBackup.encrypt(plain, password);
    final f = await _tempFile('kharchabook-backup-encrypted.json', encrypted);
    await Share.shareXFiles([XFile(f.path)],
        text: 'KharchaBook encrypted backup');
  }

  /// Destructive restore used by the mega hub: decrypts when the
  /// file is encrypted, validates via [parseBackup] BEFORE touching
  /// data, replaces everything, reapplies known settings, refreshes.
  /// (No import cycle: AppState does not import this service.)
  static Future<void> restoreBackup(
      AppState state, String content, String password) async {
    final plain = decryptBackup(content, password);
    final data = parseBackup(plain.trim());
    await DbHelper.instance.replaceAll(
      txns: data.txns,
      wallets: data.wallets,
      budgets: data.budgets,
      goals: data.goals,
      reminders: data.reminders,
      customCategories: data.customCategories,
      featureRows: data.featureRows,
    );
    final st = data.settings;
    if (st['dark'] is bool) await state.setDarkMode(st['dark'] as bool);
    if (st['currency'] is String) {
      await state.setCurrency(st['currency'] as String);
    }
    if (st['language'] is String) {
      await state.setLanguage(st['language'] as String);
    }
    if (st['themePreset'] is String) {
      await state.setThemePreset(st['themePreset'] as String);
    }
    if (st['fontId'] is String) await state.setFont(st['fontId'] as String);
    if (st['hideBalances'] is bool) {
      await state.setHideBalances(st['hideBalances'] as bool);
    }
    if (st['salaryDay'] is num) {
      await state.setSalaryDay((st['salaryDay'] as num).toInt());
    }
    if (st['activeBook'] is String) {
      await state.setActiveBook(st['activeBook'] as String);
    }
    if (st['lakhFormat'] is bool) {
      await state.setLakhFormat(st['lakhFormat'] as bool);
    }
    if (st['largeText'] is bool) {
      await state.setLargeText(st['largeText'] as bool);
    }
    if (st['autoBackupDays'] is num) {
      await state.setAutoBackupDays((st['autoBackupDays'] as num).toInt());
    }
    await state.refresh();
  }

  static bool isEncryptedBackup(String content) =>
      EncryptedBackup.isEncrypted(content.trim());

  /// Decrypt an encrypted backup to plain backup JSON. Plain (not
  /// encrypted) content is returned unchanged, so restore can call
  /// this unconditionally when a password was entered. Throws on a
  /// wrong password / damaged file (from EncryptedBackup.decrypt).
  static String decryptBackup(String content, String password) {
    final trimmed = content.trim();
    if (!EncryptedBackup.isEncrypted(trimmed)) return content;
    return EncryptedBackup.decrypt(trimmed, password);
  }

  /// Validates that [content] really is a KharchaBook backup BEFORE any
  /// data is touched. Throws FormatException with a readable reason.
  static BackupData parseBackup(String content) {
    if (EncryptedBackup.isEncrypted(content.trim())) {
      throw const FormatException(
          'Backup is password-encrypted. Enter the password to decrypt it first.');
    }
    final Object? decoded;
    try {
      decoded = jsonDecode(content);
    } catch (_) {
      throw const FormatException('File is not valid JSON');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Not a KharchaBook backup file');
    }
    final data = decoded;
    if (data['app'] != 'KharchaBook') {
      throw const FormatException(
          'Not a KharchaBook backup (missing app marker)');
    }
    final version = data['version'];
    if (version is! num || version < 1 || version > 8) {
      throw FormatException('Unsupported backup version: $version');
    }
    for (final key in ['transactions', 'wallets', 'budgets', 'goals', 'reminders']) {
      if (data[key] != null && data[key] is! List) {
        throw FormatException('Backup is damaged: "$key" is not a list');
      }
    }
    if (data['transactions'] == null && data['wallets'] == null) {
      throw const FormatException('Backup has no data');
    }
    List<T> parse<T>(String key, T Function(Map<String, dynamic>) fromJson) {
      try {
        return ((data[key] ?? []) as List)
            .map((e) => fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (_) {
        throw FormatException('Backup is damaged: bad entries in "$key"');
      }
    }

    final txns = parse('transactions', Txn.fromJson);
    for (final t in txns) {
      if (t.amount <= 0 || t.category.isEmpty) {
        throw const FormatException('Backup is damaged: invalid transaction');
      }
    }
    final cats = ((data['customCategories'] ?? []) as List)
        .map((e) => e.toString())
        .where((e) => e.isNotEmpty)
        .toList();
    final settings = data['settings'] is Map
        ? Map<String, dynamic>.from(data['settings'] as Map)
        : <String, dynamic>{};
    return (
      txns: txns,
      wallets: parse('wallets', Wallet.fromJson),
      budgets: parse('budgets', Budget.fromJson),
      goals: parse('goals', SavingsGoal.fromJson),
      reminders: parse('reminders', BillReminder.fromJson),
      customCategories: cats,
      settings: settings,
      featureRows: {
        if (data['featureRows'] is Map)
          for (final e in (data['featureRows'] as Map).entries)
            e.key.toString(): [
              for (final row in (e.value as List? ?? []))
                Map<String, Object?>.from(row as Map),
            ],
      },
    );
  }

  /// CA / accountant export: full-detail CSV for a financial year
  /// (book, subcategory, GSTIN, GST rate, cleared, tags included).
  /// Caller filters [txns] to the FY; totals go in the share text so
  /// the CSV itself stays clean and re-importable.
  static Future<void> shareCaExport(List<Txn> txns, String fyLabel) async {
    final sorted = [...txns]..sort((a, b) => a.date.compareTo(b.date));
    final b = StringBuffer('Date,Type,Category,Subcategory,Book,Amount,'
        'Wallet,ToWallet,Payment Mode,Payee,Note,GSTIN,GST Rate %,UTR,'
        'Tags,Cleared,Source\n');
    for (final t in sorted) {
      b.writeln('${DateFormat('yyyy-MM-dd').format(t.date)},${t.type.name},'
          '${_csvCell(t.category)},${_csvCell(t.subcategory)},'
          '${_csvCell(t.book)},${t.amount.toStringAsFixed(2)},'
          '${_csvCell(t.wallet)},${_csvCell(t.toWallet)},${t.paymentMode},'
          '${_csvCell(t.payee)},${_csvCell(t.note)},${t.gstin},'
          '${t.gstRate},${t.utr},${_csvCell(t.tags)},'
          '${t.cleared ? 'yes' : 'no'},${t.source}');
    }
    final safeFy = fyLabel.replaceAll(RegExp(r'[^A-Za-z0-9-]+'), '-');
    final f = await _tempFile('kharchabook-ca-$safeFy.csv', b.toString());
    await Share.shareXFiles([XFile(f.path)],
        text: 'KharchaBook CA export $fyLabel: '
            'income ${Calculations.totalIncome(sorted).toStringAsFixed(2)}, '
            'expense ${Calculations.totalExpense(sorted).toStringAsFixed(2)}');
  }

  /// Per-person (udhaar) statement PDF. [summaryText] is the caller's
  /// plain-text statement (one entry per line); kept param-style so
  /// this service stays independent of AppState/udhaar row shapes.
  static Future<void> sharePersonPdf(String person, String summaryText) async {
    final doc = pw.Document();
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (c) => [
        pw.Text('KharchaBook - $person',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        pw.Text(DateFormat('dd MMM yyyy').format(DateTime.now()),
            style: const pw.TextStyle(fontSize: 11, color: PdfColors.grey)),
        pw.SizedBox(height: 12),
        for (final line in summaryText.split('\n'))
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 4),
            child: pw.Text(line, style: const pw.TextStyle(fontSize: 12)),
          ),
        pw.SizedBox(height: 16),
        pw.Text('Generated by KharchaBook',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey)),
      ],
    ));
    final safeName = person.replaceAll(RegExp(r'[^A-Za-z0-9-]+'), '-');
    await Printing.sharePdf(
        bytes: await doc.save(), filename: 'kharchabook-$safeName.pdf');
  }

  static Future<void> sharePdf(List<Txn> list, String title, String symbol) async {
    final doc = pw.Document();
    String m(double v) => '$symbol ${v.toStringAsFixed(2)}';
    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      build: (c) => [
        pw.Text('KharchaBook - $title',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 8),
        pw.Text('Income: ${m(Calculations.totalIncome(list))}   '
            'Expense: ${m(Calculations.totalExpense(list))}   '
            'Balance: ${m(Calculations.balance(list))}'),
        pw.SizedBox(height: 12),
        pw.TableHelper.fromTextArray(
          headers: ['Date', 'Type', 'Category', 'Amount', 'Wallet', 'Note'],
          data: list
              .map((t) => [
                    DateFormat('dd MMM yyyy').format(t.date),
                    t.type.name,
                    t.category,
                    m(t.amount),
                    t.wallet,
                    t.note,
                  ])
              .toList(),
        ),
        pw.SizedBox(height: 16),
        pw.Text('Generated by KharchaBook',
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey)),
      ],
    ));
    await Printing.sharePdf(bytes: await doc.save(), filename: 'kharchabook.pdf');
  }

  static Future<File> _tempFile(String name, String content) async {
    final dir = await getTemporaryDirectory();
    return File('${dir.path}/$name').writeAsString(content);
  }
}
