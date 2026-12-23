import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/calculations.dart';
import 'package:kharchabook/domain/transaction.dart';
import 'package:kharchabook/domain/wallet.dart';

Txn t(double amount, TxnType type,
        {String category = 'Food',
        String wallet = 'Cash',
        String toWallet = '',
        DateTime? date}) =>
    Txn(
      amount: amount,
      category: category,
      type: type,
      date: date ?? DateTime(2026, 12, 10),
      wallet: wallet,
      toWallet: toWallet,
    );

void main() {
  group('Calculations', () {
    final list = [
      t(50000, TxnType.income, category: 'Salary', wallet: 'Bank'),
      t(500, TxnType.expense),
      t(1500, TxnType.expense, category: 'Travel'),
      t(2000, TxnType.transfer, wallet: 'Bank', toWallet: 'Cash'),
    ];

    test('total income / expense / balance', () {
      expect(Calculations.totalIncome(list), 50000);
      expect(Calculations.totalExpense(list), 2000);
      expect(Calculations.balance(list), 48000);
    });

    test('expense by category', () {
      final map = Calculations.expenseByCategory(list);
      expect(map['Food'], 500);
      expect(map['Travel'], 1500);
    });

    test('wallet balance with transfer', () {
      const bank = Wallet(name: 'Bank', type: 'Bank', openingBalance: 1000);
      const cash = Wallet(name: 'Cash', type: 'Cash');
      expect(Calculations.walletBalance(bank, list), 49000);
      expect(Calculations.walletBalance(cash, list), 0);
    });

    test('budget usage and alerts', () {
      expect(Calculations.budgetUsage(800, 1000), 0.8);
      expect(Calculations.isNearBudget(850, 1000), isTrue);
      expect(Calculations.isOverBudget(1200, 1000), isTrue);
      expect(Calculations.isOverBudget(500, 0), isFalse);
    });

    test('monthly expenses length and values', () {
      final monthly =
          Calculations.monthlyExpenses(list, DateTime(2026, 12, 15));
      expect(monthly.length, 6);
      expect(monthly.last, 2000);
    });

    test('inMonth filters correctly', () {
      final other = t(100, TxnType.expense, date: DateTime(2026, 11, 5));
      expect(Calculations.inMonth([...list, other], 2026, 12).length, 4);
    });
  });
}
