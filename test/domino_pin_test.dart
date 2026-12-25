import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/widgets/domino_pin.dart';

Widget _host(DominoPinState state,
    {int filled = 4, VoidCallback? onComplete}) {
  return MaterialApp(
    home: Scaffold(
      body: Center(
        child: DominoPinBoxes(
          filledCount: filled,
          digits: '1234',
          state: state,
          onAnimationComplete: onComplete,
        ),
      ),
    ),
  );
}

void main() {
  test('success fall is sequential and completes flat', () {
    // Pendulum phase: nothing fallen yet.
    expect(DominoPinBoxes.tileFall(DominoPinState.success, 0, 0.2), 0);
    // Mid: first falling, last untouched.
    expect(DominoPinBoxes.tileFall(DominoPinState.success, 0, 0.45),
        greaterThan(0.3));
    expect(DominoPinBoxes.tileFall(DominoPinState.success, 3, 0.45), 0);
    // End: all flat + fully green.
    for (var i = 0; i < 4; i++) {
      expect(DominoPinBoxes.tileFall(DominoPinState.success, i, 1), 1);
      expect(DominoPinBoxes.tileColorMix(DominoPinState.success, i, 1), 1);
    }
  });

  test('failure stops at second tile, red, then resets', () {
    expect(DominoPinBoxes.tileFall(DominoPinState.failure, 0, 0.6), 1);
    final second = DominoPinBoxes.tileFall(DominoPinState.failure, 1, 0.62);
    expect(second, greaterThan(0.1));
    expect(second, lessThan(0.5));
    expect(DominoPinBoxes.tileFall(DominoPinState.failure, 2, 0.62), 0);
    expect(DominoPinBoxes.tileFall(DominoPinState.failure, 3, 0.62), 0);
    expect(DominoPinBoxes.tileColorMix(DominoPinState.failure, 3, 0.7), 1);
    for (var i = 0; i < 4; i++) {
      expect(DominoPinBoxes.tileFall(DominoPinState.failure, i, 1), 0);
    }
  });

  testWidgets('scene paints and success completes', (tester) async {
    var completed = false;
    await tester.pumpWidget(
        _host(DominoPinState.entering, onComplete: () => completed = true));
    expect(find.byKey(const ValueKey('domino-scene')), findsOneWidget);
    await tester.pumpWidget(
        _host(DominoPinState.success, onComplete: () => completed = true));
    // First pump starts the ticker; then run past the full duration.
    await tester.pump();
    await tester
        .pump(DominoPinBoxes.successDuration + const Duration(milliseconds: 100));
    await tester.pump();
    expect(completed, isTrue);
  });

  testWidgets('failure completes after reset', (tester) async {
    var completed = false;
    await tester.pumpWidget(
        _host(DominoPinState.failure, onComplete: () => completed = true));
    // Post-frame callback starts the animation on the next frame.
    await tester.pump();
    await tester
        .pump(DominoPinBoxes.failureDuration + const Duration(milliseconds: 100));
    await tester.pump();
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
