import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/domain/wallet.dart';
import 'package:kharchabook/presentation/screens/features_screens.dart';
import 'package:kharchabook/presentation/screens/more_screens.dart';
import 'package:kharchabook/presentation/state/app_state.dart';
import 'package:kharchabook/presentation/widgets/swipe_actions.dart';

void main() {
  testWidgets('templates list refreshes live on state change',
      (tester) async {
    final state = AppState();
    state.features = {'templates': []};
    await tester.pumpWidget(MaterialApp(home: TemplatesScreen(state: state)));
    expect(find.text('No templates'), findsOneWidget);

    // Simulate addFeatureRow -> refresh -> notifyListeners.
    state.features = {
      'templates': [
        {
          'id': 1,
          'name': 'Chai',
          'amount': 20.0,
          'category': 'Food',
          'payee': '',
          'tags': '',
          'wallet': 'Cash',
          'note': 'Chai',
          'type': 'expense',
        }
      ]
    };
    state.notifyListeners();
    await tester.pump();
    expect(find.textContaining('Chai'), findsOneWidget);
  });

  testWidgets('wallets list refreshes live and swipe reveals actions',
      (tester) async {
    final state = AppState();
    state.wallets = [const Wallet(id: 1, name: 'Cash', type: 'Cash')];
    await tester.pumpWidget(MaterialApp(home: WalletsScreen(state: state)));
    expect(find.text('Cash'), findsWidgets);
    expect(find.text('Bank'), findsNothing);

    state.wallets = [
      ...state.wallets,
      const Wallet(id: 2, name: 'Bank', type: 'Bank', openingBalance: 500),
    ];
    state.notifyListeners();
    await tester.pump();
    expect(find.text('Bank'), findsOneWidget);

    // Swipe left on the Bank row reveals View/Edit/Delete.
    await tester.drag(find.text('Bank'), const Offset(-260, 0));
    await tester.pumpAndSettle();
    expect(find.text('View'), findsWidgets);
    expect(find.text('Edit'), findsWidgets);
    expect(find.text('Delete'), findsWidgets);
    expect(find.byType(SwipeActionRow), findsWidgets);
  });

  testWidgets('categories custom row appears live', (tester) async {
    final state = AppState();
    await tester.pumpWidget(MaterialApp(home: CategoriesScreen(state: state)));
    expect(find.text('Gym'), findsNothing);
    state.customCategories = ['Gym'];
    state.notifyListeners();
    await tester.pump();
    // Custom section is below built-ins; scroll to it.
    await tester.scrollUntilVisible(find.text('Gym'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Gym'), findsOneWidget);
  });
}
