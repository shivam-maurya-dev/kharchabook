import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/widgets/domino_pin.dart';

double _angleOf(WidgetTester tester, int index) {
  final transform = tester.widget<Transform>(
      find.byKey(ValueKey('domino-box-$index')));
  final storage = transform.transform.storage;
  return math.atan2(storage[1], storage[0]);
}

Widget _host(DominoPinState state,
    {int filled = 4, VoidCallback? onComplete}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: DominoPinBoxes(
          filledCount: filled,
          state: state,
          onAnimationComplete: onComplete,
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('success: dominoes topple one by one, then completes',
      (tester) async {
    var completed = false;
    await tester.pumpWidget(
        _host(DominoPinState.entering, onComplete: () => completed = true));
    for (var i = 0; i < 4; i++) {
      expect(_angleOf(tester, i), closeTo(0, 0.001));
    }

    await tester.pumpWidget(
        _host(DominoPinState.success, onComplete: () => completed = true));
    // Early: first box is falling, the last has not started yet.
    await tester.pump(const Duration(milliseconds: 300));
    expect(_angleOf(tester, 0), greaterThan(0.2));
    expect(_angleOf(tester, 3), closeTo(0, 0.001));
    expect(completed, isFalse);

    // End: every box has fallen and completion fired exactly at the end.
    await tester.pump(DominoPinBoxes.successDuration);
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      expect(_angleOf(tester, i), greaterThan(1.0),
          reason: 'box $i should be fallen');
    }
    expect(completed, isTrue);
  });

  testWidgets('failure: chain stops at second box, shakes, then resets',
      (tester) async {
    var completed = false;
    await tester.pumpWidget(
        _host(DominoPinState.entering, onComplete: () => completed = true));
    await tester.pumpWidget(
        _host(DominoPinState.failure, onComplete: () => completed = true));

    // Mid-failure: first box down, second only tilted (stopped),
    // third and fourth never move.
    await tester.pump(const Duration(milliseconds: 480));
    expect(_angleOf(tester, 0), greaterThan(1.0));
    expect(_angleOf(tester, 1), greaterThan(0.05));
    expect(_angleOf(tester, 1), lessThan(0.5));
    expect(_angleOf(tester, 2), closeTo(0, 0.001));
    expect(_angleOf(tester, 3), closeTo(0, 0.001));
    expect(completed, isFalse);

    // Boxes turn the theme error colour while refusing.
    final scheme = Theme.of(tester.element(find.byType(DominoPinBoxes)))
        .colorScheme;
    final containers = tester
        .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
        .toList();
    final fills = containers
        .map((c) => (c.decoration as BoxDecoration).color)
        .toList();
    expect(fills, everyElement(isNot(scheme.primary)));

    // End: reset upright and completion fired so entry can clear.
    await tester.pump(DominoPinBoxes.failureDuration);
    await tester.pump();
    for (var i = 0; i < 4; i++) {
      expect(_angleOf(tester, i), closeTo(0, 0.001),
          reason: 'box $i should be reset upright');
    }
    expect(completed, isTrue);
  });

  testWidgets('keypad reports digits, backspace and fingerprint',
      (tester) async {
    final pressed = <String>[];
    var backspaces = 0;
    var fingerprints = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DominoPinKeypad(
          onDigit: pressed.add,
          onBackspace: () => backspaces++,
          onFingerprint: () => fingerprints++,
        ),
      ),
    ));
    await tester.tap(find.text('1'));
    await tester.tap(find.text('9'));
    await tester.tap(find.text('0'));
    await tester.tap(find.byIcon(Icons.backspace_outlined));
    await tester.tap(find.byIcon(Icons.fingerprint));
    expect(pressed, ['1', '9', '0']);
    expect(backspaces, 1);
    expect(fingerprints, 1);
  });

  testWidgets('disabled keypad ignores taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: DominoPinKeypad(
          onDigit: (_) => taps++,
          onBackspace: () => taps++,
          enabled: false,
        ),
      ),
    ));
    await tester.tap(find.text('5'));
    expect(taps, 0);
  });
}
