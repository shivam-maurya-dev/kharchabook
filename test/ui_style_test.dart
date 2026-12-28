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

  test('v2.17 every component transforms per style, not just colour', () {
    final preset = AppTheme.presets.first;
    ThemeData t(String id) =>
        AppTheme.light(preset, null, UiStyle.byId(id));
    double btnRadius(ThemeData th) =>
        ((th.filledButtonTheme.style!.shape!.resolve({})!
                as RoundedRectangleBorder)
            .borderRadius as BorderRadius)
            .topLeft
            .x;
    double btnBorder(ThemeData th) =>
        (th.filledButtonTheme.style!.side!.resolve({})!).width;
    double btnElev(ThemeData th) =>
        th.filledButtonTheme.style!.elevation!.resolve({})!;
    // Buttons: square+thick+flat brutalist vs puffy elevated clay vs pill glass.
    expect(btnRadius(t('brutalist')), 0);
    expect(btnBorder(t('brutalist')), 2);
    expect(btnElev(t('brutalist')), 0);
    expect(btnRadius(t('clay')), 999);
    expect(btnElev(t('clay')), greaterThan(btnElev(t('flat'))));
    expect(btnBorder(t('neubrutalism')), 2.5);
    expect(btnRadius(t('retro_os')), 2);
    // Switch / checkbox / slider / progress differ.
    expect(t('neubrutalism').switchTheme.trackOutlineWidth!.resolve({}), 2.5);
    expect(t('brutalist').checkboxTheme.side!.width, 2);
    expect(t('clay').sliderTheme.trackHeight,
        greaterThan(t('minimal_mono').sliderTheme.trackHeight!));
    expect(t('clay').progressIndicatorTheme.linearMinHeight,
        greaterThan(t('brutalist').progressIndicatorTheme.linearMinHeight!));
    // Inputs / chips / FAB / dialog / sheet / drawer differ.
    final neuInput = t('neubrutalism').inputDecorationTheme.enabledBorder
        as OutlineInputBorder;
    expect(neuInput.borderSide.width, 2.5);
    expect(neuInput.borderSide.color, Colors.black);
    expect((t('brutalist').chipTheme.shape as RoundedRectangleBorder)
        .borderRadius, BorderRadius.zero);
    expect(t('flat').floatingActionButtonTheme.elevation, 2);
    expect(t('clay').floatingActionButtonTheme.elevation,
        greaterThan(t('flat').floatingActionButtonTheme.elevation!));
    expect(
        ((t('brutalist').dialogTheme.shape as RoundedRectangleBorder)
                .borderRadius as BorderRadius)
            .topLeft
            .x,
        4);
    expect(t('glass').bottomSheetTheme.backgroundColor!.a, lessThan(1));
    expect(t('retro_os').drawerTheme.backgroundColor,
        const Color(0xFFD4D0C8));
    // Extension: shadow character per style for custom surfaces.
    UiStyleTheme ext(String id) => t(id).extension<UiStyleTheme>()!;
    expect(ext('flat').shadowKind, UiShadowKind.none);
    expect(ext('neumorphism').shadowKind, UiShadowKind.dualSoft);
    expect(ext('neumorphism').shadows(t('neumorphism').colorScheme).length, 2);
    expect(ext('neubrutalism').shadowKind, UiShadowKind.hardOffset);
    expect(
        ext('neubrutalism')
            .shadows(t('neubrutalism').colorScheme)
            .single
            .blurRadius,
        0);
    expect(ext('glass').blurSigma, greaterThan(0));
    expect(ext('clay').surfaceGradient, isNotNull);
    expect(ext('spatial').shadowKind, UiShadowKind.floating);
    // All 14 styles give a distinct component signature.
    final sigs = UiStyle.styles.map((s) {
      final th = t(s.id);
      return '${btnRadius(th)}|${btnBorder(th)}|${btnElev(th)}|'
          '${th.cardTheme.elevation}|${ext(s.id).shadowKind}|'
          '${th.switchTheme.trackOutlineWidth!.resolve({})}|'
          '${th.sliderTheme.trackHeight}';
    }).toSet();
    expect(sigs.length, greaterThanOrEqualTo(12),
        reason: 'styles must not collapse to colour-only variants');
  });
}
