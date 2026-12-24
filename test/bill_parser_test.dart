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

    test('light bill: payable by due date beats arrears and after-due', () {
      final b = BillParser.parse('''
Torrent Power Ltd
Consumer No 12345678
Units Consumed 214
Energy Charges 812.40
Fixed Charges 95.00
Electricity Duty 68.20
Arrears 340.00
Amount Payable by Due Date 975.60
Amount Payable after Due Date 1024.38
Due Date 15-01-2027
''', now: now);
      expect(b.amount, 975.60);
      expect(b.amountAlternatives, isNot(contains(1024.38)));
      expect(BillParser.seedCategory(b), 'Bills');
    });

    test('light bill: net payable and date on same line', () {
      final b = BillParser.parse('''
Dakshin Gujarat Vij Company Ltd
Previous Balance 120.00
Current Bill Amount 730.00
Net Payable 850.00 Due Date 10/01/2027
''', now: now);
      expect(b.amount, 850);
    });

    test('light bill: Gujarati total label', () {
      final b = BillParser.parse('''
વીજ બિલ
બાકી 200.00
કુલ ચૂકવવાપાત્ર રકમ 640.00
''', now: now);
      expect(b.amount, 640);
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

  group('amount/date candidates + label learning (v2.1.1)', () {
    const lightBill = '''
Torrent Power Ltd
Consumer No 12345678
Bill Date 20-12-2026
Units Consumed 214
Energy Charges 812.40
Fixed Charges 95.00
Electricity Duty 68.20
Arrears 340.00
Amount Payable by Due Date 975.60
Amount Payable after Due Date 1024.38
Due Date 15-01-2027
''';

    test('ALL amounts are candidates with labels; traps not pre-selected',
        () {
      final b = BillParser.parse(lightBill, now: now);
      expect(b.amount, 975.60);
      final values = b.amountCandidates.map((c) => c.value).toList();
      expect(values,
          containsAll([812.40, 95.00, 68.20, 340.00, 975.60, 1024.38]));
      expect(values, isNot(contains(12345678.0))); // consumer no
      expect(values, isNot(contains(214.0))); // units
      AmountCandidate byValue(double v) =>
          b.amountCandidates.firstWhere((c) => c.value == v);
      expect(byValue(975.60).label, contains('Payable by Due Date'));
      expect(byValue(340).label, 'Arrears');
      expect(byValue(1024.38).label, contains('after Due Date'));
      expect(byValue(1024.38).score, lessThan(0));
      expect(b.amountCandidates.first.value, 975.60); // ranked first
    });

    test('bill date vs due date candidates; future due not pre-selected',
        () {
      final b = BillParser.parse(lightBill, now: now);
      expect(b.date, DateTime(2026, 12, 20));
      final labels = b.dateCandidates.map((c) => c.label).toList();
      expect(labels, containsAll(['Bill Date', 'Due Date']));
      expect(b.dateCandidates.map((c) => c.date),
          contains(DateTime(2027, 1, 15)));
      expect(b.dateCandidates.first.date, DateTime(2026, 12, 20));
    });

    test('only a future due date: date null but chip candidate exists', () {
      final b = BillParser.parse(
          'City Power\nNet Payable 850.00\nDue Date 15-01-2027',
          now: now);
      expect(b.amount, 850);
      expect(b.date, isNull);
      expect(b.dateCandidates.single.date, DateTime(2027, 1, 15));
      expect(b.dateCandidates.single.label, 'Due Date');
    });

    test('learned label re-picks amount on the next bill', () {
      const bill = '''
Dakshin Gujarat Vij Company Ltd
Bill Date 20-12-2026
Current Bill Amount 730.00
Arrears 120.00
Net Payable 850.00
''';
      final plain = BillParser.parse(bill, now: now);
      expect(plain.amount, 850); // parser default: net payable
      // User had tapped "Current Bill Amount" last time for this merchant.
      final learned = BillParser.applyPreferredAmountLabel(
          plain, 'current bill amount');
      expect(learned.amount, 730);
      expect(learned.appliedAmountLabel, 'current bill amount');
      expect(learned.amountConfidence, greaterThan(0.9));
      // Same via parse() parameter.
      final viaParse = BillParser.parse(bill,
          now: now, preferredAmountLabel: 'Current Bill Amount');
      expect(viaParse.amount, 730);
      // Label absent on this bill -> unchanged, chips still offered.
      final noMatch =
          BillParser.applyPreferredAmountLabel(plain, 'total due now');
      expect(noMatch.amount, 850);
      expect(noMatch.appliedAmountLabel, '');
      // The picked candidate yields a learnable label.
      final picked = plain.amountCandidates
          .firstWhere((c) => c.value == 730);
      expect(BillParser.learnableAmountLabel(picked), 'current bill amount');
      expect(
          BillParser.learnableAmountLabel(
              const AmountCandidate(value: 10, label: 'Amount')),
          '');
    });

    test('merchant rule carries preferred label through DB map', () {
      const rule = MerchantRule(
          keyType: 'name',
          key: 'torrent power',
          category: 'Bills',
          preferredAmountLabel: 'net payable');
      final back = MerchantRule.fromMap(rule.toMap());
      expect(back.preferredAmountLabel, 'net payable');
      // Old rows without the column still load.
      final old = MerchantRule.fromMap(
          {'keyType': 'name', 'key': 'x', 'category': 'Other'});
      expect(old.preferredAmountLabel, '');
    });

    test('receipt candidates include items/tax/cash, ids excluded', () {
      final b = BillParser.parse('''
D-MART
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
''', now: now);
      final values = b.amountCandidates.map((c) => c.value).toList();
      expect(values,
          containsAll([499.0, 425.0, 924.0, 23.10, 970.20, 1000.0, 29.80]));
      expect(values, isNot(contains(2026.0))); // invoice fragment
      expect(values, isNot(contains(118.0)));
      expect(
          b.amountCandidates
              .where((c) => c.value == 23.10)
              .map((c) => c.label),
          containsAll(['CGST', 'SGST']));
      expect(b.amount, 970.20);
      expect(b.amountAlternatives, isNot(contains(1000.0)));
    });

    test('amount standing alone under its heading borrows the label', () {
      final b = BillParser.parse(
          'Sharma Store\nDate: 20/12/2026\nGrand Total\n970.20',
          now: now);
      expect(b.amount, 970.20);
      expect(b.amountCandidates.first.label, 'Grand Total');
    });

    test('UPI balance is a chip but never the amount', () {
      final b = BillParser.parse('''
Transaction Successful
Paid to
Ramesh Tea Stall
rameshtea@ybl
₹40
10:25 am on 16 August 2026
Available Balance ₹12,345.00
UTR: 598765432109
''', now: now);
      expect(b.amount, 40);
      final balance =
          b.amountCandidates.firstWhere((c) => c.value == 12345);
      expect(balance.label, contains('Balance'));
      expect(balance.score, lessThan(0));
      expect(b.amountAlternatives, isNot(contains(12345.0)));
    });
  });

  group('real bill formats (generic samples)', () {
    test('Paytm receipt: Paid Successfully + To: + time-first date', () {
      final b = BillParser.parse('''
Paid Successfully
₹75
To: DMART
UPI ID: dmartstore@hdfcbank
From: Test User
UPI Ref No: 123456789012
04:56 PM, 22 Dec 2026
''', now: now);
      expect(b.kind, BillKind.upi);
      expect(b.app, 'Paytm');
      expect(b.status, PaymentStatus.success);
      expect(b.amount, 75);
      expect(b.merchant, 'DMART');
      expect(b.vpa, 'dmartstore@hdfcbank');
      expect(b.utr, '123456789012');
      expect(b.date, DateTime(2026, 12, 22, 16, 56));
    });

    test('handwritten cash memo: total label, qty not a candidate', () {
      final b = BillParser.parse('''
Cash Memo
Date 22/12/2026
Rice 2 250 500
Dal 1 300 300
Oil 1 400 400
Total 1200
''', now: now);
      expect(b.amount, 1200);
      final values = b.amountCandidates.map((c) => c.value).toList();
      expect(values, containsAll([500.0, 300.0, 400.0, 1200.0]));
      expect(values, isNot(contains(2.0))); // qty
      expect(values, isNot(contains(1.0))); // qty
    });

    test('handwritten total variants: below label, garbled, confusable',
        () {
      expect(
          BillParser.parse('Cash Memo\nTotal\n1200', now: now).amount, 1200);
      expect(BillParser.parse('Cash Memo\nTota1 1200', now: now).amount,
          1200);
      expect(BillParser.parse('Cash Memo\nTotal 12OO', now: now).amount,
          1200);
    });

    test('Gujarati electricity bill: payable beats total and subsidy', () {
      final b = BillParser.parse('''
દક્ષિણ ગુજરાત વીજ કંપની લિમિટેડ
ગ્રાહક નંબર 12345678
બિલ તારીખ 20-12-2026
કુલ વપરાશ 214
ઊર્જા ચાર્જ 812.40
સ્થિર ચાર્જ 95.00
બાકી રકમ 340.00
કુલ બિલ રકમ 5510.50
સરકારી સહાય 4569.52
ચૂકવવાપાત્ર રકમ 940.98
છેલ્લી તારીખ 15-01-2027
''', now: now);
      expect(b.amount, 940.98);
      expect(b.date, DateTime(2026, 12, 20));
      final values = b.amountCandidates.map((c) => c.value).toList();
      expect(values, containsAll([5510.50, 4569.52, 940.98]));
      expect(values, isNot(contains(214.0))); // units
      expect(values, isNot(contains(12345678.0))); // consumer no
      expect(BillParser.seedCategory(b), 'Bills');
    });

    test('utility payable by difference when labels unreadable', () {
      // Gujarati labels do not OCR on-device; numbers alone must still
      // surface payable = total - subsidy as the pre-selected amount.
      final b = BillParser.parse('''
Electricity Bill
20-12-2026
812.40
95.00
5510.50
4569.52
940.98
''', now: now);
      expect(b.amount, 940.98);
      expect(b.amountCandidates.map((c) => c.value),
          containsAll([5510.50, 4569.52, 940.98]));
    });

    test('transliterated Gujarati payable label', () {
      final b = BillParser.parse('''
Vij Bill
Kul Bill Rakam 5510.50
Sarkari Sahay 4569.52
Chukavvapatra Rakam 940.98
''', now: now);
      expect(b.amount, 940.98);
    });
  });


  group('bill-format corpus: label ladder + traps', () {
    // Samples from the Indian bill-format research (~90 issuer variants),
    // generic names/numbers only.
    final cases = <(String, String, double)>[
      ('MSEDCL due-date amount beats current/after-due/deposit', """
Maharashtra State Electricity Distribution
Consumer No 123456789012
Bill Date: 07-FEB-25
Total Current Bill 540.00
Net Arrears 120.00
If Paid After Due Date: 660.00
Due Date: 27-FEB-25 550.00
Security Deposit 3000.00
""", 550),
      ('DMart MRP/savings decoys', """
DMart
Tax Invoice
Total MRP Value 1500.00
YOUR SAVINGS: 250.00
SUB TOTAL 1200.00
Delivery Charges 50.00
AMOUNT PAYABLE: 1250.00
""", 1250),
      ('credit card minimum due decoy', """
Bank Credit Card Statement
Statement Date 10-12-2026
Payment Due Date 28-12-2026
Previous Balance 5000.00
Minimum Amount Due 500.00
Total Amount Due 12500.00
Credit Limit 100000.00
""", 12500),
      ('insurance sum assured decoy', """
LIC Renewal Premium Receipt
Date 15-12-2026
Instalment Premium 8500.00
Sum Assured 500000.00
Late Fee 100.00
Grand Total 8600.00
Next Due 15-06-2027
""", 8600),
      ('Amazon TOTAL row tax first, payable last', """
Tax Invoice
Sold By: Example Seller Pvt Ltd
Order Date 01.12.2026
Invoice Date 02.12.2026
TOTAL: 152.39 999.00
""", 999),
      ('petrol rate/volume decoys', """
Example Petrol Pump
Date 20-12-2026
Product MS
Rate 96.50
Volume 10.36
Sale Amount 1000.00
""", 1000),
      ('hospital net total, advance/balance chips', """
Example Hospital
Bill Date 18-12-2026
Gross Amount 50000.00
Discount 5000.00
Net Amount 45000.00
Advance Paid 20000.00
Balance Due 25000.00
""", 45000),
      ('school total received beats total due', """
Example School
Receipt Date 10-12-2026
Tuition Fee 12000.00
Total Due 15000.00
Concession 1000.00
Total Received 14000.00
""", 14000),
      ('telecom payable-after decoy', """
Vi Bill
Invoice Date 25.12.2026
Due Date 04 Jan 2027
Current Charges 499.00
Payable After 04 Jan 2027 599.00
Total Payable Amount 499.00
""", 499),
      ('LPG final price, net due zero', """
Indane Tax Invoice
Tax Invoice Date 12-12-2026
Final Price 903.00
Amount Paid 903.00
Net Due 0.00
""", 903),
      ('IRCTC total fare beats ticket fare', """
IRCTC ERS
Booking Date 01-12-2026
Journey Date 25-12-2026
Ticket Fare 850.00
Convenience Fee 35.40
Total Fare 885.40
""", 885.40),
      ('rent receipt, deposit decoy', """
Rent Receipt
Date 05-12-2026
Received with thanks a sum of Rs. 8000
Monthly Rent 8000.00
Security Deposit 16000.00
""", 8000),
      ('Hindi kul rashi', """
किराना दुकान
दिनांक 20-12-2026
सामान 500
कुल राशि 1302
""", 1302),
      ('billing history ignored', """
Electricity Bill
Bill Date 20-12-2026
Amount Payable 940.98
Billing History
Nov 2026 1100.00
Oct 2026 1250.00
""", 940.98),
      ('restaurant grand total', """
Example Restaurant
Date 22-12-2026
Subtotal 1000.00
CGST 25.00
SGST 25.00
Grand Total 1050.00
""", 1050),
      ('society grand total beats current charges', """
Example Society
Bill Date 01-12-2026
Due Date 10-12-2026
Total Current Charges 2500.00
Arrears 500.00
Grand Total 3000.00
""", 3000),
    ];
    for (final (name, text, amount) in cases) {
      test(name, () {
        expect(BillParser.parse(text, now: now).amount, amount);
      });
    }

    test('date ladder: booking/order beats journey/invoice', () {
      final irctc = BillParser.parse(
          'IRCTC\nBooking Date 01-12-2026\nJourney Date 25-12-2026\n'
          'Total Fare 885.40',
          now: now);
      expect(irctc.date, DateTime(2026, 12, 1));
      final amazon = BillParser.parse(
          'Tax Invoice\nSold By: Example Seller Pvt Ltd\n'
          'Order Date 01.12.2026\nInvoice Date 02.12.2026\n'
          'TOTAL: 152.39 999.00',
          now: now);
      expect(amazon.date, DateTime(2026, 12, 1));
      expect(amazon.merchant, 'Example Seller Pvt Ltd');
    });

    test('DD-MMM-YY date format (MSEDCL)', () {
      final b = BillParser.parse(
          'Bill Date: 07-FEB-25\nDue Date: 27-FEB-25 550.00', now: now);
      expect(b.date, DateTime(2025, 2, 7));
      expect(b.amount, 550);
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
    expect(back.amountCandidates.map((c) => c.value),
        b.amountCandidates.map((c) => c.value));
    expect(back.dateCandidates.map((c) => c.date),
        b.dateCandidates.map((c) => c.date));
  });

  test('old draft JSON without candidates still loads with chips', () {
    final back = ParsedBill.fromJson({
      'kind': 'receipt',
      'amount': 450.0,
      'amountAlternatives': [500.0],
      'merchant': 'Old Shop',
      'date': '2026-12-20T00:00:00.000',
    });
    expect(back.amountCandidates.map((c) => c.value), [450.0, 500.0]);
    expect(back.dateCandidates.single.date, DateTime(2026, 12, 20));
  });
}
