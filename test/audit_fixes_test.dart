import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/currency.dart';
import 'package:kharchabook/data/export_service.dart';
import 'package:kharchabook/domain/transaction.dart';

void main() {
  group('Recurring nextDue', () {
    test('monthly clamps month-end (31 Jan -> 28 Feb)', () {
      final t = Txn(
        amount: 10000,
        category: 'Rent',
        type: TxnType.expense,
        date: DateTime(2026, 1, 31),
        isRecurring: true,
        recurrence: 'monthly',
      );
      expect(t.nextDue(), DateTime(2026, 2, 28));
      expect(t.nextDueFrom(DateTime(2026, 2, 28)), DateTime(2026, 3, 28));
    });
    test('daily/weekly/yearly', () {
      Txn make(String r) => Txn(
          amount: 1,
          category: 'Other',
          type: TxnType.expense,
          date: DateTime(2026, 12, 23),
          isRecurring: true,
          recurrence: r);
      expect(make('daily').nextDue(), DateTime(2026, 12, 24));
      expect(make('weekly').nextDue(), DateTime(2026, 12, 30));
      expect(make('yearly').nextDue(), DateTime(2027, 12, 23));
    });
    test('non-recurring has no next due', () {
      final t = Txn(
          amount: 1,
          category: 'Other',
          type: TxnType.expense,
          date: DateTime(2026, 1, 1));
      expect(t.nextDue(), isNull);
    });
  });

  group('Money formatting keeps paise', () {
    test('250.50 does not become 251', () {
      final s = formatMoney(250.50, currencies.first);
      expect(s, contains('250.50'));
    });
  });

  group('CSV import parsing', () {
    test('parses KharchaBook export format incl quoted note', () {
      const csv = 'Date,Type,Category,Amount,Wallet,ToWallet,Payment Mode,Note,Recurring\n'
          '2026-12-01,expense,Food,250.50,Cash,,UPI,"chai, nashta",none\n'
          '2026-12-02,income,Salary,50000,Bank,,Bank,,monthly\n'
          'bad,row,here,x,,,,,\n';
      final result = ExportService.parseCsv(csv);
      expect(result.txns.length, 2);
      expect(result.skipped, 1);
      expect(result.txns.first.amount, 250.50);
      expect(result.txns.first.note, 'chai, nashta');
      expect(result.txns.last.isRecurring, isTrue);
    });
    test('rejects non-KharchaBook CSV', () {
      expect(() => ExportService.parseCsv('a,b,c\n1,2,3'),
          throwsFormatException);
    });
  });

  group('Backup validation', () {
    test('rejects random JSON before touching data', () {
      expect(() => ExportService.parseBackup('{"hello": 1}'),
          throwsFormatException);
      expect(() => ExportService.parseBackup('not json'),
          throwsFormatException);
      expect(() => ExportService.parseBackup('{"app":"Other","version":3}'),
          throwsFormatException);
    });
    test('accepts v3 backup with categories and settings', () {
      const json = '{"app":"KharchaBook","version":3,'
          '"transactions":[],"wallets":[],"budgets":[],"goals":[],'
          '"reminders":[],"customCategories":["Chai"],'
          '"settings":{"currency":"INR","language":"hi","dark":true}}';
      final data = ExportService.parseBackup(json);
      expect(data.customCategories, ['Chai']);
      expect(data.settings['language'], 'hi');
    });
  });
}
