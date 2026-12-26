import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/screens/settings_screen.dart';
import 'package:kharchabook/presentation/state/app_state.dart';
import 'package:kharchabook/presentation/widgets/app_drawer.dart';

void main() {
  testWidgets('drawer lists tabs and every feature, header shows balance',
      (tester) async {
    final state = AppState();
    var tab = -1;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        drawer: AppDrawer(
            state: state, selectedTab: 0, onSelectTab: (i) => tab = i),
        body: Builder(
          builder: (c) => IconButton(
            icon: const Icon(Icons.menu),
            onPressed: () => Scaffold.of(c).openDrawer(),
          ),
        ),
      ),
    ));
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();

    expect(find.text('KharchaBook'), findsOneWidget);
    expect(find.text(state.t('totalBalance')), findsOneWidget);
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpAndSettle();
    for (final label in [
      state.t('home'),
      state.t('history'),
      state.t('reports'),
      state.t('udhaar'),
      state.t('split'),
      state.t('cardsEmi'),
      state.t('calendar'),
      state.t('templates'),
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    await tester.tap(find.text(state.t('reports')));
    await tester.pumpAndSettle();
    expect(tab, 2);
    await tester.tap(find.byIcon(Icons.menu));
    await tester.pumpAndSettle();
    // Settings is pinned in the drawer footer; scroll for money section.
    expect(find.text(state.t('settings')), findsOneWidget);
    expect(find.text('KharchaBook v2.10.0'), findsOneWidget);
    await tester.scrollUntilVisible(find.text(state.t('categories')), 120,
        scrollable: find.byType(Scrollable).first);
    for (final label in [
      state.t('wallets'),
      state.t('budgets'),
      state.t('goals'),
      state.t('reminders'),
      state.t('categories'),
      state.t('settings'),
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }

  });

  testWidgets('settings holds only settings, no feature entries',
      (tester) async {
    final state = AppState();
    await tester.pumpWidget(
        MaterialApp(home: SettingsScreen(state: state)));
    await tester.pumpAndSettle();
    expect(find.text('App theme'), findsOneWidget);
    expect(find.text('Text design (font)'), findsOneWidget);
    expect(find.text(state.t('moreFeatures')), findsNothing);
    expect(find.text(state.t('wallets')), findsNothing);
    expect(find.text(state.t('budgets')), findsNothing);
    expect(find.text(state.t('goals')), findsNothing);
    expect(find.text(state.t('reminders')), findsNothing);
    expect(find.text(state.t('categories')), findsNothing);
  });
}
