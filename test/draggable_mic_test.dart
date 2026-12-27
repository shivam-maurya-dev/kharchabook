import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/data/settings_service.dart';
import 'package:kharchabook/presentation/widgets/draggable_mic_button.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const area = Size(400, 800);
  const reserve = 100.0;

  group('clamp / snap math', () {
    test('clamp keeps button inside and above bottom reserve', () {
      final o = DraggableMicButton.clampOffset(
          const Offset(9999, 9999), area, reserve);
      expect(o.dx, area.width - DraggableMicButton.size - 8);
      // bottom of button must stay above the reserved tab-bar zone
      expect(o.dy + DraggableMicButton.size,
          lessThanOrEqualTo(area.height - reserve));
      final o2 =
          DraggableMicButton.clampOffset(const Offset(-50, -50), area, reserve);
      expect(o2, const Offset(8, 8));
    });

    test('snap goes to nearest edge', () {
      expect(
          DraggableMicButton.snapOffset(const Offset(60, 300), area, reserve)
              .dx,
          8);
      expect(
          DraggableMicButton.snapOffset(const Offset(300, 300), area, reserve)
              .dx,
          area.width - DraggableMicButton.size - 8);
    });
  });

  group('widget', () {
    setUp(() => SharedPreferences.setMockInitialValues({}));

    Widget host(VoidCallback onTap) => MaterialApp(
          home: Scaffold(
            body: DraggableMicButton(onTap: onTap, bottomReserve: reserve),
          ),
        );

    // Phone-sized surface: the default 800px-wide test surface puts the
    // button's right-edge start so far right that a -220 drag still
    // lands in the right half and correctly snaps back right.
    void phoneSize(WidgetTester tester) {
      tester.view.physicalSize = area;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
    }

    testWidgets('tap opens voice (onTap), drag does not', (tester) async {
      phoneSize(tester);
      var taps = 0;
      await tester.pumpWidget(host(() => taps++));
      await tester.pump();
      await tester.tap(find.byIcon(Icons.mic));
      await tester.pump();
      expect(taps, 1);

      final before = tester.getTopLeft(find.byIcon(Icons.mic));
      await tester.drag(find.byIcon(Icons.mic), const Offset(-220, -200));
      await tester.pumpAndSettle();
      expect(taps, 1, reason: 'drag must not trigger tap');
      final after = tester.getTopLeft(find.byIcon(Icons.mic));
      expect(after.dx, lessThan(before.dx));
      expect(after.dy, lessThan(before.dy));
      // snapped to left edge (margin 8, icon centred in 56px button)
      expect(after.dx, lessThan(40));
    });

    testWidgets('position is saved and restored', (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(host(() {}));
      await tester.pump();
      await tester.drag(find.byIcon(Icons.mic), const Offset(-220, -300));
      await tester.pumpAndSettle();
      final saved = await SettingsService.voiceMicPosition();
      expect(saved, isNotNull);
      expect(saved!.$1, 0, reason: 'snapped to left edge = fraction 0');
      expect(saved.$2, inInclusiveRange(0, 1));

      // Rebuild fresh: button should come back at the saved spot.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(host(() {}));
      await tester.pump();
      await tester.pump();
      final pos = tester.getTopLeft(find.byIcon(Icons.mic));
      expect(pos.dx, lessThan(40));
    });

    testWidgets('vertical drag works over a scrolling list', (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Stack(children: [
            ListView.builder(
                itemCount: 50,
                itemBuilder: (_, i) => ListTile(title: Text('Row $i'))),
            Positioned.fill(
                child: DraggableMicButton(onTap: () {}, bottomReserve: reserve)),
          ]),
        ),
      ));
      await tester.pump();
      final before = tester.getTopLeft(find.byIcon(Icons.mic));
      await tester.drag(find.byIcon(Icons.mic), const Offset(0, -300));
      await tester.pumpAndSettle();
      final after = tester.getTopLeft(find.byIcon(Icons.mic));
      expect(after.dy, lessThan(before.dy - 100),
          reason: 'mic must move up even over the list');
    });

    testWidgets('cannot be dragged behind the tab bar reserve',
        (tester) async {
      phoneSize(tester);
      await tester.pumpWidget(host(() {}));
      await tester.pump();
      await tester.drag(find.byIcon(Icons.mic), const Offset(0, 900));
      await tester.pumpAndSettle();
      final bottom = tester.getBottomLeft(find.byIcon(Icons.mic)).dy;
      expect(bottom, lessThanOrEqualTo(800 - reserve + 1));
    });
  });
}
