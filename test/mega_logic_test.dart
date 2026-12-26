import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/mega_logic.dart';
import 'package:kharchabook/domain/transaction.dart';

Txn txn({
  double amount = 100,
  String category = 'Food',
  TxnType type = TxnType.expense,
  DateTime? date,
  String payee = '',
  String note = '',
  String tags = '',
  String utr = '',
  bool isRecurring = false,
  String recurrence = 'none',
}) => Txn(
  amount: amount,
  category: category,
  type: type,
  date: date ?? DateTime(2026, 12, 1),
  payee: payee,
  note: note,
  tags: tags,
  utr: utr,
  isRecurring: isRecurring,
  recurrence: recurrence,
);

void main() {
  group('encrypted backup', () {
    test('roundtrip, envelope shape, wrong password throws', () {
      const plain = '{"txns":[{"amount":450,"payee":"Swiggy ₹"}]}';
      final encrypted = EncryptedBackup.encrypt(plain, 'mera-password-123');
      expect(EncryptedBackup.isEncrypted(encrypted), isTrue);
      expect(EncryptedBackup.isEncrypted(plain), isFalse);
      expect(encrypted.contains('Swiggy'), isFalse);
      final env = jsonDecode(encrypted) as Map<String, dynamic>;
      expect(env['app'], 'KharchaBookEncrypted');
      expect(env['version'], 8);
      expect(EncryptedBackup.decrypt(encrypted, 'mera-password-123'), plain);
      expect(
        () => EncryptedBackup.decrypt(encrypted, 'galat-password'),
        throwsFormatException,
      );
      // Tampering is caught by the MAC.
      final tampered = encrypted.replaceFirst(
        env['ciphertext'] as String,
        base64Encode(List<int>.filled(10, 7)),
      );
      expect(
        () => EncryptedBackup.decrypt(tampered, 'mera-password-123'),
        throwsFormatException,
      );
      // Random salt/nonce: same input encrypts differently.
      expect(
        EncryptedBackup.encrypt(plain, 'mera-password-123'),
        isNot(encrypted),
      );
    });
  });

  group('statement parser', () {
    test('CSV with debit/credit columns and Indian dates', () {
      final rows = StatementParser.parseCsvText(
        'Date,Narration,Debit,Credit,Balance,Ref No\n'
        '01/12/2026,UPI/SWIGGY,"450.00",,"9,550.00",402312345678\n'
        '02-12-26,SALARY ACME,,"50,000.00","59,550.00",\n'
        '03/12/2026,ATM WDL,"2,000.00",,"57,550.00",\n',
      );
      expect(rows.length, 3);
      expect(rows[0].amount, 450);
      expect(rows[0].isDebit, isTrue);
      expect(rows[0].date, DateTime(2026, 12, 1));
      expect(rows[0].ref, '402312345678');
      expect(rows[0].dedupeKey, 'ref:402312345678');
      expect(rows[1].isDebit, isFalse);
      expect(rows[1].amount, 50000);
      expect(rows[2].date, DateTime(2026, 12, 3));
    });

    test('CSV with single amount column, Dr/Cr and parentheses', () {
      final rows = StatementParser.parseCsvText(
        'Txn Date;Particulars;Amount;Balance\n'
        '05/12/2026;NEFT AMAZON;1,299.00 Dr;8,000.00\n'
        '06/12/2026;REFUND AMAZON;1,299.00 Cr;9,299.00\n'
        '07/12/2026;CHARGES;(59.00);9,240.00\n',
      );
      expect(rows.length, 3);
      expect(rows[0].isDebit, isTrue);
      expect(rows[1].isDebit, isFalse);
      expect(rows[2].isDebit, isTrue);
      expect(rows[2].amount, 59);
    });

    test('paste SMS / UPI text, multiple messages', () {
      final rows = StatementParser.parseText(
        'Rs.450 debited from A/c XX1234 to SWIGGY via UPI Ref 402312345678\n'
        'Rs.50,000 credited to your A/c XX1234 salary\n'
        'You paid 200 to Ramesh via UPI',
      );
      expect(rows.length, 3);
      expect(rows[0].isDebit, isTrue);
      expect(rows[0].amount, 450);
      expect(rows[1].isDebit, isFalse);
      expect(rows[1].amount, 50000);
      expect(rows[2].amount, 200);
      expect(rows[2].isDebit, isTrue);
    });

    test('statement text lines with balance column', () {
      final rows = StatementParser.parseText(
        '01/12/2026 UPI SWIGGY 450.00 9550.00\n'
        '02/12/2026 SALARY CREDIT 50000.00 Cr 59550.00\n'
        'Opening Balance 10000.00',
      );
      expect(rows.length, 2);
      expect(rows[0].amount, 450);
      expect(rows[0].description, contains('SWIGGY'));
      expect(rows[1].isDebit, isFalse);
      expect(rows[1].amount, 50000);
    });

    test('PDF with FlateDecode Tj text', () {
      const content =
          'BT /F1 10 Tf '
          '(01/12/2026 UPI SWIGGY 450.00 9550.00) Tj T* '
          '(02/12/2026 SALARY 50000.00 Cr 59550.00) Tj ET';
      final compressed = zlib.encode(utf8.encode(content));
      final pdf = <int>[
        ...latin1.encode(
          '%PDF-1.4\n1 0 obj<</Length ${compressed.length}'
          '/Filter/FlateDecode>>stream\n',
        ),
        ...compressed,
        ...latin1.encode('\nendstream endobj\n%%EOF'),
      ];
      final rows = StatementParser.parsePdfBytes(pdf);
      expect(rows.length, 2);
      expect(rows[0].amount, 450);
      expect(rows[0].isDebit, isTrue);
      expect(rows[1].isDebit, isFalse);
      expect(StatementParser.parseBytes(pdf, 'statement.pdf').length, 2);
    });

    test('XLSX via shared strings, serial dates', () {
      // 2026-12-01 as Excel serial (days since 1899-12-30).
      final serial = DateTime(
        2026,
        12,
        1,
      ).difference(DateTime(1899, 12, 30)).inDays;
      const shared =
          '<?xml version="1.0"?><sst>'
          '<si><t>Date</t></si><si><t>Narration</t></si>'
          '<si><t>Debit</t></si><si><t>Credit</t></si>'
          '<si><t>UPI SWIGGY</t></si><si><t>SALARY</t></si></sst>';
      final sheet =
          '<?xml version="1.0"?><worksheet><sheetData>'
          '<row r="1"><c r="A1" t="s"><v>0</v></c><c r="B1" t="s"><v>1</v></c>'
          '<c r="C1" t="s"><v>2</v></c><c r="D1" t="s"><v>3</v></c></row>'
          '<row r="2"><c r="A2"><v>$serial</v></c><c r="B2" t="s"><v>4</v></c>'
          '<c r="C2"><v>450</v></c></row>'
          '<row r="3"><c r="A3"><v>${serial + 1}</v></c>'
          '<c r="B3" t="s"><v>5</v></c><c r="D3"><v>50000</v></c></row>'
          '</sheetData></worksheet>';
      final archive = Archive()
        ..addFile(
          ArchiveFile(
            'xl/sharedStrings.xml',
            shared.length,
            utf8.encode(shared),
          ),
        )
        ..addFile(
          ArchiveFile(
            'xl/worksheets/sheet1.xml',
            sheet.length,
            utf8.encode(sheet),
          ),
        );
      final bytes = ZipEncoder().encode(archive)!;
      final rows = StatementParser.parseXlsxBytes(bytes);
      expect(rows.length, 2);
      expect(rows[0].date, DateTime(2026, 12, 1));
      expect(rows[0].amount, 450);
      expect(rows[0].isDebit, isTrue);
      expect(rows[1].isDebit, isFalse);
      expect(StatementParser.parseBytes(bytes, 'stmt.xlsx').length, 2);
    });
  });

  group('forecast and safe to spend', () {
    test('forecast combines burn, recurring and known future', () {
      final now = DateTime(2026, 12, 27);
      final txns = [
        // 90-day non-recurring spend: 9000 => -100/day burn.
        txn(amount: 9000, date: DateTime(2026, 11, 15), category: 'Food'),
        // Monthly rent template (excluded from burn, added explicitly).
        txn(
          amount: 8000,
          date: DateTime(2026, 12, 5),
          category: 'Rent',
          isRecurring: true,
          recurrence: 'monthly',
        ),
      ];
      final f = MegaLogic.forecast(
        txns: txns,
        currentBalance: 30000,
        days: 30,
        now: now,
        knownFuture: [
          (date: DateTime(2027, 1, 1), delta: 50000, label: 'Salary'),
        ],
      );
      expect(f.points.length, 30);
      expect(f.dailyBurn, -100);
      // 30000 - 30*100 burn - 8000 rent (5 Jan) + 50000 salary.
      expect(f.endBalance, 69000);
      expect(f.lowest, lessThan(30000));
      expect(f.lowestDate.isAfter(now), isTrue);
    });

    test('salary safe to spend', () {
      final perDay = MegaLogic.salarySafeToSpend(
        balance: 20000,
        upcomingBills: 5000,
        now: DateTime(2026, 12, 27),
        nextSalary: DateTime(2027, 1, 6),
      );
      expect(perDay, 1500);
      expect(
        MegaLogic.salarySafeToSpend(
          balance: 100,
          upcomingBills: 500,
          now: DateTime(2026, 12, 27),
          nextSalary: DateTime(2027, 1, 6),
        ),
        0,
      );
    });
  });

  group('recurring and subscriptions', () {
    test('detect monthly and weekly recurring', () {
      final txns = [
        for (var m = 9; m <= 12; m++)
          txn(
            amount: 649,
            category: 'Bills',
            payee: 'NETFLIX',
            date: DateTime(2026, m, 10),
          ),
        for (var w = 0; w < 4; w++)
          txn(
            amount: 500,
            category: 'Groceries',
            payee: 'BigBasket',
            date: DateTime(2026, 12, 1).add(Duration(days: 7 * w)),
          ),
        txn(amount: 123, payee: 'Random', date: DateTime(2026, 12, 20)),
      ];
      final found = MegaLogic.detectRecurring(txns);
      final netflix = found.firstWhere((r) => r.label.contains('Netflix'));
      expect(netflix.cadence, 'monthly');
      expect(netflix.count, 4);
      expect(netflix.nextDue, DateTime(2027, 1, 10));
      expect(found.any((r) => r.cadence == 'weekly'), isTrue);
    });

    test('subscription audit flags price rise', () {
      final audit = MegaLogic.subscriptionAudit([
        (name: 'Netflix', amount: 499, date: DateTime(2026, 1, 1)),
        (name: 'Netflix', amount: 649, date: DateTime(2026, 12, 1)),
        (name: 'Spotify', amount: 119, date: DateTime(2026, 1, 1)),
        (name: 'Spotify', amount: 119, date: DateTime(2026, 12, 1)),
      ]);
      expect(audit.first.name, 'Netflix');
      expect(audit.first.priceRise, isTrue);
      expect(audit.first.yearlyCost, 649 * 12);
      expect(audit.last.priceRise, isFalse);
    });
  });

  group('merchant, duplicates, refunds, transfers, search', () {
    test('cleanMerchant strips UPI/NEFT noise', () {
      expect(
        MegaLogic.cleanMerchant('UPI/402312345678/SWIGGY BANGALORE'),
        'Swiggy Bangalore',
      );
      expect(
        MegaLogic.cleanMerchant('NEFT CR-HDFC0001234-AMAZON PAY'),
        contains('Amazon'),
      );
      expect(
        MegaLogic.cleanMerchant('POS 1234 DMART MUMBAI'),
        contains('Dmart'),
      );
    });

    test('merchantCategory rules win, built-ins fill in', () {
      expect(MegaLogic.merchantCategory('UPI/SWIGGY', {}), 'Food');
      expect(
        MegaLogic.merchantCategory('UPI/SWIGGY', {'swiggy': 'Eating Out'}),
        'Eating Out',
      );
      expect(MegaLogic.merchantCategory('Unknown Shop XYZ', {}), isNull);
    });

    test('duplicate by UTR and by amount+day+payee', () {
      final existing = [
        txn(amount: 450, payee: 'Swiggy', utr: '402312345678'),
        txn(amount: 200, payee: 'Zomato', date: DateTime(2026, 12, 2)),
      ];
      expect(
        MegaLogic.isDuplicateTxn(
          txn(amount: 999, date: DateTime(2026, 12, 9), utr: '402312345678'),
          existing,
        ),
        isTrue,
      );
      expect(
        MegaLogic.isDuplicateTxn(
          txn(amount: 200, payee: 'UPI/ZOMATO', date: DateTime(2026, 12, 2)),
          existing,
        ),
        isTrue,
      );
      expect(
        MegaLogic.isDuplicateTxn(
          txn(amount: 200, payee: 'Zomato', date: DateTime(2026, 12, 3)),
          existing,
        ),
        isFalse,
      );
    });

    test('refund candidates and transfer-like', () {
      final txns = [
        txn(
          amount: 1299,
          payee: 'Amazon',
          category: 'Shopping',
          date: DateTime(2026, 12, 1),
        ),
        txn(
          amount: 1299,
          payee: 'Amazon',
          category: 'Refund',
          type: TxnType.income,
          date: DateTime(2026, 12, 5),
        ),
        txn(amount: 500, payee: 'Swiggy', date: DateTime(2026, 12, 2)),
      ];
      final refunds = MegaLogic.refundCandidates(txns);
      expect(refunds.length, 1);
      expect(refunds.single.expense.amount, 1299);

      expect(MegaLogic.isTransferLike('ATM WDL SBI'), isTrue);
      expect(MegaLogic.isTransferLike('Credit Card Bill Payment'), isTrue);
      expect(MegaLogic.isTransferLike('NEFT SELF TRANSFER'), isTrue);
      expect(MegaLogic.isTransferLike('UPI SWIGGY'), isFalse);
    });

    test('search with filters', () {
      final txns = [
        txn(
          amount: 450,
          payee: 'Swiggy',
          tags: 'food,weekend',
          date: DateTime(2026, 12, 3),
        ),
        txn(
          amount: 200,
          payee: 'Zomato',
          tags: 'food',
          date: DateTime(2026, 12, 2),
        ),
        txn(
          amount: 50000,
          category: 'Salary',
          type: TxnType.income,
          date: DateTime(2026, 12, 1),
        ),
      ];
      expect(MegaLogic.searchTxns(txns, 'swiggy').length, 1);
      expect(MegaLogic.searchTxns(txns, '', tag: 'food').length, 2);
      expect(
        MegaLogic.searchTxns(
          txns,
          '',
          type: TxnType.expense,
          minAmount: 300,
        ).length,
        1,
      );
      expect(MegaLogic.searchTxns(txns, '', maxAmount: 100), isEmpty);
    });
  });

  group('envelopes, budgeting, reconciliation', () {
    test('splitBillCategories is exact', () {
      final split = MegaLogic.splitBillCategories(1000, {
        'Food': 60,
        'Travel': 40,
      });
      expect(split['Food'], 600);
      expect(split.values.fold(0.0, (a, b) => a + b), 1000);
      final thirds = MegaLogic.splitBillCategories(100, {
        'A': 1,
        'B': 1,
        'C': 1,
      });
      expect(thirds.values.fold(0.0, (a, b) => a + b), closeTo(100, 0.001));
    });

    test('envelope status and cover move', () {
      final status = MegaLogic.envelopeStatus(
        assigned: 5000,
        spent: 6200,
        rolloverIn: 500,
      );
      expect(status.left, -700);
      expect(status.overspent, isTrue);
      expect(status.usage, greaterThan(1));
      final moved = MegaLogic.moveEnvelopeCover(
        {'Food': -700, 'Travel': 2000},
        'Travel',
        'Food',
        700,
      );
      expect(moved['Food'], 0);
      expect(moved['Travel'], 1300);
    });

    test('50/30/20, sinking fund, reconciliation', () {
      final split = MegaLogic.fiftyThirtyTwenty(50000);
      expect(split.needs, 25000);
      expect(split.wants, 15000);
      expect(split.savings, 10000);
      expect(
        MegaLogic.sinkingFundMonthly(
          target: 60000,
          due: DateTime(2027, 6, 27),
          now: DateTime(2026, 12, 27),
          saved: 12000,
        ),
        8000,
      );
      final rec = MegaLogic.reconciliation(
        appBalance: 10500,
        realBalance: 10000,
      );
      expect(rec.difference, 500);
      expect(rec.matched, isFalse);
      expect(
        MegaLogic.reconciliation(appBalance: 100, realBalance: 100).matched,
        isTrue,
      );
    });
  });

  group('splits', () {
    test('unequal, itemised, multi-payer', () {
      final unequal = MegaLogic.unequalSplit(1000, {'A': 2, 'B': 1, 'C': 1});
      expect(unequal['A'], 500);
      expect(unequal.values.fold(0.0, (a, b) => a + b), 1000);

      final itemised = MegaLogic.itemisedSplit([
        (item: 'Pizza', amount: 600, people: ['A', 'B', 'C']),
        (item: 'Cake', amount: 300, people: ['A', 'B']),
      ]);
      expect(itemised['A'], 350);
      expect(itemised['C'], 200);

      final net = MegaLogic.multiPayerBalances(
        paid: {'A': 900, 'B': 0},
        owed: {'A': 300, 'B': 600},
      );
      expect(net['A'], 600);
      expect(net['B'], -600);
    });
  });

  group('gst, financial year, debt, card', () {
    test('gst intra and inter state', () {
      final intra = MegaLogic.gstSplit(
        amountInclGst: 1180,
        ratePercent: 18,
        interState: false,
      );
      expect(intra.base, 1000);
      expect(intra.cgst, 90);
      expect(intra.sgst, 90);
      expect(intra.igst, 0);
      final inter = MegaLogic.gstSplit(
        amountInclGst: 1180,
        ratePercent: 18,
        interState: true,
      );
      expect(inter.igst, 180);
      expect(inter.base + inter.igst, inter.total);
    });

    test('financial year Apr-Mar', () {
      expect(MegaLogic.financialYear(DateTime(2026, 12, 27)), '2026-27');
      expect(MegaLogic.financialYear(DateTime(2027, 2, 1)), '2026-27');
      expect(MegaLogic.financialYear(DateTime(2027, 4, 1)), '2027-28');
      final range = MegaLogic.fyRange('2026-27');
      expect(range.start, DateTime(2026, 4, 1));
      expect(range.end, DateTime(2027, 4, 1));
    });

    test('debt payoff avalanche vs snowball, card utilisation', () {
      final debts = [
        (name: 'Card', balance: 20000.0, aprPercent: 36.0, minPayment: 1000.0),
        (name: 'Loan', balance: 5000.0, aprPercent: 12.0, minPayment: 500.0),
      ];
      final avalanche = MegaLogic.debtPayoff(
        debts,
        extraMonthly: 2000,
        avalanche: true,
      );
      final snowball = MegaLogic.debtPayoff(
        debts,
        extraMonthly: 2000,
        avalanche: false,
      );
      expect(avalanche.months, greaterThan(0));
      expect(avalanche.months, lessThan(600));
      expect(avalanche.order.toSet(), {'Card', 'Loan'});
      expect(snowball.order.first, 'Loan');
      expect(
        avalanche.totalInterest,
        lessThanOrEqualTo(snowball.totalInterest),
      );
      expect(MegaLogic.cardUtilisation(30000, 100000), 0.3);
      expect(MegaLogic.cardUtilisation(100, 0), 0);
    });
  });

  group('insights, travel, household, format, upi', () {
    test('insights include spike, top merchant, FY total', () {
      final now = DateTime(2026, 12, 20);
      final txns = [
        txn(
          amount: 1000,
          category: 'Food',
          payee: 'Swiggy',
          date: DateTime(2026, 11, 10),
        ),
        txn(
          amount: 4000,
          category: 'Food',
          payee: 'Swiggy',
          date: DateTime(2026, 12, 10),
        ),
        txn(
          amount: 2000,
          category: 'Travel',
          payee: 'IRCTC',
          date: DateTime(2026, 12, 5),
        ),
      ];
      final insights = MegaLogic.insights(txns, now);
      expect(insights.any((i) => i.title.contains('spike')), isTrue);
      expect(insights.any((i) => i.title.contains('Top merchant')), isTrue);
      expect(insights.any((i) => i.title.contains('FY 2026-27')), isTrue);
      final fy = insights.firstWhere((i) => i.title.contains('FY'));
      expect(fy.value, 7000);
    });

    test('travel convert and daily allowance', () {
      expect(MegaLogic.travelConvert(100, 83.5), 8350);
      expect(
        MegaLogic.dailyAllowance(budget: 30000, spent: 12000, daysLeft: 6),
        3000,
      );
      expect(
        MegaLogic.dailyAllowance(budget: 1000, spent: 2000, daysLeft: 6),
        0,
      );
    });

    test('household merge skips duplicates', () {
      final mine = [txn(amount: 450, payee: 'Swiggy', utr: '111')];
      final theirs = [
        txn(amount: 450, payee: 'Swiggy', utr: '111'),
        txn(amount: 300, payee: 'DMart', date: DateTime(2026, 12, 2)),
      ];
      final merged = MegaLogic.mergeHouseholdTxns(mine, theirs);
      expect(merged.added, 1);
      expect(merged.duplicates, 1);
      expect(merged.merged.length, 2);
    });

    test('lakh format', () {
      expect(MegaLogic.lakhFormat(125000), '₹1.25 L');
      expect(MegaLogic.lakhFormat(24000000), '₹2.40 Cr');
      expect(MegaLogic.lakhFormat(12345), '₹12,345');
      expect(MegaLogic.lakhFormat(999.5), '₹999.50');
      expect(MegaLogic.lakhFormat(-150000), '-₹1.50 L');
    });

    test('upi qr payload', () {
      final payload = MegaLogic.upiQrPayload(
        upiId: 'shivam@okbank',
        name: 'Shivam Maurya',
        amount: 450,
        note: 'Dinner split',
      );
      expect(payload, startsWith('upi://pay?'));
      expect(payload, contains('pa=shivam%40okbank'));
      expect(payload, contains('am=450.00'));
      expect(payload, contains('cu=INR'));
      expect(
        MegaLogic.upiQrPayload(upiId: 'a@b', name: 'A'),
        isNot(contains('am=')),
      );
    });
  });
}
