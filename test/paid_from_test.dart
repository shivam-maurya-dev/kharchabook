import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/domain/wallet.dart';
import 'package:kharchabook/presentation/screens/add_transaction_screen.dart';
import 'package:kharchabook/presentation/state/app_state.dart';

void main() {
  test('payment mode derives from wallet type, scan picks wallet', () {
    final state = AppState()
      ..wallets = const [
        Wallet(name: 'Cash', type: 'Cash'),
        Wallet(name: 'SBI', type: 'Bank'),
        Wallet(name: 'GPay', type: 'UPI'),
      ];
    expect(state.paymentModeForWallet('SBI'), 'Bank');
    expect(state.paymentModeForWallet('GPay'), 'UPI');
    expect(state.paymentModeForWallet('Cash'), 'Cash');
    expect(state.paymentModeForWallet('Unknown'), 'Cash');
    expect(state.walletForPaymentMode('UPI'), 'GPay');
    expect(state.walletForPaymentMode('Card'), isNull);
  });

  testWidgets('add form has one Paid from field, no Payment mode',
      (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final state = AppState()
      ..wallets = const [
        Wallet(name: 'Cash', type: 'Cash'),
        Wallet(name: 'Bank', type: 'Bank'),
      ];
    await tester.pumpWidget(
        MaterialApp(home: AddTransactionScreen(state: state)));
    await tester.pumpAndSettle();
    expect(find.text('Paid from'), findsOneWidget);
    expect(find.text('Payment mode'), findsNothing);
    expect(find.text('Wallet'), findsNothing);

    await tester.tap(find.text('Income'));
    await tester.pumpAndSettle();
    expect(find.text('Received in'), findsOneWidget);
    expect(find.text('Payment mode'), findsNothing);

    await tester.tap(find.text('Transfer'));
    await tester.pumpAndSettle();
    expect(find.text('From wallet'), findsOneWidget);
    expect(find.text('To wallet'), findsOneWidget);
    expect(find.text('Payment mode'), findsNothing);
  });
}
