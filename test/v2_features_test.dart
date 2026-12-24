import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/feature_logic.dart';

void main() {
  group('split', () {
    test('dinner 1200, 4 people, Shivam paid', () {
      final bal = FeatureLogic.splitBalances([
        (
          paidBy: 'Shivam',
          amount: 1200.0,
          participants: ['Shivam', 'A', 'B', 'C'],
          settled: <String>{},
        )
      ]);
      expect(bal['Shivam'], 900);
      expect(bal['A'], -300);
      final transfers = FeatureLogic.simplifyDebts(bal);
      expect(transfers.length, 3);
      expect(transfers.every((t) => t.to == 'Shivam' && t.amount == 300), isTrue);
    });
    test('settled person removed', () {
      final bal = FeatureLogic.splitBalances([
        (
          paidBy: 'Shivam',
          amount: 1200.0,
          participants: ['Shivam', 'A', 'B', 'C'],
          settled: {'A'},
        )
      ]);
      expect(bal.containsKey('A'), isFalse);
      expect(bal['Shivam'], 600);
    });
    test('equal split remainder paise', () {
      final shares = FeatureLogic.equalSplit(100, ['A', 'B', 'C']);
      expect(shares.values.fold(0.0, (a, b) => a + b), closeTo(100, 0.001));
    });
  });

  group('udhaar', () {
    test('lent minus repaid', () {
      expect(
          FeatureLogic.udhaarBalance([
            (lent: true, amount: 1000.0, repaid: 400.0),
            (lent: false, amount: 200.0, repaid: 0.0),
          ]),
          400);
    });
    test('upi link', () {
      expect(
          FeatureLogic.upiSettleLink(upiId: 'a@okhdfc', name: 'Shivam', amount: 300),
          contains('upi://pay?pa=a%40okhdfc'));
    });
  });

  group('safe to spend', () {
    test('salary day period', () {
      final p = FeatureLogic.period(DateTime(2026, 12, 24), 7);
      expect(p.start, DateTime(2026, 12, 7));
      expect(p.end, DateTime(2027, 1, 7));
      final p2 = FeatureLogic.period(DateTime(2026, 12, 3), 7);
      expect(p2.start, DateTime(2026, 11, 7));
    });
    test('per day', () {
      final v = FeatureLogic.safeToSpendPerDay(
          budget: 30000,
          spent: 10000,
          now: DateTime(2026, 12, 24),
          periodEnd: DateTime(2027, 1, 3));
      expect(v, 2000);
    });
    test('crossed 80', () {
      expect(FeatureLogic.crossed80(700, 850, 1000), isTrue);
      expect(FeatureLogic.crossed80(850, 900, 1000), isFalse);
    });
  });

  group('parser', () {
    test('UPI debit SMS', () {
      final p = FeatureLogic.parsePaymentText(
          'Rs.450.00 debited from A/c XX1234 to SWIGGY on 24-12-26 via UPI Ref 123');
      expect(p, isNotNull);
      expect(p!.amount, 450);
      expect(p.isDebit, isTrue);
      expect(p.payee, contains('SWIGGY'));
    });
    test('credit', () {
      final p = FeatureLogic.parsePaymentText(
          'INR 20000 credited to your account from EMPLOYER');
      expect(p!.isDebit, isFalse);
    });
    test('junk returns null', () {
      expect(FeatureLogic.parsePaymentText('hello world'), isNull);
      expect(FeatureLogic.parsePaymentText(''), isNull);
      expect(FeatureLogic.parsePaymentText('Your OTP is 123456'), isNull);
    });
    test('bare amount without currency prefix (paste-SMS bug)', () {
      final p = FeatureLogic.parsePaymentText(
          'A/c XX1234 debited by 500.00 on 24-12-26. Avl Bal Rs.9000');
      expect(p, isNotNull);
      expect(p!.amount, 500);
      expect(p.isDebit, isTrue);
      final q = FeatureLogic.parsePaymentText('You paid 500 to Ramesh via UPI');
      expect(q!.amount, 500);
      expect(q.isDebit, isTrue);
      expect(q.payee, contains('Ramesh'));
      final r = FeatureLogic.parsePaymentText(
          '500.00 credited to your account from EMPLOYER');
      expect(r!.amount, 500);
      expect(r.isDebit, isFalse);
    });
    test('balance amount is not the transaction amount', () {
      final p = FeatureLogic.parsePaymentText(
          'Amt: 1,250.50 spent at DMART. Avl Bal Rs.9,000.00');
      expect(p!.amount, 1250.50);
      expect(p.isDebit, isTrue);
    });
    test('bank Dr./Cr. SMS: amount first, payee from VPA, ref/date', () {
      // Abbreviated direction both ways; AvlBal is not the amount.
      final p = FeatureLogic.parsePaymentText(
          'Rs.250.00 Dr. from A/C XXXXXX1234 and Cr. to '
          'someshop.98765432@okbank. Ref:111122223333. '
          'AvlBal:Rs999.00(2026:01:02 03:04:05). '
          'Not you? Call 1800000000/5000-BOB');
      expect(p, isNotNull);
      expect(p!.amount, 250);
      expect(p.isDebit, isTrue);
      expect(p.payee, 'Someshop');
      expect(p.vpa, 'someshop.98765432@okbank');
      expect(p.ref, '111122223333');
      expect(p.date, DateTime(2026, 1, 2));
      expect(p.source, 'BOB');
    });
    test('bank Cr./Dr. SMS is credit from the sender VPA', () {
      final p = FeatureLogic.parsePaymentText(
          'Rs.1,500.00 Cr. to A/C XXXXXX1234 and Dr. from '
          'friendname@okbank. Ref:444455556666. '
          'AvlBal:Rs2,499.00(2026:01:03 04:05:06). '
          'Not you? Call 1800000000/5000-BOB');
      expect(p, isNotNull);
      expect(p!.amount, 1500);
      expect(p.isDebit, isFalse);
      expect(p.payee, 'Friendname');
      expect(p.ref, '444455556666');
      expect(p.date, DateTime(2026, 1, 3));
    });
    test('partial SMS salvages payee/ref/date, balance not amount', () {
      // Amount + debited line missing (copied from the middle).
      const partialText = 'someshop.12345678@okbank. Ref:111122223333. '
          'AvlBal:Rs999.00(2026:01:02 03:04:05). Not you? Call 1800000000-BANK';
      expect(FeatureLogic.parsePaymentText(partialText), isNull);
      final p = FeatureLogic.parsePartialPaymentText(partialText);
      expect(p, isNotNull);
      expect(p!.payee, contains('Someshop'));
      expect(p.vpa, 'someshop.12345678@okbank');
      expect(p.ref, '111122223333');
      expect(p.date, DateTime(2026, 1, 2));
    });
    test('partial SMS with nothing salvageable returns null', () {
      expect(FeatureLogic.parsePartialPaymentText('hello world'), isNull);
      expect(FeatureLogic.parsePartialPaymentText(''), isNull);
      expect(
          FeatureLogic.parsePartialPaymentText('AvlBal:Rs999.00 only'),
          isNull);
    });
    test('received payment is credit, not debit', () {
      final p = FeatureLogic.parsePaymentText(
          'Payment of Rs.2000 received from Priya via UPI');
      expect(p!.amount, 2000);
      expect(p.isDebit, isFalse);
      expect(p.payee, contains('Priya'));
    });
    test('receipt OCR total and date', () {
      final r = FeatureLogic.parseReceipt(
          'Hotel Bill\nDate 24/12/2026\nItem 200\nGrand Total 1,250.50');
      expect(r.amount, 1250.50);
      expect(r.date, DateTime(2026, 12, 24));
    });
  });

  group('calculator and net worth', () {
    test('expression', () {
      expect(FeatureLogic.evalExpression('120+80'), 200);
      expect(FeatureLogic.evalExpression('3*250+50'), 800);
      expect(FeatureLogic.evalExpression('(100+50)/3'), 50);
      expect(FeatureLogic.evalExpression('abc'), isNull);
    });
    test('net worth', () {
      expect(
          FeatureLogic.netWorth(
              assets: 50000, cardDue: 5000, emiLeft: 10000, borrowed: 2000),
          33000);
    });
  });
}
