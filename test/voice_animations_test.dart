import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/presentation/widgets/draggable_mic_button.dart';
import 'package:kharchabook/presentation/widgets/voice_entry_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget host(Widget child, {bool disableAnimations = false}) => MaterialApp(
      builder: (context, inner) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(disableAnimations: disableAnimations),
        child: inner!,
      ),
      home: Scaffold(body: Center(child: child)),
    );

List<T> paintersOf<T extends CustomPainter>(WidgetTester tester) => [
      for (final paint in tester.widgetList<CustomPaint>(
          find.byType(CustomPaint)))
        if (paint.painter is T) paint.painter! as T,
    ];

void main() {
  group('wave / blob / rings', () {
    testWidgets('painters present while listening, wave follows level',
        (tester) async {
      await tester.pumpWidget(host(const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          VoiceListeningOrb(listening: true, level: 8),
          VoiceWaveBars(listening: true, level: 8),
        ],
      )));
      await tester.pump(const Duration(milliseconds: 300));

      expect(paintersOf<LiquidBlobPainter>(tester), hasLength(1));
      expect(paintersOf<PulseRingPainter>(tester), hasLength(1));
      final wave = paintersOf<VoiceWavePainter>(tester).single;
      expect(wave.active, isTrue);
      expect(wave.level, normalizeVoiceLevel(8));
      expect(wave.level, greaterThan(0.5));
      expect(wave.progress, greaterThan(0),
          reason: 'wave phase should be animating');

      // Quiet level -> low bars.
      await tester.pumpWidget(host(
          const VoiceWaveBars(listening: true, level: -2)));
      await tester.pump(const Duration(milliseconds: 50));
      expect(paintersOf<VoiceWavePainter>(tester).single.level, 0);
    });

    testWidgets('no rings when not listening', (tester) async {
      await tester.pumpWidget(
          host(const VoiceListeningOrb(listening: false, level: 0)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(paintersOf<LiquidBlobPainter>(tester), hasLength(1));
      expect(paintersOf<PulseRingPainter>(tester), isEmpty);
    });

    testWidgets('disableAnimations: static wave/blob frame',
        (tester) async {
      await tester.pumpWidget(host(
        const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            VoiceListeningOrb(listening: true, level: 8),
            VoiceWaveBars(listening: true, level: 8),
          ],
        ),
        disableAnimations: true,
      ));
      await tester.pump(const Duration(seconds: 1));
      expect(paintersOf<VoiceWavePainter>(tester).single.progress, 0);
      expect(paintersOf<LiquidBlobPainter>(tester).single.progress, 0);
      expect(paintersOf<PulseRingPainter>(tester).single.progress, 0);
    });
  });

  group('live words pop', () {
    testWidgets('new words pop in and all words show', (tester) async {
      await tester.pumpWidget(host(const LiveWordsPop(text: 'chai 40')));
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('chai'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);

      await tester
          .pumpWidget(host(const LiveWordsPop(text: 'chai 40 auto 120')));
      await tester.pump(const Duration(milliseconds: 60));
      // The new words are mid-pop (scaled/translated).
      expect(
        find.descendant(
            of: find.byType(LiveWordsPop), matching: find.byType(Transform)),
        findsWidgets,
      );
      await tester.pumpAndSettle();
      for (final word in ['chai', '40', 'auto', '120']) {
        expect(find.text(word), findsOneWidget);
      }
    });

    testWidgets('disableAnimations: plain words, no transforms',
        (tester) async {
      await tester.pumpWidget(host(const LiveWordsPop(text: 'chai 40 auto'),
          disableAnimations: true));
      await tester.pump();
      expect(find.text('auto'), findsOneWidget);
      expect(
        find.descendant(
            of: find.byType(LiveWordsPop), matching: find.byType(Transform)),
        findsNothing,
      );
    });
  });

  group('preview fly-in + amount count-up', () {
    testWidgets('card flies in, amount counts up to final value',
        (tester) async {
      await tester.pumpWidget(host(const VoicePreviewFlyIn(
        index: 1,
        child: Card(child: VoiceAmountCountUp(amount: 1250)),
      )));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('₹1,250'), findsNothing,
          reason: 'still counting up');
      await tester.pumpAndSettle();
      expect(find.text('₹1,250'), findsOneWidget);
    });

    testWidgets('disableAnimations: final amount immediately, no fly-in',
        (tester) async {
      await tester.pumpWidget(host(
        const VoicePreviewFlyIn(
          index: 2,
          child: VoiceAmountCountUp(amount: 500),
        ),
        disableAnimations: true,
      ));
      await tester.pump();
      expect(find.text('₹500'), findsOneWidget);
      expect(
        find.descendant(
            of: find.byType(VoicePreviewFlyIn),
            matching: find.byType(Transform)),
        findsNothing,
      );
    });
  });

  group('success tick + confetti', () {
    testWidgets('tick draws and confetti bursts', (tester) async {
      await tester.pumpWidget(host(const VoiceSuccessView(count: 2)));
      await tester.pump(const Duration(milliseconds: 100));
      expect(paintersOf<ConfettiPainter>(tester), hasLength(1));
      final early = paintersOf<SuccessTickPainter>(tester).single.progress;
      expect(early, inInclusiveRange(0, 1));

      await tester.pump(const Duration(milliseconds: 900));
      expect(paintersOf<SuccessTickPainter>(tester).single.progress, 1);
      expect(find.text('2 entries added'), findsOneWidget);
    });

    testWidgets('disableAnimations: static tick, no confetti',
        (tester) async {
      await tester.pumpWidget(
          host(const VoiceSuccessView(count: 1), disableAnimations: true));
      await tester.pump();
      expect(paintersOf<ConfettiPainter>(tester), isEmpty);
      expect(paintersOf<SuccessTickPainter>(tester).single.progress, 1);
      expect(find.text('1 entry added'), findsOneWidget);
    });
  });

  group('drag trail sparkles', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Widget micHost({bool disableAnimations = false}) => MaterialApp(
          builder: (context, inner) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(disableAnimations: disableAnimations),
            child: inner!,
          ),
          home: Scaffold(
            body: DraggableMicButton(onTap: () {}, bottomReserve: 100),
          ),
        );

    void phoneSize(WidgetTester tester) {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    testWidgets('sparkles trail while dragging, then fade out',
        (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(micHost());
      await tester.pump();

      final gesture =
          await tester.startGesture(tester.getCenter(find.byIcon(Icons.mic)));
      await gesture.moveBy(const Offset(-50, -40));
      await tester.pump();
      await gesture.moveBy(const Offset(-50, -40));
      await tester.pump();
      await gesture.moveBy(const Offset(-50, -40));
      await tester.pump();

      final trail = paintersOf<MicSparkleTrailPainter>(tester);
      expect(trail, hasLength(1));
      expect(trail.single.particles, isNotEmpty);
      expect(trail.single.particles.length, lessThanOrEqualTo(24),
          reason: 'particle count is capped');

      await gesture.up();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(paintersOf<MicSparkleTrailPainter>(tester), isEmpty,
          reason: 'trail fades out after the drag');
    });

    testWidgets('disableAnimations: no sparkle trail', (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(micHost(disableAnimations: true));
      await tester.pump();
      await tester.drag(find.byIcon(Icons.mic), const Offset(-150, -150));
      await tester.pumpAndSettle();
      expect(paintersOf<MicSparkleTrailPainter>(tester), isEmpty);
    });
  });
}
