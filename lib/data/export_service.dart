import 'dart:convert';
import 'dart:io';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import '../core/calculations.dart';
import '../domain/budget.dart';
import '../domain/goal.dart';
import '../domain/reminder.dart';
import '../domain/transaction.dart';
import '../domain/wallet.dart';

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
    final json = jsonEncode({
      'app': 'KharchaBook',
      'version': 6,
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
    final f = await _tempFile('kharchabook-backup.json', json);
    await Share.shareXFiles([XFile(f.path)], text: 'KharchaBook backup');
  }

  /// Validates that [content] really is a KharchaBook backup BEFORE any
  /// data is touched. Throws FormatException with a readable reason.
  static BackupData parseBackup(String content) {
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
    if (version is! num || version < 1 || version > 6) {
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
