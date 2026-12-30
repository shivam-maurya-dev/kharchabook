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
  test('16 options: Default first + 15 styles, unique ids', () {
    expect(UiStyles.all.length, 16);
    expect(UiStyles.all.first.id, 'default');
    expect(UiStyles.all.first.name, 'Default');
    expect(UiStyles.all.map((s) => s.id).toSet().length, 16);
    expect(UiStyles.byId(null).id, 'default');
    expect(UiStyles.byId('bogus').id, 'default');
    expect(
        UiStyles.all.map((s) => s.name),
        containsAll([
          'Default', 'Flat', 'Material', 'Neumorphism', 'Glass morphism',
          'Clay morphism', 'Skeuomorphism', 'Brutalist UI', 'Bento grid',
          'Dark mode', 'Minimal mono', 'Retro OS', 'Neubrutalism',
          'Aurora gradient UI', 'Spatial UI', 'Soft UI',
        ]));
    expect(UiStyles.all.last.id, 'soft_ui');
  });

  test('every style combines with every theme family and font', () {
    for (final style in UiStyles.all) {
      for (final preset in AppTheme.presets) {
        final light =
            AppTheme.light(preset, AppFonts.choices.first, style);
        final dark = AppTheme.dark(preset, AppFonts.defaultChoice, style);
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
        ((AppTheme.light(preset, null, UiStyles.byId(id)).cardTheme.shape
                as RoundedRectangleBorder)
            .borderRadius as BorderRadius)
            .topLeft
            .x;
    expect(radiusOf('brutalist'), 0);
    expect(radiusOf('clay'), 32);
    expect(radiusOf('material'), 16);
    expect(radiusOf('default'), preset.cardRadius);
    final brutal = AppTheme.light(preset, null, UiStyles.byId('brutalist'));
    final shape = brutal.cardTheme.shape as RoundedRectangleBorder;
    expect(shape.side.width, 2);
    expect(shape.side.color, Colors.black);
    final mono = AppTheme.light(preset, null, UiStyles.byId('minimal_mono'));
    final p = mono.colorScheme.primary;
    expect((p.r - p.g).abs() < 0.05 && (p.g - p.b).abs() < 0.05, isTrue);
    expect(AppTheme.light(preset, null, UiStyles.byId('dark_mode')).brightness,
        Brightness.dark);
  });

  testWidgets('picker: tap style -> restart popup, only Restart, restarts',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    var restarted = false;
    await tester.pumpWidget(AppRestart(
      restart: () async => restarted = true,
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

  testWidgets('picker shows Soft UI as 15th style', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final state = AppState();
    await tester.pumpWidget(MaterialApp(
        home: UiStylePickerScreen(state: state)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Default + 15 UI styles'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Soft UI'), 300);
    await tester.pumpAndSettle();
    expect(find.text('Soft UI'), findsOneWidget);
  });

  test('every component transforms per style, not just colour', () {
    final preset = AppTheme.presets.first;
    ThemeData t(String id) =>
        AppTheme.light(preset, null, UiStyles.byId(id));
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
    expect(t('glass').bottomSheetTheme.backgroundColor!.a, 1);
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
    // All 15 styles give a distinct component signature.
    final sigs = UiStyles.all.where((s) => s.id != 'default').map((s) {
      final th = t(s.id);
      return '${btnRadius(th)}|${btnBorder(th)}|${btnElev(th)}|'
          '${th.cardTheme.elevation}|${ext(s.id).shadowKind}|'
          '${th.switchTheme.trackOutlineWidth!.resolve({})}|'
          '${th.sliderTheme.trackHeight}';
    }).toSet();
    expect(sigs.length, greaterThanOrEqualTo(12),
        reason: 'styles must not collapse to colour-only variants');
  });

  test('v2.18 contrast: every style x theme x brightness readable', () {
    double ratio(Color a, Color b) => AppTheme.contrastRatio(a, b);
    Color over(Color fg, Color bg) => Color.alphaBlend(fg, bg);
    var checked = 0;
    for (final style in UiStyles.all.where((s) => s.id != 'default')) {
      for (final preset in AppTheme.presets) {
        for (final dark in [false, true]) {
          final th = dark
              ? AppTheme.dark(preset, null, style)
              : AppTheme.light(preset, null, style);
          final sc = th.colorScheme;
          final bg = th.colorScheme.surface;
          final card = over(th.cardTheme.color ?? sc.surface, bg);
          final surfaces = [bg, card, sc.surfaceContainerLow,
            sc.surfaceContainerHighest, th.dialogTheme.backgroundColor!,
            th.bottomSheetTheme.backgroundColor!, th.drawerTheme.backgroundColor!];
          void check(Color fg, Color on, String what, [double min = 4.5]) {
            checked++;
            expect(ratio(over(fg, on), on), greaterThanOrEqualTo(min),
                reason: '${style.id}/${preset.id}/dark=$dark $what '
                    'fg=$fg on=$on ratio=${ratio(over(fg, on), on)}');
          }
          for (final on in surfaces) {
            check(sc.onSurface, on, 'onSurface');
            check(sc.onSurfaceVariant, on, 'onSurfaceVariant');
            check(sc.primary, on, 'primary-as-text');
            check(sc.error, on, 'error-as-text');
            check(th.textTheme.bodyMedium!.color!, on, 'bodyText');
            check(th.textTheme.titleMedium!.color!, on, 'titleText');
          }
          // Buttons / FAB / badge.
          final btnBg = th.filledButtonTheme.style!.backgroundColor!.resolve({})!;
          final btnFg = th.filledButtonTheme.style!.foregroundColor!.resolve({})!;
          check(btnFg, over(btnBg, bg), 'filledButton');
          check(th.floatingActionButtonTheme.foregroundColor!,
              th.floatingActionButtonTheme.backgroundColor!, 'fab');
          check(th.badgeTheme.textColor!, th.badgeTheme.backgroundColor!, 'badge');
          // Filter chips: unselected + selected label (v2.17 bug).
          check(th.chipTheme.labelStyle!.color!,
              over(th.chipTheme.backgroundColor!, bg), 'chipLabel');
          check(th.chipTheme.secondaryLabelStyle!.color!,
              th.chipTheme.selectedColor!, 'chipSelectedLabel');
          check(th.chipTheme.checkmarkColor!, th.chipTheme.selectedColor!,
              'chipCheckmark');
          // Inputs: text, hint, label on fill.
          final fill = th.inputDecorationTheme.fillColor!;
          check(sc.onSurface, fill, 'inputText');
          check(th.inputDecorationTheme.hintStyle!.color!, fill, 'inputHint');
          check(th.inputDecorationTheme.labelStyle!.color!, fill, 'inputLabel');
          // App bar, tabs, nav, list tile, dialog text.
          check(th.appBarTheme.foregroundColor!,
              th.appBarTheme.backgroundColor!.a == 0
                  ? bg : th.appBarTheme.backgroundColor!, 'appBar');
          check(th.tabBarTheme.labelColor!, sc.primaryContainer, 'tabLabel');
          check(th.tabBarTheme.unselectedLabelColor!, bg, 'tabUnselected');
          check(th.listTileTheme.textColor!, card, 'listTile');
          check(th.listTileTheme.subtitleTextStyle!.color!, card, 'listSubtitle');
          check(th.dialogTheme.titleTextStyle!.color!,
              th.dialogTheme.backgroundColor!, 'dialogTitle');
          check(th.dialogTheme.contentTextStyle!.color!,
              th.dialogTheme.backgroundColor!, 'dialogContent');
          check(sc.onPrimary, sc.primary, 'onPrimary');
          check(sc.onPrimaryContainer, sc.primaryContainer, 'onPrimaryContainer');
          check(sc.onSecondaryContainer, sc.secondaryContainer, 'onSecondaryContainer');
          check(sc.onTertiaryContainer, sc.tertiaryContainer, 'onTertiaryContainer');
          // Gradient stops: body text over every stop + card over stop.
          final deco = AppTheme.backgroundDecoration(
              preset, dark ? Brightness.dark : Brightness.light, style);
          if (deco?.gradient is LinearGradient) {
            for (final stop in (deco!.gradient as LinearGradient).colors) {
              check(sc.onSurface, stop, 'textOverGradient');
              check(sc.onSurface, over(th.cardTheme.color ?? sc.surface, stop),
                  'textOnCardOverGradient');
            }
          }
        }
      }
    }
    expect(checked, greaterThan(18000));
  });

  testWidgets('v2.18 every style renders visible text incl filter chips',
      (tester) async {
    for (final style in UiStyles.all) {
      for (final dark in [false, true]) {
        final th = dark
            ? AppTheme.dark(null, null, style)
            : AppTheme.light(null, null, style);
        await tester.pumpWidget(MaterialApp(
          theme: th,
          home: Scaffold(
            appBar: AppBar(title: const Text('KharchaBook')),
            body: ListView(children: [
              const Card(child: ListTile(
                  title: Text('Total balance'),
                  subtitle: Text('Cash wallet'),
                  trailing: Text('₹12,500'))),
              Wrap(spacing: 8, children: [
                ChoiceChip(label: const Text('All'), selected: true,
                    onSelected: (_) {}),
                ChoiceChip(label: const Text('Today'), selected: false,
                    onSelected: (_) {}),
                const Chip(label: Text('Food')),
              ]),
              FilledButton(onPressed: () {}, child: const Text('Save entry')),
              OutlinedButton(onPressed: () {}, child: const Text('Cancel')),
              const TextField(decoration: InputDecoration(
                  labelText: 'Amount', hintText: 'Enter amount')),
              SwitchListTile(title: const Text('Dark mode'), value: true,
                  onChanged: (_) {}),
              CheckboxListTile(title: const Text('Agree'), value: true,
                  onChanged: (_) {}),
            ]),
            bottomNavigationBar: NavigationBar(destinations: const [
              NavigationDestination(icon: Icon(Icons.home), label: 'Home'),
              NavigationDestination(icon: Icon(Icons.settings), label: 'Settings'),
            ]),
          ),
        ));
        await tester.pump();
        expect(tester.takeException(), isNull,
            reason: '${style.id} dark=$dark render');
        for (final label in ['KharchaBook', 'Total balance', 'All', 'Today',
            'Food', 'Save entry', 'Cancel', 'Amount', 'Dark mode', 'Agree',
            'Home', 'Settings']) {
          expect(find.text(label), findsWidgets,
              reason: '${style.id} dark=$dark missing $label');
        }
        // Effective chip label colours must be readable (not transparent
        // or same-as-background).
        final chip = th.chipTheme;
        expect(chip.labelStyle!.color!.a, 1);
        expect(chip.secondaryLabelStyle!.color!.a, 1);
        expect(
            AppTheme.contrastRatio(chip.secondaryLabelStyle!.color!,
                chip.selectedColor!),
            greaterThanOrEqualTo(4.5),
            reason: '${style.id} dark=$dark selected filter chip');
      }
    }
  });


  test('v2.20 Soft UI: white reel look, orange small accent only', () {
    const orange = Color(0xFFF97316);
    bool isWhiteish(Color c) {
      final channels = [c.r, c.g, c.b];
      final spread = channels.reduce((a, b) => a > b ? a : b) -
          channels.reduce((a, b) => a < b ? a : b);
      return c.computeLuminance() > 0.80 && spread < 0.08;
    }
    bool isBrownish(Color c) {
      final hsl = HSLColor.fromColor(c);
      return hsl.hue >= 10 && hsl.hue <= 45 && hsl.saturation > 0.25 &&
          hsl.lightness < 0.45;
    }
    // Every colour theme: Soft UI surfaces stay white/off-white,
    // primary stays neutral, orange is exact and accent-only.
    for (final p in AppTheme.presets) {
      final th = AppTheme.light(p, null, UiStyles.byId('soft_ui'));
      final sc = th.colorScheme;
      expect(th.scaffoldBackgroundColor, const Color(0xFFF4F6F9),
          reason: p.id);
      expect(th.cardTheme.color, Colors.white, reason: p.id);
      expect(isWhiteish(sc.surface), isTrue, reason: '${p.id} surface');
      expect(isWhiteish(sc.primaryContainer), isTrue,
          reason: '${p.id} primaryContainer ${sc.primaryContainer}');
      expect(isWhiteish(sc.secondaryContainer), isTrue,
          reason: '${p.id} secondaryContainer');
      expect(isWhiteish(sc.surfaceContainerHighest), isTrue,
          reason: '${p.id} surfaceContainerHighest');
      for (final c in [sc.primary, sc.secondary, sc.tertiary,
          sc.primaryContainer, sc.secondaryContainer, sc.surface,
          th.cardTheme.color!, th.scaffoldBackgroundColor,
          th.appBarTheme.backgroundColor!, th.dialogTheme.backgroundColor!]) {
        expect(isBrownish(c), isFalse, reason: '${p.id} chocolate leak $c');
      }
      // Primary is neutral grey (readable text), not orange/brown.
      expect(HSLColor.fromColor(sc.primary).saturation, lessThan(0.25),
          reason: '${p.id} primary neutral');
      // Accent states are the exact reel orange.
      expect(th.filledButtonTheme.style!.backgroundColor!.resolve({}),
          orange, reason: p.id);
      expect(th.floatingActionButtonTheme.backgroundColor, orange,
          reason: p.id);
      expect(th.switchTheme.trackColor!.resolve({WidgetState.selected}),
          orange, reason: p.id);
      expect(th.sliderTheme.activeTrackColor, orange, reason: p.id);
      expect(th.progressIndicatorTheme.color, orange, reason: p.id);
      expect(th.chipTheme.selectedColor, orange, reason: p.id);
      expect(th.chipTheme.backgroundColor, Colors.white, reason: p.id);
      // Inset inputs: fill clearly darker than the white card.
      final fill = th.inputDecorationTheme.fillColor!;
      expect(fill.computeLuminance(),
          lessThan(Colors.white.computeLuminance() - 0.08),
          reason: '${p.id} inset fill');
      expect(isBrownish(fill), isFalse, reason: '${p.id} input fill');
    }
    final th = AppTheme.light(
        AppTheme.presets.first, null, UiStyles.byId('soft_ui'));
    final ext = th.extension<UiStyleTheme>()!;
    expect(ext.shadowKind, UiShadowKind.softUi);
    expect(ext.surfaceColor, Colors.white);
    final shadows = ext.shadows(th.colorScheme);
    expect(shadows.length, 2);
    expect(shadows[0].offset.dx, lessThan(0)); // highlight top-left
    expect(shadows[0].offset.dy, lessThan(0));
    expect(shadows[1].offset.dx, greaterThan(0)); // shadow bottom-right
    expect(shadows[1].offset.dy, greaterThan(0));
    // Selected chip label readable on exact orange.
    expect(
        AppTheme.contrastRatio(th.chipTheme.secondaryLabelStyle!.color!,
            th.chipTheme.selectedColor!),
        greaterThanOrEqualTo(4.5));
    // Inset edge lighter than fill; pressed button presses in.
    final border =
        th.inputDecorationTheme.enabledBorder as OutlineInputBorder;
    expect(border.borderSide.width, 1.5);
    expect(border.borderSide.color.computeLuminance(),
        greaterThan(th.inputDecorationTheme.fillColor!.computeLuminance()));
    expect(
        th.filledButtonTheme.style!.elevation!
            .resolve({WidgetState.pressed}),
        0);
    expect(th.filledButtonTheme.style!.elevation!.resolve({}),
        greaterThan(0));
    // Dark mode: soft dark grey, white text, no chocolate.
    for (final p in AppTheme.presets) {
      final dark = AppTheme.dark(p, null, UiStyles.byId('soft_ui'));
      expect(dark.scaffoldBackgroundColor, const Color(0xFF22262D),
          reason: p.id);
      expect(dark.cardTheme.color, const Color(0xFF2B3038), reason: p.id);
      expect(
          AppTheme.contrastRatio(dark.colorScheme.onSurface,
              dark.scaffoldBackgroundColor),
          greaterThanOrEqualTo(4.5),
          reason: p.id);
      for (final c in [dark.colorScheme.primary,
          dark.colorScheme.primaryContainer, dark.cardTheme.color!]) {
        expect(isBrownish(c), isFalse, reason: '${p.id} dark chocolate $c');
      }
      expect(dark.sliderTheme.activeTrackColor, orange, reason: p.id);
    }
    // Other styles keep their theme seed (no Soft UI leak).
    final neu = AppTheme.light(
        AppTheme.presets.first, null, UiStyles.byId('neumorphism'));
    expect(neu.scaffoldBackgroundColor, isNot(const Color(0xFFF4F6F9)));
  });

  test('v2.18.1 Default = exact original pre-styles look', () {
    final preset = AppTheme.presets.first; // Kharcha Teal
    final th = AppTheme.light(preset, null, UiStyles.byId('default'));
    final scheme =
        ColorScheme.fromSeed(seedColor: preset.seed, brightness: Brightness.light);
    // Plain seed scheme: no contrast shifting, no tinted containers.
    expect(th.colorScheme.primary, scheme.primary);
    expect(th.colorScheme.onSurface, scheme.onSurface);
    expect(th.colorScheme.surfaceContainer, scheme.surfaceContainer);
    expect(th.colorScheme.primaryContainer, scheme.primaryContainer);
    // Preset background/card/shape only.
    expect(th.scaffoldBackgroundColor, preset.lightBackground);
    expect(th.cardTheme.color, preset.lightCard);
    expect(th.cardTheme.elevation, preset.cardElevation);
    expect(
        ((th.cardTheme.shape as RoundedRectangleBorder).borderRadius
                as BorderRadius)
            .topLeft
            .x,
        preset.cardRadius);
    expect(th.visualDensity, preset.density);
    // Inputs outline-only for this preset (not filled tint).
    expect(th.inputDecorationTheme.filled, preset.filledInputs);
    // Material 3 defaults restored for other components.
    expect(th.switchTheme.trackOutlineWidth, isNull);
    expect(th.sliderTheme.trackHeight, isNull);
    expect(th.dialogTheme.backgroundColor, isNull);
    expect(th.bottomSheetTheme.backgroundColor, isNull);
    expect(th.drawerTheme.backgroundColor, isNull);
    expect(th.listTileTheme.textColor, isNull);
    expect(th.appBarTheme.titleTextStyle, isNull);
    // Extension marks original so tab bar/toast/drawer/mic use
    // their original hardcoded decorations.
    final ext = th.extension<UiStyleTheme>()!;
    expect(ext.isOriginal, isTrue);
    expect(ext.cardRadius, preset.cardRadius);
    expect(ext.buttonRadius, preset.buttonRadius);
    expect(ext.blurSigma, 0);
    expect(ext.surfaceGradient, isNull);
    // Dark original too.
    final darkTh = AppTheme.dark(preset, null, UiStyles.byId('default'));
    final darkScheme =
        ColorScheme.fromSeed(seedColor: preset.seed, brightness: Brightness.dark);
    expect(darkTh.colorScheme.primary, darkScheme.primary);
    expect(darkTh.scaffoldBackgroundColor, darkScheme.surface);
    // Theme Default + Font Default are the originals.
    expect(AppTheme.presetById('default').seed, AppTheme.seed);
    expect(AppFonts.defaultChoice.family, 'Poppins');
    expect(AppFonts.byId('default').family, 'Poppins');
  });

  test('Default first in theme and font pickers data', () {
    expect(AppTheme.presetById('default').id, AppTheme.presets.first.id);
    expect(AppFonts.choices.first.id, 'default');
    expect(AppFonts.byId(null).id, 'default');
    expect(AppFonts.byId('bogus').id, 'default');
    expect(AppFonts.choices.length, 21); // Default + 20
    expect(AppFonts.defaultChoice.family, 'Poppins'); // original font
  });
}
