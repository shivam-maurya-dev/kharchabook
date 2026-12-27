import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/screens/mega_screens.dart';
import 'package:kharchabook/presentation/state/app_state.dart';

void main() {
  testWidgets('Mega hub lists all 15 modules with English labels',
      (tester) async {
    tester.view.physicalSize = const Size(900, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final state = AppState();
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: true),
          child: child!,
        ),
        home: MegaHubScreen(state: state),
      ),
    );
    await tester.pump();

    expect(find.text('Mega Hub'), findsOneWidget);
    expect(find.text('KharchaBook Mega'), findsOneWidget);

    const modules = [
      'Encrypted Backup',
      'Statement Import',
      'Forecast',
      'Recurring Inbox',
      'Widget & Shortcuts',
      'Merchant Memory',
      'Search & Views',
      'Envelopes',
      'Reconciliation',
      'Lent, Borrowed & Split Pro',
      'Books & GST',
      'Debt Planner',
      'Insights',
      'Travel',
      'Household & Accessibility',
    ];
    for (final label in modules) {
      await tester.scrollUntilVisible(
        find.text(label),
        240,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });
}
