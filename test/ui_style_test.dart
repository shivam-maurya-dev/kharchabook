import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kharchabook/core/app_fonts.dart';
import 'package:kharchabook/core/app_theme.dart';
import 'package:kharchabook/core/ui_style.dart';
import 'package:kharchabook/presentation/screens/ui_style_picker_screen.dart';
import 'package:kharchabook/presentation/state/app_state.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  test('14 styles, unique ids, material is the default', () {
    expect(UiStyle.styles.length, 14);
    expect(UiStyle.styles.map((s) => s.id).toSet().length, 14);
    expect(UiStyle.byId(null).id, 'material');
    expect(UiStyle.byId('bogus').id, 'material');
    expect(
        UiStyle.styles.map((s) => s.name),
        containsAll([
          'Flat', 'Material', 'Neumorphism', 'Glass morphism',
          'Clay morphism', 'Skeuomorphism', 'Brutalist UI', 'Bento grid',
          'Dark mode', 'Minimal mono', 'Retro OS', 'Neubrutalism',
          'Aurora gradient UI', 'Spatial UI',
        ]));
  });

  test('every style combines with every theme family and font', () {
    for (final style in UiStyle.styles) {
      for (final preset in AppTheme.presets) {
        final light =
            AppTheme.light(preset, AppFonts.choices.first, style);
        final dark = AppTheme.dark(preset, AppFonts.choices.last, style);
        expect(light.colorScheme, isNotNull);
        expect(dark.colorScheme, isNotNull);
        if (style.forceDark) {
          expect(light.brightness, Brightness.dark, reason: style.id);
        }
        if (style.gradientBackground) {
          expect(light.scaffoldBackgroundColor, Colors.transparent,
              reason: style.id);
          expect(
              AppTheme.backgroundDecoration(
                  preset, Brightness.light, style),
              isNotNull);
        }
      }
    }
  });

  test('styles visibly differ: radius, border, mono, dark', () {
    final preset = AppTheme.presets.first;
    double radiusOf(String id) =>
        ((AppTheme.light(preset, null, UiStyle.byId(id)).cardTheme.shape
                as RoundedRectangleBorder)
            .borderRadius as BorderRadius)
            .topLeft
            .x;
    expect(radiusOf('brutalist'), 0);
    expect(radiusOf('clay'), 32);
    expect(radiusOf('material'), preset.cardRadius);
    final brutal = AppTheme.light(preset, null, UiStyle.byId('brutalist'));
    final shape = brutal.cardTheme.shape as RoundedRectangleBorder;
    expect(shape.side.width, 2);
    expect(shape.side.color, Colors.black);
    final mono = AppTheme.light(preset, null, UiStyle.byId('minimal_mono'));
    final p = mono.colorScheme.primary;
    expect((p.r - p.g).abs() < 0.05 && (p.g - p.b).abs() < 0.05, isTrue);
    expect(AppTheme.light(preset, null, UiStyle.byId('dark_mode')).brightness,
        Brightness.dark);
  });

  testWidgets('picker: tap style -> restart popup, only Restart, restarts',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    var restarted = false;
    await tester.pumpWidget(AppRestart(
      restart: () => restarted = true,
      child: MaterialApp(home: UiStylePickerScreen(state: state)),
    ));
    await tester.pumpAndSettle();
    expect(find.text('UI style'), findsOneWidget);
    expect(find.text('Flat'), findsOneWidget);
    await tester.tap(find.text('Flat'));
    await tester.pumpAndSettle();
    expect(state.uiStyleId, 'flat');
    expect(find.text('Restart to apply this UI'), findsOneWidget);
    expect(find.text('Restart'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);
    // Outside tap must not dismiss it.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text('Restart to apply this UI'), findsOneWidget);
    await tester.tap(find.text('Restart'));
    await tester.pumpAndSettle();
    expect(restarted, isTrue);
    expect(find.text('Restart to apply this UI'), findsNothing);
  });
}
