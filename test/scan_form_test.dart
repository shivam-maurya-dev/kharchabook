import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/bill_parser.dart';
import 'package:kharchabook/core/feature_logic.dart';

ParsedBill _bill({
  BillKind kind = BillKind.receipt,
  bool isIncome = false,
  String merchant = 'DMART',
  String paymentMode = 'UPI',
}) =>
    ParsedBill(
      kind: kind,
      isIncome: isIncome,
      amount: 75,
      merchant: merchant,
      date: DateTime(2026, 12, 22, 16, 56),
      paymentMode: paymentMode,
    );

void main() {
  group('scan autofill per tab', () {
    test('expense tab fills amount/payee/date/mode/category', () {
      final fill = FeatureLogic.scanAutofill(_bill(),
          tab: 'expense',
          categoryGuess: 'Groceries',
          categories: ['Food', 'Groceries', 'Other']);
      expect(fill.amount, 75);
      expect(fill.payee, 'DMART');
      expect(fill.date, DateTime(2026, 12, 22, 16, 56));
      expect(fill.paymentMode, 'UPI');
      expect(fill.category, 'Groceries');
      expect(fill.warning, isEmpty);
    });

    test('category guess outside the tab is dropped', () {
      final fill = FeatureLogic.scanAutofill(_bill(),
          tab: 'income',
          categoryGuess: 'Groceries',
          categories: ['Salary', 'Other Income']);
      expect(fill.category, isNull);
    });

    test('received screenshot on expense tab warns, tab unchanged', () {
      final fill = FeatureLogic.scanAutofill(
          _bill(kind: BillKind.upi, isIncome: true),
          tab: 'expense');
      expect(fill.warning, contains('money received'));
      expect(fill.amount, 75);
    });

    test('paid screenshot on income tab warns', () {
      final fill = FeatureLogic.scanAutofill(
          _bill(kind: BillKind.upi, isIncome: false),
          tab: 'income');
      expect(fill.warning, contains('money paid'));
    });

    test('transfer: no category, matching wallet becomes To wallet', () {
      final fill = FeatureLogic.scanAutofill(_bill(merchant: 'SBI Bank'),
          tab: 'transfer',
          categoryGuess: 'Groceries',
          categories: ['Groceries'],
          wallets: ['Cash', 'SBI'],
          fromWallet: 'Cash');
      expect(fill.category, isNull);
      expect(fill.toWallet, 'SBI');
      expect(fill.amount, 75);
    });

    test('transfer: from-wallet match is not reused as To wallet', () {
      final fill = FeatureLogic.scanAutofill(_bill(merchant: 'Cash'),
          tab: 'transfer', wallets: ['Cash', 'Bank'], fromWallet: 'Cash');
      expect(fill.toWallet, isNull);
    });
  });
}
