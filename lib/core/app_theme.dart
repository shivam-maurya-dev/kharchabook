import 'package:flutter/material.dart';
import 'app_fonts.dart';
import 'ui_style.dart';

/// One real theme: a design family (shape, elevation, app bar, density,
/// background character) in one of its two colour variants.
///
/// v2.2.0 replaced the 48 colour-only presets (every one looked the
/// same, only the hue changed) with 20 real themes: 10 design families
/// x 2 colour variants. Families differ in card radius/elevation/border,
/// button shape, app-bar style, density and background, so switching
/// theme visibly changes the whole app, not just its colour.
class ThemePreset {
  final String id;
  final String family;
  final String variant;
  final Color seed;

  /// Card corner radius for this family.
  final double cardRadius;

  /// Card elevation (0 = flat).
  final double cardElevation;

  /// Card border width (0 = no border).
  final double cardBorderWidth;

  /// Button corner radius (999 = pill).
  final double buttonRadius;

  /// Input field corner radius.
  final double inputRadius;

  /// App bar painted in the primary colour (vs flat surface colour).
  final bool coloredAppBar;

  /// Input fields filled with a tint (vs outline only).
  final bool filledInputs;

  /// Layout density of the family.
  final VisualDensity density;

  /// Dark Premium / Neon are dark by design in both light and dark mode.
  final bool forceDark;

  /// Scaffold background override (light mode / dark mode). Null keeps
  /// the Material 3 surface colour from the seed.
  final Color? lightBackground;
  final Color? darkBackground;

  /// Card colour override (light / dark). Null keeps scheme default.
  final Color? lightCard;
  final Color? darkCard;

  const ThemePreset({
    required this.id,
    required this.family,
    required this.variant,
    required this.seed,
    this.cardRadius = 16,
    this.cardElevation = 0,
    this.cardBorderWidth = 0,
    this.buttonRadius = 12,
    this.inputRadius = 12,
    this.coloredAppBar = false,
    this.filledInputs = false,
    this.density = VisualDensity.standard,
    this.forceDark = false,
    this.lightBackground,
    this.darkBackground,
    this.lightCard,
    this.darkCard,
  });

  String get name => '$family $variant';
}

class AppTheme {
  static const seed = Color(0xFF0F766E); // Kharcha Teal, the original

  /// 20 real themes: 10 design families x 2 colour variants.
  /// First entry is the default (keeps the old 'kharcha_teal' id so
  /// existing installs keep a familiar look).
  static const presets = <ThemePreset>[
    // 1. Clean White — saada safed, bade saaf card, buzurg-friendly.
    ThemePreset(
      id: 'kharcha_teal', family: 'Clean White', variant: 'Teal',
      seed: Color(0xFF0F766E), cardRadius: 14, buttonRadius: 12,
      inputRadius: 12, density: VisualDensity.comfortable,
      lightBackground: Color(0xFFFFFFFF), lightCard: Color(0xFFF7FAF9),
    ),
    ThemePreset(
      id: 'clean_blue', family: 'Clean White', variant: 'Blue',
      seed: Color(0xFF2563EB), cardRadius: 14, buttonRadius: 12,
      inputRadius: 12, density: VisualDensity.comfortable,
      lightBackground: Color(0xFFFFFFFF), lightCard: Color(0xFFF6F8FE),
    ),
    // 2. Dark Premium — kaala + sunehra/chaandi, hamesha dark.
    ThemePreset(
      id: 'premium_gold', family: 'Dark Premium', variant: 'Gold',
      seed: Color(0xFFC9A227), cardRadius: 18, cardElevation: 2,
      cardBorderWidth: 1, buttonRadius: 999, inputRadius: 14,
      forceDark: true,
      darkBackground: Color(0xFF0B0B0F), darkCard: Color(0xFF17171F),
    ),
    ThemePreset(
      id: 'premium_silver', family: 'Dark Premium', variant: 'Silver',
      seed: Color(0xFF9AA7B8), cardRadius: 18, cardElevation: 2,
      cardBorderWidth: 1, buttonRadius: 999, inputRadius: 14,
      forceDark: true,
      darkBackground: Color(0xFF0C0E12), darkCard: Color(0xFF181C22),
    ),
    // 3. Neon — gehra kaala, chamakte rang, gol pill button, hamesha dark.
    ThemePreset(
      id: 'neon_cyan', family: 'Neon', variant: 'Cyan',
      seed: Color(0xFF00E5FF), cardRadius: 22, cardBorderWidth: 1.5,
      buttonRadius: 999, inputRadius: 18, filledInputs: true,
      forceDark: true,
      darkBackground: Color(0xFF050510), darkCard: Color(0xFF0D0D22),
    ),
    ThemePreset(
      id: 'neon_lime', family: 'Neon', variant: 'Lime',
      seed: Color(0xFF76FF03), cardRadius: 22, cardBorderWidth: 1.5,
      buttonRadius: 999, inputRadius: 18, filledInputs: true,
      forceDark: true,
      darkBackground: Color(0xFF060A05), darkCard: Color(0xFF101A0C),
    ),
    // 4. Paper Notebook — kagaz jaisa cream, chaukor card, border wale.
    ThemePreset(
      id: 'paper_cream', family: 'Paper Notebook', variant: 'Cream',
      seed: Color(0xFF8D6E63), cardRadius: 4, cardBorderWidth: 1,
      buttonRadius: 4, inputRadius: 4,
      lightBackground: Color(0xFFFBF6EC), lightCard: Color(0xFFFFFDF7),
      darkBackground: Color(0xFF201A15), darkCard: Color(0xFF2B231C),
    ),
    ThemePreset(
      id: 'paper_kraft', family: 'Paper Notebook', variant: 'Kraft',
      seed: Color(0xFFA16207), cardRadius: 4, cardBorderWidth: 1,
      buttonRadius: 4, inputRadius: 4,
      lightBackground: Color(0xFFF7EFE0), lightCard: Color(0xFFFCF7EA),
      darkBackground: Color(0xFF211B10), darkCard: Color(0xFF2C2415),
    ),
    // 5. Colorful — bade gol card, uthi hui parchaai, rang-biranga.
    ThemePreset(
      id: 'colorful_pink', family: 'Colorful', variant: 'Pink',
      seed: Color(0xFFDB2777), cardRadius: 26, cardElevation: 3,
      buttonRadius: 999, inputRadius: 20, filledInputs: true,
      lightBackground: Color(0xFFFFF5F9),
    ),
    ThemePreset(
      id: 'colorful_violet', family: 'Colorful', variant: 'Violet',
      seed: Color(0xFF7C3AED), cardRadius: 26, cardElevation: 3,
      buttonRadius: 999, inputRadius: 20, filledInputs: true,
      lightBackground: Color(0xFFF7F3FF),
    ),
    // 6. Ocean — gehra neela, rangin app bar.
    ThemePreset(
      id: 'ocean_deep', family: 'Ocean', variant: 'Deep',
      seed: Color(0xFF0369A1), cardRadius: 18, cardElevation: 1,
      buttonRadius: 14, inputRadius: 14, coloredAppBar: true,
      lightBackground: Color(0xFFF0F7FC),
      darkBackground: Color(0xFF07141F),
    ),
    ThemePreset(
      id: 'ocean_aqua', family: 'Ocean', variant: 'Aqua',
      seed: Color(0xFF0891B2), cardRadius: 18, cardElevation: 1,
      buttonRadius: 14, inputRadius: 14, coloredAppBar: true,
      lightBackground: Color(0xFFEFFAFB),
      darkBackground: Color(0xFF06181B),
    ),
    // 7. Sunset — narangi/gulabi, rangin app bar, naram gol card.
    ThemePreset(
      id: 'sunset_orange', family: 'Sunset', variant: 'Orange',
      seed: Color(0xFFEA580C), cardRadius: 20, cardElevation: 1,
      buttonRadius: 16, inputRadius: 16, coloredAppBar: true,
      lightBackground: Color(0xFFFFF6EF),
      darkBackground: Color(0xFF1D1008),
    ),
    ThemePreset(
      id: 'sunset_rose', family: 'Sunset', variant: 'Rose',
      seed: Color(0xFFE11D48), cardRadius: 20, cardElevation: 1,
      buttonRadius: 16, inputRadius: 16, coloredAppBar: true,
      lightBackground: Color(0xFFFFF3F5),
      darkBackground: Color(0xFF1D0A10),
    ),
    // 8. Forest — hara, border wale card, shaant.
    ThemePreset(
      id: 'forest_green', family: 'Forest', variant: 'Green',
      seed: Color(0xFF166534), cardRadius: 14, cardBorderWidth: 1,
      buttonRadius: 10, inputRadius: 10,
      lightBackground: Color(0xFFF2F7F0), lightCard: Color(0xFFFBFEFA),
      darkBackground: Color(0xFF0A140C), darkCard: Color(0xFF122016),
    ),
    ThemePreset(
      id: 'forest_moss', family: 'Forest', variant: 'Moss',
      seed: Color(0xFF4D7C0F), cardRadius: 14, cardBorderWidth: 1,
      buttonRadius: 10, inputRadius: 10,
      lightBackground: Color(0xFFF6F8EC), lightCard: Color(0xFFFDFFF6),
      darkBackground: Color(0xFF101408), darkCard: Color(0xFF1A2010),
    ),
    // 9. Royal — shaahi baingani/maroon, rangin app bar, kam gol.
    ThemePreset(
      id: 'royal_purple', family: 'Royal', variant: 'Purple',
      seed: Color(0xFF6D28D9), cardRadius: 8, cardElevation: 2,
      buttonRadius: 8, inputRadius: 8, coloredAppBar: true,
      lightBackground: Color(0xFFF6F2FC),
      darkBackground: Color(0xFF140B24),
    ),
    ThemePreset(
      id: 'royal_maroon', family: 'Royal', variant: 'Maroon',
      seed: Color(0xFF9F1239), cardRadius: 8, cardElevation: 2,
      buttonRadius: 8, inputRadius: 8, coloredAppBar: true,
      lightBackground: Color(0xFFFBF2F4),
      darkBackground: Color(0xFF200910),
    ),
    // 10. Minimal Grey — bilkul saada, compact, bina shor ke.
    ThemePreset(
      id: 'minimal_grey', family: 'Minimal Grey', variant: 'Grey',
      seed: Color(0xFF57534E), cardRadius: 10, cardBorderWidth: 1,
      buttonRadius: 8, inputRadius: 8, density: VisualDensity.compact,
      lightBackground: Color(0xFFF5F5F4), lightCard: Color(0xFFFFFFFF),
      darkBackground: Color(0xFF121212), darkCard: Color(0xFF1C1C1C),
    ),
    ThemePreset(
      id: 'minimal_slate', family: 'Minimal Grey', variant: 'Slate',
      seed: Color(0xFF475569), cardRadius: 10, cardBorderWidth: 1,
      buttonRadius: 8, inputRadius: 8, density: VisualDensity.compact,
      lightBackground: Color(0xFFF3F5F8), lightCard: Color(0xFFFFFFFF),
      darkBackground: Color(0xFF0F1319), darkCard: Color(0xFF171E28),
    ),
  ];

  /// v2.1.1 colour-only preset ids -> nearest v2.2.0 theme, so an
  /// existing user's saved choice lands on a similar colour.
  static const _legacyIds = <String, String>{
    'emerald': 'forest_green', 'forest': 'forest_green',
    'mint': 'kharcha_teal', 'jade': 'kharcha_teal',
    'turquoise': 'ocean_aqua', 'aqua': 'ocean_aqua',
    'peacock': 'ocean_deep', 'ocean': 'ocean_deep',
    'sky': 'clean_blue', 'royal_blue': 'clean_blue',
    'navy': 'ocean_deep', 'denim': 'clean_blue',
    'indigo': 'royal_purple', 'violet': 'colorful_violet',
    'purple': 'royal_purple', 'orchid': 'colorful_violet',
    'lavender': 'colorful_violet', 'plum': 'royal_maroon',
    'fuchsia': 'colorful_pink', 'magenta': 'colorful_pink',
    'rose': 'sunset_rose', 'ruby': 'royal_maroon',
    'crimson': 'sunset_rose', 'wine': 'royal_maroon',
    'berry': 'royal_maroon', 'coral': 'sunset_rose',
    'peach': 'sunset_orange', 'sunset': 'sunset_orange',
    'terracotta': 'sunset_orange', 'saffron': 'paper_kraft',
    'marigold': 'sunset_orange', 'amber': 'paper_kraft',
    'golden': 'premium_gold', 'mustard': 'paper_kraft',
    'lime': 'forest_moss', 'leaf': 'forest_green',
    'moss': 'forest_moss', 'olive': 'forest_moss',
    'coffee': 'paper_cream', 'chocolate': 'paper_cream',
    'sand': 'paper_kraft', 'stone': 'minimal_grey',
    'slate': 'minimal_slate', 'steel': 'minimal_slate',
    'graphite': 'minimal_grey', 'charcoal': 'premium_silver',
    'cyan_pop': 'neon_cyan',
  };

  static ThemePreset presetById(String? id) {
    final mapped = _legacyIds[id] ?? id;
    return presets.firstWhere((p) => p.id == mapped,
        orElse: () => presets.first);
  }

  static List<String> get families =>
      presets.map((p) => p.family).toSet().toList();

  static ThemeData _theme(ThemePreset preset, Brightness brightness,
      FontChoice font, [UiStyle? style]) {
    final st = style ?? UiStyle.byId(null);
    final id = st.id;
    final effective =
        (preset.forceDark || st.forceDark) ? Brightness.dark : brightness;
    final dark = effective == Brightness.dark;
    var scheme = ColorScheme.fromSeed(
        seedColor: st.mono ? const Color(0xFF616161) : preset.seed,
        brightness: effective);
    if (st.mono) {
      scheme = scheme.copyWith(
        primary: dark ? const Color(0xFFE0E0E0) : const Color(0xFF212121),
        onPrimary: dark ? const Color(0xFF212121) : Colors.white,
        secondary: dark ? const Color(0xFFBDBDBD) : const Color(0xFF424242),
        tertiary: dark ? const Color(0xFF9E9E9E) : const Color(0xFF616161),
        primaryContainer:
            dark ? const Color(0xFF424242) : const Color(0xFFE0E0E0),
        onPrimaryContainer: dark ? Colors.white : const Color(0xFF212121),
      );
    }
    var background = dark
        ? (st.darkBackground ?? preset.darkBackground)
        : (st.lightBackground ?? preset.lightBackground);
    var cardColor = dark ? preset.darkCard : preset.lightCard;
    final cardRadius = st.cardRadius ?? preset.cardRadius;
    final buttonRadius = st.buttonRadius ?? preset.buttonRadius;
    final inputRadius = st.inputRadius ?? preset.inputRadius;
    final coloredAppBar = st.coloredAppBar ?? preset.coloredAppBar;
    if (st.sameSurfaceCards) {
      background ??= scheme.surface;
      cardColor = background;
    }
    if (st.cardAlpha != null) {
      cardColor = (cardColor ?? scheme.surfaceContainerLow)
          .withValues(alpha: st.cardAlpha!);
    }
    if (background != null) scheme = scheme.copyWith(surface: background);
    final bg = background ?? scheme.surface;
    final hard = dark ? Colors.white : Colors.black;

    // ---- Per-style component character (v2.17: every component) ----
    final shadowKind = switch (id) {
      'flat' || 'brutalist' || 'minimal_mono' => UiShadowKind.none,
      'neumorphism' => UiShadowKind.dualSoft,
      'glass' || 'aurora' => UiShadowKind.glass,
      'clay' => UiShadowKind.clayInner,
      'skeuomorphism' => UiShadowKind.bevel,
      'neubrutalism' => UiShadowKind.hardOffset,
      'retro_os' => UiShadowKind.retroBevel,
      'spatial' => UiShadowKind.floating,
      _ => UiShadowKind.material,
    };
    final borderWidth = switch (id) {
      'brutalist' => 2.0,
      'neubrutalism' => 2.5,
      'retro_os' => 2.0,
      'glass' || 'aurora' || 'spatial' => 1.2,
      'bento' || 'minimal_mono' || 'skeuomorphism' => 1.0,
      'material' || 'dark_mode' => preset.cardBorderWidth,
      _ => 0.0,
    };
    final borderColor = switch (id) {
      'brutalist' || 'neubrutalism' || 'retro_os' => hard,
      'glass' || 'aurora' || 'spatial' =>
        Colors.white.withValues(alpha: dark ? .35 : .75),
      'neumorphism' => Colors.white.withValues(alpha: dark ? .12 : .8),
      _ => scheme.outlineVariant,
    };
    final elevation = switch (id) {
      'flat' || 'brutalist' || 'minimal_mono' || 'neubrutalism' ||
      'glass' || 'aurora' || 'spatial' || 'bento' =>
        0.0,
      'clay' => 6.0,
      'skeuomorphism' => 6.0,
      'neumorphism' => 4.0,
      'retro_os' => 2.0,
      'material' || 'dark_mode' => preset.cardElevation,        _ => preset.cardElevation > 0 ? preset.cardElevation : 2.0,
    };
    final blur = switch (id) {
      'glass' || 'spatial' => 18.0,
      'aurora' => 12.0,
      _ => 0.0,
    };
    // Surface / raised colours per style.
    final surfaceColor = cardColor ??
        switch (id) {
          'neumorphism' => bg,
          'bento' => scheme.surfaceContainerLow,
          'retro_os' => dark ? const Color(0xFF3A3A3A) : const Color(0xFFD4D0C8),
          'minimal_mono' => dark ? const Color(0xFF161616) : Colors.white,
          _ => scheme.surfaceContainerLow,
        };
    final raisedColor = switch (id) {
      'neumorphism' => bg,
      'glass' || 'aurora' || 'spatial' =>
        scheme.surface.withValues(alpha: .55),
      'clay' => scheme.primaryContainer,
      'retro_os' => dark ? const Color(0xFF4A4A4A) : const Color(0xFFC0C0C0),
      _ => scheme.surfaceContainerHigh,
    };
    Gradient? surfaceGradient;
    Gradient? buttonGradient;
    if (id == 'clay' || id == 'skeuomorphism') {
      surfaceGradient = LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [
          Color.lerp(surfaceColor, Colors.white, dark ? .10 : .35)!,
          surfaceColor,
          Color.lerp(surfaceColor, Colors.black, dark ? .25 : .10)!,
        ],
      );
      buttonGradient = LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [
          Color.lerp(scheme.primary, Colors.white, .35)!,
          scheme.primary,
          Color.lerp(scheme.primary, Colors.black, .22)!,
        ],
      );
    } else if (id == 'glass' || id == 'aurora' || id == 'spatial') {
      surfaceGradient = LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [
          Colors.white.withValues(alpha: dark ? .16 : .55),
          scheme.primary.withValues(alpha: dark ? .18 : .12),
        ],
      );
    }
    final ext = UiStyleTheme(
      id: id, cardRadius: cardRadius, buttonRadius: buttonRadius,
      inputRadius: inputRadius, borderWidth: borderWidth,
      borderColor: borderColor, surfaceColor: surfaceColor,
      raisedColor: raisedColor, shadowKind: shadowKind, blurSigma: blur,
      surfaceGradient: surfaceGradient, buttonGradient: buttonGradient,
    );

    RoundedRectangleBorder shape(double r, {double? bw, Color? bc}) =>
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(r),
          side: (bw ?? borderWidth) > 0
              ? BorderSide(color: bc ?? borderColor, width: bw ?? borderWidth)
              : BorderSide.none,
        );
    final cardShape = shape(cardRadius);
    final buttonShape = shape(buttonRadius);
    // Filled button colours: neumorphism/retro buttons are raised
    // surface, brutalist is black-on-white, glass is translucent.
    final (btnBg, btnFg) = switch (id) {
      'neumorphism' => (bg, scheme.primary),
      'retro_os' => (
          dark ? const Color(0xFF4A4A4A) : const Color(0xFFC0C0C0),
          dark ? Colors.white : Colors.black),
      'brutalist' => (hard, dark ? Colors.black : Colors.white),
      'glass' || 'aurora' || 'spatial' =>
        (scheme.primary.withValues(alpha: .8), scheme.onPrimary),
      _ => (scheme.primary, scheme.onPrimary),
    };
    final btnPadding = switch (id) {
      'clay' => const EdgeInsets.symmetric(horizontal: 24, vertical: 17),
      'brutalist' || 'retro_os' || 'minimal_mono' =>
        const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      _ => const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
    };
    final labelWeight = switch (id) {
      'brutalist' || 'neubrutalism' || 'retro_os' => FontWeight.w800,
      'clay' || 'bento' => FontWeight.w700,
      _ => FontWeight.w600,
    };
    ButtonStyle btnStyle({required bool filled}) => ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) {
              return scheme.onSurface.withValues(alpha: .12);
            }
            final base = filled ? btnBg : Colors.transparent;
            if (s.contains(WidgetState.pressed)) {
              return Color.lerp(base, Colors.black, .14);
            }
            return base;
          }),
          foregroundColor: WidgetStateProperty.all(
              filled ? btnFg : (id == 'retro_os' || id == 'brutalist' ? hard : scheme.primary)),
          elevation: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.pressed) ? elevation / 3 : elevation),
          shadowColor: WidgetStateProperty.all(
              id == 'neubrutalism' ? hard : scheme.primary.withValues(alpha: .4)),
          side: WidgetStateProperty.all(
              borderWidth > 0
                  ? BorderSide(color: borderColor, width: borderWidth)
                  : (filled
                      ? BorderSide.none
                      : BorderSide(color: scheme.primary, width: 1.2))),
          shape: WidgetStateProperty.all(buttonShape),
          padding: WidgetStateProperty.all(btnPadding),
          textStyle: WidgetStateProperty.all(TextStyle(
              fontWeight: labelWeight,
              letterSpacing: id == 'brutalist' ? 1.1 : 0)),
          overlayColor: WidgetStateProperty.all(
              scheme.primary.withValues(alpha: .12)),
        );

    final inputFill = switch (id) {
      'neumorphism' => bg,
      'retro_os' || 'neubrutalism' || 'brutalist' =>
        dark ? const Color(0xFF1E1E1E) : Colors.white,
      'glass' || 'aurora' || 'spatial' =>
        Colors.white.withValues(alpha: dark ? .10 : .45),
      'clay' => scheme.primaryContainer.withValues(alpha: .55),
      _ => scheme.surfaceContainerHighest.withValues(alpha: .55),
    };
    OutlineInputBorder inputBorder(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(inputRadius),
        borderSide: BorderSide(color: c, width: w));
    final dialogColor = switch (id) {
      'glass' || 'aurora' || 'spatial' =>
        scheme.surface.withValues(alpha: .92),
      'retro_os' => dark ? const Color(0xFF3A3A3A) : const Color(0xFFD4D0C8),
      'neumorphism' => bg,
      _ => scheme.surface,
    };

    final base = ThemeData(
      useMaterial3: true,
      brightness: effective,
      colorScheme: scheme,
      visualDensity: st.density ?? preset.density,
      extensions: [ext],
    );
    return base.copyWith(
      scaffoldBackgroundColor:
          st.gradientBackground ? Colors.transparent : bg,
      cardTheme: CardThemeData(
        elevation: elevation,
        color: surfaceColor,
        shadowColor: id == 'neubrutalism'
            ? hard
            : scheme.primary.withValues(alpha: .35),
        shape: cardShape,
        margin: id == 'bento'
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 5)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      appBarTheme: AppBarTheme(
        elevation: id == 'skeuomorphism' || id == 'clay' ? 4 : 0,
        scrolledUnderElevation: elevation,
        shadowColor: scheme.primary.withValues(alpha: .35),
        backgroundColor: coloredAppBar
            ? scheme.primary
            : (id == 'glass' || id == 'aurora' || id == 'spatial'
                ? Colors.transparent
                : bg),
        foregroundColor: coloredAppBar ? scheme.onPrimary : scheme.onSurface,
        centerTitle: false,
        shape: borderWidth > 0
            ? Border(bottom: BorderSide(color: borderColor, width: borderWidth))
            : null,
        titleTextStyle: TextStyle(
            fontSize: 20, fontWeight: labelWeight,
            letterSpacing: id == 'brutalist' ? 1.2 : 0,
            color: coloredAppBar ? scheme.onPrimary : scheme.onSurface),
      ),
      filledButtonTheme: FilledButtonThemeData(style: btnStyle(filled: true)),
      elevatedButtonTheme:
          ElevatedButtonThemeData(style: btnStyle(filled: true)),
      outlinedButtonTheme:
          OutlinedButtonThemeData(style: btnStyle(filled: false)),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.all(
              id == 'brutalist' || id == 'retro_os' ? hard : scheme.primary),
          shape: WidgetStateProperty.all(buttonShape),
          textStyle: WidgetStateProperty.all(
              TextStyle(fontWeight: labelWeight)),
          overlayColor: WidgetStateProperty.all(
              scheme.primary.withValues(alpha: .12)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateProperty.all(buttonShape),
          side: WidgetStateProperty.all(borderWidth > 0
              ? BorderSide(color: borderColor, width: borderWidth)
              : BorderSide.none),
          backgroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? scheme.primaryContainer
                  : Colors.transparent),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStateProperty.all(buttonShape),
          side: WidgetStateProperty.all(BorderSide(
              color: borderWidth > 0 ? borderColor : scheme.outline,
              width: borderWidth > 0 ? borderWidth : 1)),
          backgroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? scheme.primaryContainer
                  : Colors.transparent),
          textStyle: WidgetStateProperty.all(
              TextStyle(fontWeight: labelWeight)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: elevation == 0 && id != 'flat' ? 0 : (elevation + 2),
        highlightElevation: elevation + 4,
        backgroundColor: btnBg,
        foregroundColor: btnFg,
        shape: buttonRadius >= 999
            ? const CircleBorder()
            : shape(buttonRadius),
      ),
      chipTheme: ChipThemeData(
        elevation: id == 'clay' || id == 'skeuomorphism' ? 3 : 0,
        pressElevation: 1,
        backgroundColor: switch (id) {
          'neumorphism' => bg,
          'glass' || 'aurora' || 'spatial' =>
            Colors.white.withValues(alpha: dark ? .12 : .5),
          'retro_os' => dark ? const Color(0xFF4A4A4A) : const Color(0xFFC0C0C0),
          _ => scheme.surfaceContainerLow,
        },
        selectedColor: scheme.primaryContainer,
        checkmarkColor: scheme.onPrimaryContainer,
        labelStyle: TextStyle(fontWeight: labelWeight),
        shape: shape(buttonRadius >= 999 ? 999 : inputRadius),
        side: BorderSide(
            color: borderWidth > 0 ? borderColor : scheme.outlineVariant,
            width: borderWidth > 0 ? borderWidth : 1),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        border: inputBorder(borderWidth > 0 ? borderColor : scheme.outline,
            borderWidth > 0 ? borderWidth : 1),
        enabledBorder: inputBorder(
            borderWidth > 0 ? borderColor : scheme.outlineVariant,
            borderWidth > 0 ? borderWidth : 1),
        focusedBorder: inputBorder(
            id == 'brutalist' || id == 'neubrutalism' || id == 'retro_os'
                ? hard
                : scheme.primary,
            borderWidth > 0 ? borderWidth + .5 : 2),
        errorBorder: inputBorder(scheme.error, borderWidth > 0 ? borderWidth : 1.5),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: WidgetStateProperty.all(elevation),
        backgroundColor: WidgetStateProperty.all(inputFill),
        shape: WidgetStateProperty.all(shape(inputRadius)),
        side: WidgetStateProperty.all(borderWidth > 0
            ? BorderSide(color: borderColor, width: borderWidth)
            : BorderSide.none),
      ),
      searchViewTheme: SearchViewThemeData(
        backgroundColor: dialogColor,
        shape: shape(cardRadius),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? (id == 'neumorphism' ? scheme.primary : Colors.white)
                : (id == 'retro_os' ? hard : scheme.outline)),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? (id == 'neumorphism'
                    ? scheme.primaryContainer
                    : scheme.primary)
                : (id == 'neumorphism'
                    ? bg
                    : scheme.surfaceContainerHighest)),
        trackOutlineColor: WidgetStateProperty.all(
            borderWidth > 0 ? borderColor : scheme.outline),
        trackOutlineWidth:
            WidgetStateProperty.all(borderWidth > 0 ? borderWidth : 1),
        thumbIcon: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? Icon(Icons.check, size: 14, color: scheme.primary)
                : null),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? scheme.primary
                : Colors.transparent),
        checkColor: WidgetStateProperty.all(scheme.onPrimary),
        side: BorderSide(
            color: borderWidth > 0 ? borderColor : scheme.outline,
            width: borderWidth > 0 ? borderWidth : 1.6),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
                id == 'clay' || id == 'glass' || id == 'spatial' ? 7 : 2)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? scheme.primary
                : (borderWidth > 0 ? borderColor : scheme.outline)),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: scheme.primary,
        inactiveTrackColor: scheme.surfaceContainerHighest,
        thumbColor: id == 'neubrutalism' || id == 'brutalist'
            ? hard
            : scheme.primary,
        overlayColor: scheme.primary.withValues(alpha: .15),
        trackHeight: switch (id) {
          'clay' || 'skeuomorphism' => 8,
          'brutalist' || 'retro_os' => 3,
          'minimal_mono' || 'flat' => 2,
          _ => 4,
        },
        thumbShape: RoundSliderThumbShape(
            enabledThumbRadius: id == 'clay' ? 13 : 10,
            elevation: elevation),
        valueIndicatorColor: scheme.primary,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: scheme.surfaceContainerHighest,
        linearMinHeight: switch (id) {
          'clay' || 'skeuomorphism' => 9,
          'brutalist' || 'retro_os' || 'minimal_mono' => 4,
          _ => 6,
        },
        borderRadius: BorderRadius.circular(
            id == 'brutalist' || id == 'retro_os' ? 0 : 999),
      ),
      listTileTheme: ListTileThemeData(
        tileColor: id == 'bento' ? surfaceColor : null,
        selectedTileColor: scheme.primaryContainer.withValues(
            alpha: id == 'glass' || id == 'spatial' ? .5 : 1),
        selectedColor: scheme.onPrimaryContainer,
        iconColor: scheme.primary,
        shape: shape(cardRadius),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: shape(cardRadius),
        collapsedShape: shape(cardRadius),
        backgroundColor: surfaceColor,
        collapsedBackgroundColor: surfaceColor,
        iconColor: scheme.primary,
      ),
      dialogTheme: DialogThemeData(
        elevation: elevation + 8,
        backgroundColor: dialogColor,
        surfaceTintColor: Colors.transparent,
        shape: shape(cardRadius + 4),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        elevation: elevation + 6,
        backgroundColor: dialogColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.vertical(top: Radius.circular(cardRadius + 8)),
          side: borderWidth > 0
              ? BorderSide(color: borderColor, width: borderWidth)
              : BorderSide.none,
        ),
        showDragHandle: true,
        dragHandleColor: scheme.outline,
      ),
      drawerTheme: DrawerThemeData(
        elevation: elevation + 8,
        backgroundColor: dialogColor,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius:
              BorderRadius.horizontal(right: Radius.circular(cardRadius)),
          side: borderWidth > 0
              ? BorderSide(color: borderColor, width: borderWidth)
              : BorderSide.none,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        elevation: elevation,
        backgroundColor: raisedColor,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: shape(buttonRadius >= 999 ? 999 : inputRadius),
        labelTextStyle: WidgetStateProperty.all(
            TextStyle(fontWeight: labelWeight, fontSize: 12)),
      ),
      tabBarTheme: TabBarThemeData(
        indicator: BoxDecoration(
          color: scheme.primaryContainer,
          borderRadius: BorderRadius.circular(buttonRadius),
          border: borderWidth > 0
              ? Border.all(color: borderColor, width: borderWidth)
              : null,
        ),
        labelColor: scheme.onPrimaryContainer,
        unselectedLabelColor: scheme.onSurfaceVariant,
        labelStyle: TextStyle(fontWeight: labelWeight),
        dividerColor: borderWidth > 0 ? borderColor : scheme.outlineVariant,
      ),
      popupMenuTheme: PopupMenuThemeData(
        elevation: elevation + 6,
        color: dialogColor,
        surfaceTintColor: Colors.transparent,
        shape: shape(cardRadius),
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        inputDecorationTheme: InputDecorationTheme(
          filled: true, fillColor: inputFill,
          border: inputBorder(
              borderWidth > 0 ? borderColor : scheme.outline,
              borderWidth > 0 ? borderWidth : 1),
        ),
        menuStyle: MenuStyle(
          elevation: WidgetStateProperty.all(elevation + 6),
          backgroundColor: WidgetStateProperty.all(dialogColor),
          shape: WidgetStateProperty.all(shape(cardRadius)),
          side: WidgetStateProperty.all(borderWidth > 0
              ? BorderSide(color: borderColor, width: borderWidth)
              : BorderSide.none),
        ),
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          elevation: WidgetStateProperty.all(elevation + 6),
          backgroundColor: WidgetStateProperty.all(dialogColor),
          shape: WidgetStateProperty.all(shape(cardRadius)),
          side: WidgetStateProperty.all(borderWidth > 0
              ? BorderSide(color: borderColor, width: borderWidth)
              : BorderSide.none),
        ),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: scheme.primary,
        textColor: scheme.onPrimary,
        textStyle: TextStyle(fontWeight: labelWeight, fontSize: 11),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: hard.withValues(alpha: .92),
          borderRadius: BorderRadius.circular(
              id == 'brutalist' || id == 'retro_os' ? 0 : 8),
          border: borderWidth > 0
              ? Border.all(color: borderColor, width: borderWidth)
              : null,
        ),
        textStyle: TextStyle(
            color: dark ? Colors.black : Colors.white,
            fontWeight: labelWeight),
      ),
      dividerTheme: DividerThemeData(
        color: borderWidth > 0 ? borderColor : scheme.outlineVariant,
        thickness: borderWidth > 0 ? borderWidth : .6,
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(
            scheme.primary.withValues(alpha: .55)),
        radius: Radius.circular(id == 'brutalist' ? 0 : 999),
        thickness: WidgetStateProperty.all(id == 'retro_os' ? 10 : 5),
      ),
      bottomAppBarTheme: BottomAppBarThemeData(
        elevation: elevation,
        color: raisedColor,
        surfaceTintColor: Colors.transparent,
        shadowColor: borderWidth > 0 ? borderColor : null,
      ),
      textTheme: AppFonts.textTheme(font, base.textTheme),
      primaryTextTheme: AppFonts.textTheme(font, base.primaryTextTheme),
    );
  }

  static ThemeData light(
          [ThemePreset? preset, FontChoice? font, UiStyle? style]) =>
      _theme(preset ?? presets.first, Brightness.light,
          font ?? AppFonts.choices.first, style);
  static ThemeData dark(
          [ThemePreset? preset, FontChoice? font, UiStyle? style]) =>
      _theme(preset ?? presets.first, Brightness.dark,
          font ?? AppFonts.choices.first, style);

  /// Gradient painted behind the app for gradient UI styles
  /// (Aurora / Glass / Spatial / Clay), derived from the colour theme.
  static BoxDecoration? backgroundDecoration(
      ThemePreset preset, Brightness brightness, UiStyle style) {
    if (!style.gradientBackground) return null;
    final dark = preset.forceDark || style.forceDark ||
        brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
        seedColor: preset.seed,
        brightness: dark ? Brightness.dark : Brightness.light);
    // Aurora flows through several hues; glass/spatial stay calmer
    // so the frosted panels read; clay is a soft pastel wash.
    final colors = switch (style.id) {
      'aurora' => [
          scheme.primary, scheme.secondary, scheme.tertiary,
          scheme.primaryContainer,
        ],
      'clay' => dark
          ? [scheme.primaryContainer, scheme.surface, scheme.secondaryContainer]
          : [scheme.primaryContainer, scheme.surface, scheme.tertiaryContainer],
      _ => dark
          ? [
              scheme.primary.withValues(alpha: 0.65),
              scheme.surface,
              scheme.tertiary.withValues(alpha: 0.55),
            ]
          : [scheme.primaryContainer, scheme.surface, scheme.tertiaryContainer],
    };
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
    );
  }
}
