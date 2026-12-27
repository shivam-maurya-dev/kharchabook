import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/screens/legal_screen.dart';

void main() {
  testWidgets('checkbox disabled until scrolled to end, then Agree works',
      (tester) async {
    var agreed = 0;
    var cancelled = 0;
    await tester.pumpWidget(MaterialApp(
        home: TermsGateScreen(
            onAgree: () => agreed++, onCancel: () => cancelled++)));
    await tester.pump(const Duration(milliseconds: 600));

    final checkbox = find.byType(Checkbox);
    expect(checkbox, findsOneWidget);
    expect(tester.widget<Checkbox>(checkbox).onChanged, isNull,
        reason: 'disabled before scrolling to the end');
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'Agree'))
            .onPressed,
        isNull);
    expect(find.text('Please scroll to the end to continue'),
        findsOneWidget);
    // Privacy Policy is not part of the gate.
    expect(find.text('Privacy Policy'), findsNothing);

    // Scroll the terms list to the very end.
    final scrollable = find
        .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
        .first;
    await tester.scrollUntilVisible(
        find.text('12. Governing law'), 400,
        scrollable: scrollable);
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.widget<Checkbox>(checkbox).onChanged, isNotNull,
        reason: 'enabled after reaching the end');
    await tester.tap(checkbox);
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Agree'));
    await tester.pump();
    expect(agreed, 1);
    expect(cancelled, 0);
  });

  testWidgets('Cancel exits via callback', (tester) async {
    var cancelled = 0;
    await tester.pumpWidget(MaterialApp(
        home: TermsGateScreen(onAgree: () {}, onCancel: () => cancelled++)));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Cancel'));
    await tester.pump();
    expect(cancelled, 1);
  });
}
