import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/bill_parser.dart';

void main() {
  final now = DateTime(2026, 12, 24, 12);

  group('Indian amount parsing', () {
    test('lakh grouping, Rs/-, dot-thousands, Devanagari digits', () {
      expect(BillParser.parseIndianAmount('1,00,000'), 100000);
      expect(BillParser.parseIndianAmount('12,34,567.50'), 1234567.50);
      expect(BillParser.parseIndianAmount('Rs.250/-'), 250);
      expect(BillParser.parseIndianAmount('₹1,499.00'), 1499);
      expect(BillParser.parseIndianAmount('1.250'), 1250);
      expect(BillParser.parseIndianAmount('१,२५०'), 1250);
      expect(BillParser.parseIndianAmount('abc'), isNull);
    });
  });

  group('UPI screenshots', () {
    test('Google Pay completed payment', () {
      final b = BillParser.parse('''
Completed
₹119
To: Sharma Kirana Store (sharmakirana@okhdfcbank)
From: Shivam Maurya (State Bank of India) (shivam@oksbi)
25 Oct 2026, 9:19 pm
UPI transaction ID
612345678901
Google transaction ID
CICAgKjQ1abc
''', now: now);
      expect(b.kind, BillKind.upi);
      expect(b.app, 'Google Pay');
      expect(b.status, PaymentStatus.success);
      expect(b.isIncome, isFalse);
      expect(b.amount, 119);
      expect(b.merchant, 'Sharma Kirana Store');
      expect(b.vpa, 'sharmakirana@okhdfcbank');
      expect(b.utr, '612345678901');
      expect(b.date, DateTime(2026, 10, 25, 21, 19));
      expect(b.paymentMode, 'UPI');
    });

    test('PhonePe time-first date, repeated amount, UTR not T-id', () {
      final b = BillParser.parse('''
Transaction Successful
Paid to
Ramesh Tea Stall
rameshtea@ybl
₹40
10:25 am on 16 August 2026
Transfer Details
Debited from
State Bank of India ****1234
₹40
UTR: 598765432109
PhonePe Transaction ID T26081610251234567890
''', now: now);
      expect(b.app, 'PhonePe');
      expect(b.status, PaymentStatus.success);
      expect(b.amount, 40);
      expect(b.amountConfidence, greaterThan(0.9));
      expect(b.merchant, 'Ramesh Tea Stall');
      expect(b.utr, '598765432109');
      expect(b.date, DateTime(2026, 8, 16, 10, 25));
    });

    test('Paytm missing year assumes current year', () {
      final b = BillParser.parse('''
Payment Successful!
Paid to Jio Recharge
jio@paytm
₹299.00
19 Aug, 04:41 PM | Ref. No: 423456789012
''', now: now);
      expect(b.app, 'Paytm');
      expect(b.amount, 299);
      expect(b.merchant, 'Jio Recharge');
      expect(b.utr, '423456789012');
      expect(b.date, DateTime(2026, 8, 19, 16, 41));
      expect(BillParser.seedCategory(b), 'Bills');
    });

    test('BHIM failed payment is flagged, not logged as expense', () {
      final b = BillParser.parse('''
BHIM UPI
Transaction Failed
Sent To
ABC Traders
abctraders@upi
Transaction Amount: ₹ 2,807
31-10-2026 05:28 PM
RRN: 630123456789
''', now: now);
      expect(b.app, 'BHIM');
      expect(b.status, PaymentStatus.failed);
      expect(b.amount, 2807);
      expect(b.merchant, 'ABC Traders');
      expect(b.utr, '630123456789');
      expect(b.warnings.join(), contains('FAILED'));
    });

    test('pending payment', () {
      final b = BillParser.parse('''
Payment Pending
Paid to
City Electricity Board
cityelec@okaxis
₹850
20 Dec 2026, 11:00 am
UPI transaction ID: 612345678903
''', now: now);
      expect(b.status, PaymentStatus.pending);
      expect(b.warnings.join(), contains('PENDING'));
    });

    test('received money is income with sender as payee', () {
      final b = BillParser.parse('''
Money received
₹5,000
Received from
Priya Patel
priya@okaxis
25 Oct 2026, 9:19 pm
UPI transaction ID: 612345678902
Completed
''', now: now);
      expect(b.isIncome, isTrue);
      expect(b.amount, 5000);
      expect(b.merchant, 'Priya Patel');
    });

    test('generic merchant-QR name asks once, VPA still captured', () {
      final b = BillParser.parse('''
Payment Successful!
Paid to Paytm
paytmqr281005050101@ptys
₹150
19 Aug, 04:41 PM | Ref. No: 423456789013
''', now: now);
      expect(b.merchant, '');
      expect(b.vpa, 'paytmqr281005050101@ptys');
      expect(b.warnings.join(), contains('remember'));
    });

    test('status-bar clock line is ignored with geometry', () {
      final b = BillParser.parse('', now: now, lines: const [
        OcrLine('9:41', height: 20, top: 0),
        OcrLine('Payment Successful!', height: 30, top: 60),
        OcrLine('Paid to Chai Point', height: 30, top: 120),
        OcrLine('₹60', height: 60, top: 180),
        OcrLine('19 Aug, 04:41 PM', height: 24, top: 260),
      ]);
      expect(b.date, DateTime(2026, 8, 19, 16, 41));
      expect(b.amount, 60);
    });
  });

  group('receipts', () {
    test('GST bill: merchant, grand total, GSTIN, tax, invoice', () {
      final b = BillParser.parse('''
D-MART
Avenue Supermarts Ltd
Tax Invoice
GSTIN: 24AAECA1234F1Z5
Bill No: INV-2026-118
Date: 20/12/2026
Rice 5kg 499.00
Atta 10kg 425.00
Subtotal 924.00
CGST 23.10
SGST 23.10
Grand Total ₹970.20
Cash 1000.00
Change 29.80
Thank you visit again
''', now: now);
      expect(b.kind, BillKind.receipt);
      expect(b.merchant, 'D-MART');
      expect(b.amount, 970.20);
      expect(b.amountConfidence, greaterThan(0.9));
      expect(b.gstin, '24AAECA1234F1Z5');
      expect(b.invoiceNo, 'INV-2026-118');
      expect(b.subtotal, 924);
      expect(b.taxAmount, closeTo(46.20, 0.01));
      expect(b.date, DateTime(2026, 12, 20));
      expect(b.paymentMode, 'Cash');
      expect(b.amountAlternatives, isNot(contains(1000.0)));
    });

    test('total-items trap and subtotal do not win over total', () {
      final b = BillParser.parse('''
Sharma General Store
Date: 21-12-2026
Total Items: 5
Subtotal 450.00
Total 450.00
''', now: now);
      expect(b.amount, 450);
      expect(b.merchant, 'Sharma General Store');
    });

    test('lakh total on bill', () {
      final b = BillParser.parse('''
Patel Electronics
Date: 01/12/2026
Grand Total ₹1,00,000.00
''', now: now);
      expect(b.amount, 100000);
    });

    test('forceKind overrides classifier (user correction)', () {
      final b = BillParser.parse('Paid to Chai Point\n₹60',
          now: now, forceKind: BillKind.receipt);
      expect(b.kind, BillKind.receipt);
    });
  });

  group('merchant learning', () {
    const rules = [
      MerchantRule(
          keyType: 'name', key: 'd mart', category: 'Shopping'),
      MerchantRule(
          keyType: 'vpa',
          key: 'sharmakirana@okhdfcbank',
          category: 'Food'),
      MerchantRule(
          keyType: 'gstin', key: '24AAECA1234F1Z5', category: 'Shopping'),
    ];

    test('VPA key beats name, GSTIN matches, fuzzy name matches', () {
      final byVpa = BillParser.parse(
          'Completed\n₹10\nTo: Someone Else (sharmakirana@okhdfcbank)',
          now: now);
      expect(BillParser.matchRule(byVpa, rules)?.category, 'Food');

      const byGstin = ParsedBill(
          kind: BillKind.receipt,
          merchant: 'Unknown Shop',
          gstin: '24AAECA1234F1Z5');
      expect(BillParser.matchRule(byGstin, rules)?.category, 'Shopping');

      const fuzzy =
          ParsedBill(kind: BillKind.receipt, merchant: 'DMART');
      expect(BillParser.matchRule(fuzzy, rules)?.category, 'Shopping');
    });

    test('seed categories for common merchants', () {
      const swiggy = ParsedBill(kind: BillKind.upi, merchant: 'Swiggy');
      expect(BillParser.seedCategory(swiggy), 'Food');
      const irctc = ParsedBill(kind: BillKind.upi, merchant: 'IRCTC');
      expect(BillParser.seedCategory(irctc), 'Travel');
    });
  });

  group('duplicates', () {
    final existing = [
      (
        amount: 119.0,
        date: DateTime(2026, 10, 25),
        merchant: 'Sharma Kirana Store',
        utr: '612345678901',
        imageHash: 'abc123',
      ),
    ];

    test('exact UTR and exact image are hard duplicates', () {
      const byUtr = ParsedBill(
          kind: BillKind.upi, amount: 119, utr: '612345678901');
      expect(BillParser.duplicate(byUtr, existing)?.hard, isTrue);
      const byImg = ParsedBill(
          kind: BillKind.receipt, amount: 50, imageHash: 'abc123');
      expect(BillParser.duplicate(byImg, existing)?.hard, isTrue);
    });

    test('same amount+day+similar name is soft, other day is fine', () {
      final soft = ParsedBill(
          kind: BillKind.receipt,
          amount: 119,
          merchant: 'Sharma Kirana',
          date: DateTime(2026, 10, 25, 18));
      expect(BillParser.duplicate(soft, existing)?.hard, isFalse);
      final otherDay = ParsedBill(
          kind: BillKind.receipt,
          amount: 119,
          merchant: 'Sharma Kirana',
          date: DateTime(2026, 10, 26));
      expect(BillParser.duplicate(otherDay, existing), isNull);
    });
  });

  test('ParsedBill JSON round-trip (scan drafts inbox)', () {
    final b = BillParser.parse(
        'Payment Successful!\nPaid to Jio Recharge\n₹299\n'
        '19 Aug, 04:41 PM | Ref. No: 423456789012',
        now: now);
    final back = ParsedBill.fromJson(
        Map<String, dynamic>.from(b.toJson()));
    expect(back.amount, b.amount);
    expect(back.utr, b.utr);
    expect(back.date, b.date);
    expect(back.kind, b.kind);
  });
}
