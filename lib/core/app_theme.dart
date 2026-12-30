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
    if (id == 'default') return presets.first;
    final mapped = _legacyIds[id] ?? id;
    return presets.firstWhere((p) => p.id == mapped,
        orElse: () => presets.first);
  }

  static List<String> get families =>
      presets.map((p) => p.family).toSet().toList();

  // ------------------------------------------------------------------
  // Contrast engine (v2.18). Every text/icon colour that reaches the
  // screen is checked against the surface it sits on. If a colour
  // would be hard to read (the v2.17 invisible-text bug: filter chip
  // labels, text over gradients, light accents on light surfaces),
  // it is darkened/lightened — hue kept — until it passes WCAG AA
  // 4.5:1 for text. Tests verify every style x theme x brightness.
  // ------------------------------------------------------------------

  static double _lum(Color c) => c.computeLuminance();

  /// WCAG contrast ratio between two opaque colours.
  static double contrastRatio(Color a, Color b) {
    final la = _lum(a), lb = _lum(b);
    final hi = la > lb ? la : lb;
    final lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }

  /// [fg] composited over [bg] (fg may be translucent).
  static Color _over(Color fg, Color bg) => Color.alphaBlend(fg, bg);

  /// Black or white, whichever reads better on [bg].
  static Color readableOn(Color bg) =>
      contrastRatio(Colors.black, bg) >= contrastRatio(Colors.white, bg)
          ? Colors.black
          : Colors.white;

  /// [color] adjusted (hue kept) until it reads at [min] contrast on
  /// every background in [bgs]. Already-readable colours pass through
  /// unchanged, so good designs are untouched.
  static Color ensureContrast(Color color, List<Color> bgs,
      {double min = 4.5}) {
    bool ok(Color c) => bgs.every((bg) => contrastRatio(_over(c, bg), bg) >= min);
    if (ok(color)) return color;
    final hsl = HSLColor.fromColor(color);
    // Move lightness away from the backgrounds' average lightness.
    final bgL = bgs.map((b) => HSLColor.fromColor(b).lightness)
            .reduce((a, b) => a + b) /
        bgs.length;
    final dir = bgL > 0.5 ? -1.0 : 1.0;
    var l = hsl.lightness;
    for (var i = 0; i < 40; i++) {
      l = (l + dir * 0.025).clamp(0.0, 1.0);
      final c = hsl.withLightness(l).toColor().withValues(alpha: color.a);
      if (ok(c)) return c;
      if (l == 0 || l == 1) break;
    }
    // Last resort: pure black/white, best worst-case contrast.
    double worst(Color c) =>
        bgs.map((bg) => contrastRatio(c, bg)).reduce((a, b) => a < b ? a : b);
    return worst(Colors.black) >= worst(Colors.white)
        ? Colors.black
        : Colors.white;
  }


  /// ORIGINAL pre-UI-styles theme (v2.15 era), used only for the
  /// Default UI style. This deliberately bypasses the v2.17/v2.18
  /// component-theme + contrast engine: colours are the plain
  /// ColorScheme.fromSeed scheme (no contrast shifting, no tinted
  /// containers), inputs/buttons/cards use the preset shape only,
  /// and every other component keeps its Material 3 default, exactly
  /// as the app looked before UI styles existed. Picking Default
  /// must feel like nothing ever changed.
  static ThemeData _originalTheme(
      ThemePreset preset, Brightness brightness, FontChoice font) {
    final effective = preset.forceDark ? Brightness.dark : brightness;
    final dark = effective == Brightness.dark;
    final scheme =
        ColorScheme.fromSeed(seedColor: preset.seed, brightness: effective);
    final bg = (dark ? preset.darkBackground : preset.lightBackground) ??
        scheme.surface;
    final card =
        (dark ? preset.darkCard : preset.lightCard) ?? scheme.surfaceContainerLow;
    final ext = UiStyleTheme(
      id: 'default',
      cardRadius: preset.cardRadius,
      buttonRadius: preset.buttonRadius,
      inputRadius: preset.inputRadius,
      borderWidth: preset.cardBorderWidth,
      borderColor: scheme.outlineVariant,
      surfaceColor: card,
      raisedColor: scheme.surfaceContainer,
      onSurfaceColor: scheme.onSurface,
      shadowKind: UiShadowKind.material,
    );
    RoundedRectangleBorder shape(double r, {bool border = false}) =>
        RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(r),
          side: border && preset.cardBorderWidth > 0
              ? BorderSide(
                  color: scheme.outlineVariant,
                  width: preset.cardBorderWidth)
              : BorderSide.none,
        );
    final base = ThemeData(
      useMaterial3: true,
      brightness: effective,
      colorScheme: scheme,
      visualDensity: preset.density,
      extensions: [ext],
    );
    return base.copyWith(
      scaffoldBackgroundColor: bg,
      textTheme: AppFonts.textTheme(font, base.textTheme),
      cardTheme: CardThemeData(
        elevation: preset.cardElevation,
        color: card,
        shape: shape(preset.cardRadius, border: true),
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      appBarTheme: AppBarTheme(
        elevation: 0,
        backgroundColor: preset.coloredAppBar ? scheme.primary : bg,
        foregroundColor:
            preset.coloredAppBar ? scheme.onPrimary : scheme.onSurface,
        centerTitle: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: shape(preset.buttonRadius)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(shape: shape(preset.buttonRadius)),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: shape(preset.buttonRadius)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: shape(preset.buttonRadius)),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        shape: preset.buttonRadius >= 999
            ? const CircleBorder()
            : shape(preset.buttonRadius),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerLow,
        selectedColor: scheme.primaryContainer,
        secondarySelectedColor: scheme.primaryContainer,
        checkmarkColor: scheme.onPrimaryContainer,
        labelStyle: TextStyle(color: scheme.onSurface),
        secondaryLabelStyle: TextStyle(color: scheme.onPrimaryContainer),
        shape: shape(preset.inputRadius),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: preset.filledInputs,
        fillColor: scheme.surfaceContainerHighest,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(preset.inputRadius),
          borderSide: BorderSide(color: scheme.outline),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(preset.inputRadius),
          borderSide: BorderSide(color: scheme.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(preset.inputRadius),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      // Everything else (switch, checkbox, radio, slider, progress,
      // dialog, bottom sheet, drawer, list tile, navigation bar,
      // tab bar, menus, badge, tooltip, divider, scrollbar, search)
      // intentionally keeps the Material 3 default: that is the
      // original look.
    );
  }

  /// Applies ONE style's complete tokens (its own file under
  /// ui_styles/) over ONE colour theme preset + font. No per-style
  /// branching lives here: every shape/surface decision comes from
  /// the tokens, so styles cannot conflict or override each other.
  /// Default (usePreset) restores the original pre-styles look.
  static ThemeData _theme(ThemePreset preset, Brightness brightness,
      FontChoice font, [UiStyle? style]) {
    final st = style ?? UiStyles.byId(null);
    if (st.usePreset) return _originalTheme(preset, brightness, font);
    // Neutral schemes (Soft UI) also ignore a preset's forceDark:
    // the style stays white in light mode whichever theme is picked.
    final effective = (st.neutralScheme
            ? st.forceDark
            : (preset.forceDark || st.forceDark))
        ? Brightness.dark
        : brightness;
    final dark = effective == Brightness.dark;
    var scheme = ColorScheme.fromSeed(
        // A neutral-scheme style (Soft UI) is seeded from plain
        // grey so the chosen colour theme can never tint its
        // white surfaces; its accent colour is applied only to
        // small accent states below, never as the seed (seeding
        // from orange tinted everything warm and the contrast
        // engine darkened the orange itself into chocolate brown).
        seedColor: st.neutralScheme
            ? const Color(0xFF6B7280)
            : (st.mono ? const Color(0xFF616161) : preset.seed),
        brightness: effective);
    // Small accent states only (filled button, toggle, slider,
    // progress, selected chip). Exact accent colour, never
    // contrast-shifted; its label uses readableOn() instead.
    final accent = st.accentColor;
    if (st.neutralScheme) {
      // Truly neutral text/icon colours: dark grey on white,
      // white/grey on soft dark grey. No hue leak at all.
      scheme = scheme.copyWith(
        primary: dark ? const Color(0xFFE8EAED) : const Color(0xFF3F444B),
        onPrimary: dark ? const Color(0xFF22262D) : Colors.white,
        secondary: dark ? const Color(0xFFC9CDD3) : const Color(0xFF5F656D),
        onSecondary: dark ? const Color(0xFF22262D) : Colors.white,
        tertiary: dark ? const Color(0xFFB7BCC4) : const Color(0xFF6E747C),
        onTertiary: dark ? const Color(0xFF22262D) : Colors.white,
        onSurface: dark ? Colors.white : const Color(0xFF1F2328),
        onSurfaceVariant:
            dark ? const Color(0xFFC9CDD3) : const Color(0xFF565D66),
      );
    }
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

    // Tokens, or the preset's own shape for Default.
    final cardRadius = st.usePreset ? preset.cardRadius : st.cardRadius;
    final buttonRadius = st.usePreset ? preset.buttonRadius : st.buttonRadius;
    final inputRadius = st.usePreset ? preset.inputRadius : st.inputRadius;
    final borderWidth =
        st.usePreset ? preset.cardBorderWidth : st.borderWidth;
    final elevation = st.usePreset ? preset.cardElevation : st.elevation;
    final coloredAppBar =
        st.usePreset ? preset.coloredAppBar : st.coloredAppBar;

    var background = dark
        ? (st.darkBackground ?? preset.darkBackground)
        : (st.lightBackground ?? preset.lightBackground);
    background ??= scheme.surface;
    final bg = background;

    // Surface containers rebuilt as tints of the real background, so
    // scheme colours can never clash with a preset/style background
    // override (a v2.17 invisible-text source).
    Color tint(double t) => Color.lerp(bg, scheme.onSurface, t)!;
    // Neutral schemes keep containers barely-there white/grey.
    final tintScale = st.neutralScheme ? 0.45 : 1.0;
    scheme = scheme.copyWith(
      surface: bg,
      surfaceContainerLowest: tint((dark ? 0.02 : 0.0) * tintScale),
      surfaceContainerLow: tint(0.04 * tintScale),
      surfaceContainer: tint(0.07 * tintScale),
      surfaceContainerHigh: tint(0.10 * tintScale),
      surfaceContainerHighest: tint(0.14 * tintScale),
      surfaceVariant: tint(0.10 * tintScale),
    );

    // Card / surface colour from the style's surface mode.
    var surfaceColor = switch (st.surfaceMode) {
      UiSurfaceMode.preset =>
        (dark ? preset.darkCard : preset.lightCard) ?? tint(0.04),
      UiSurfaceMode.container => tint(0.04),
      UiSurfaceMode.sameBg => bg,
      UiSurfaceMode.translucent => tint(0.04),
      UiSurfaceMode.retro =>
        dark ? const Color(0xFF3A3A3A) : const Color(0xFFD4D0C8),
      UiSurfaceMode.mono => dark ? const Color(0xFF161616) : Colors.white,
    };
    // Fixed surface colours (Soft UI white cards) win over the
    // surface mode, in both brightnesses.
    final fixedSurface = dark ? st.darkSurface : st.lightSurface;
    if (fixedSurface != null) surfaceColor = fixedSurface;
    if (st.cardAlpha < 1) {
      surfaceColor = surfaceColor.withValues(alpha: st.cardAlpha);
    }
    // Worst-case surfaces text can sit on: background, card composited
    // over background and over each gradient stop.
    final gradientStops = _gradientColors(preset, effective, st);
    final textSurfaces = <Color>[
      bg,
      _over(surfaceColor, bg),
      for (final g in gradientStops) _over(surfaceColor, g),
      ...gradientStops,
      // Containers / chips / dialogs / inputs text also sits on.
      tint(0.03), tint(0.04), tint(0.06), tint(0.07), tint(0.10),
      tint(0.14), tint(0.16),
      dark ? const Color(0xFF1E1E1E) : Colors.white,
      dark ? const Color(0xFF4A4A4A) : const Color(0xFFC0C0C0),
      dark ? const Color(0xFF3A3A3A) : const Color(0xFFD4D0C8),
    ];

    // --- Contrast enforcement: accents + text colours ---
    final primary = ensureContrast(scheme.primary, textSurfaces);
    final secondary = ensureContrast(scheme.secondary, textSurfaces);
    final tertiary = ensureContrast(scheme.tertiary, textSurfaces);
    final error = ensureContrast(scheme.error, textSurfaces);
    final onSurface = ensureContrast(scheme.onSurface, textSurfaces);
    final onSurfaceVariant =
        ensureContrast(scheme.onSurfaceVariant, textSurfaces);
    // Neutral schemes (Soft UI) keep containers near-white/grey so
    // container surfaces (balance card, drawer header, selected
    // tiles) stay white like the reel instead of grey-blue blocks.
    final containerT = st.neutralScheme ? (dark ? 0.16 : 0.07) : null;
    final primaryContainer =
        Color.lerp(bg, primary, containerT ?? (dark ? 0.32 : 0.18))!;
    final secondaryContainer = Color.lerp(
        bg, secondary, containerT ?? (dark ? 0.30 : 0.16))!;
    final tertiaryContainer = Color.lerp(
        bg, tertiary, containerT ?? (dark ? 0.30 : 0.16))!;
    scheme = scheme.copyWith(
      primary: primary,
      onPrimary: readableOn(primary),
      primaryContainer: primaryContainer,
      onPrimaryContainer: ensureContrast(
          scheme.onPrimaryContainer, [primaryContainer]),
      secondary: secondary,
      onSecondary: readableOn(secondary),
      secondaryContainer: secondaryContainer,
      onSecondaryContainer:
          ensureContrast(scheme.onSecondaryContainer, [secondaryContainer]),
      tertiary: tertiary,
      onTertiary: readableOn(tertiary),
      tertiaryContainer: tertiaryContainer,
      onTertiaryContainer:
          ensureContrast(scheme.onTertiaryContainer, [tertiaryContainer]),
      error: error,
      onError: readableOn(error),
      onSurface: onSurface,
      onSurfaceVariant: onSurfaceVariant,
      outline: ensureContrast(scheme.outline, textSurfaces, min: 3),
      outlineVariant:
          ensureContrast(scheme.outlineVariant, textSurfaces, min: 1.6),
    );

    final hard = dark ? Colors.white : Colors.black;
    final borderColor = st.hardBorder
        ? hard
        : (st.blurSigma > 0
            ? ensureContrast(
                Colors.white.withValues(alpha: dark ? .55 : .9),
                textSurfaces,
                min: 1.6)
            : scheme.outlineVariant);
    final raisedColor = fixedSurface ??
        switch (st.surfaceMode) {
      UiSurfaceMode.sameBg => bg,
      UiSurfaceMode.translucent => tint(0.10),
      UiSurfaceMode.retro =>
        dark ? const Color(0xFF4A4A4A) : const Color(0xFFC0C0C0),
      _ => tint(0.10),
    };

    Gradient? surfaceGradient;
    Gradient? buttonGradient;
    if (st.shadowKind == UiShadowKind.clayInner ||
        st.shadowKind == UiShadowKind.bevel) {
      final solid = _over(surfaceColor, bg);
      surfaceGradient = LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [
          Color.lerp(solid, Colors.white, dark ? .10 : .30)!,
          solid,
          Color.lerp(solid, Colors.black, dark ? .22 : .08)!,
        ],
      );
      buttonGradient = LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [
          Color.lerp(primary, Colors.white, .30)!,
          primary,
          Color.lerp(primary, Colors.black, .20)!,
        ],
      );
    } else if (st.blurSigma > 0) {
      surfaceGradient = LinearGradient(
        begin: Alignment.topLeft, end: Alignment.bottomRight,
        colors: [
          _over(Colors.white.withValues(alpha: dark ? .14 : .45), bg),
          _over(primary.withValues(alpha: dark ? .16 : .10), bg),
        ],
      );
    }

    final ext = UiStyleTheme(
      id: st.id, cardRadius: cardRadius, buttonRadius: buttonRadius,
      inputRadius: inputRadius, borderWidth: borderWidth,
      borderColor: borderColor, surfaceColor: surfaceColor,
      raisedColor: raisedColor, onSurfaceColor: onSurface,
      shadowKind: st.usePreset ? UiShadowKind.material : st.shadowKind,
      blurSigma: st.blurSigma,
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

    // Button colours from the style's button mode; foreground is
    // always contrast-checked against the button background.
    final btnBg = switch (st.buttonMode) {
      // Accent styles: filled button is the exact accent colour
      // (Soft UI orange), label readableOn() it — never darkened.
      UiButtonMode.primary => accent ?? primary,
      UiButtonMode.surfaceRaised => bg,
      UiButtonMode.retro =>
        dark ? const Color(0xFF4A4A4A) : const Color(0xFFC0C0C0),
      UiButtonMode.hard => hard,
      UiButtonMode.translucentPrimary => primary,
    };
    final btnFg = st.buttonMode == UiButtonMode.surfaceRaised
        ? primary
        : readableOn(btnBg);
    final labelWeight = st.fontWeight;
    ButtonStyle btnStyle({required bool filled}) => ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) {
              return onSurface.withValues(alpha: .12);
            }
            final base = filled ? btnBg : Colors.transparent;
            if (s.contains(WidgetState.pressed)) {
              return Color.lerp(base, Colors.black, .14);
            }
            return base;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((s) {
            if (s.contains(WidgetState.disabled)) {
              return ensureContrast(
                  onSurface.withValues(alpha: .55), textSurfaces, min: 3);
            }
            return filled ? btnFg : primary;
          }),
          iconColor: WidgetStateProperty.all(filled ? btnFg : primary),
          elevation: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.pressed)
                  ? (st.shadowKind == UiShadowKind.softUi
                      ? 0
                      : elevation / 3)
                  : elevation),
          shadowColor: WidgetStateProperty.all(
              st.hardBorder ? hard : primary.withValues(alpha: .4)),
          side: WidgetStateProperty.all(borderWidth > 0
              ? BorderSide(color: borderColor, width: borderWidth)
              : (filled
                  ? BorderSide.none
                  : BorderSide(color: primary, width: 1.2))),
          shape: WidgetStateProperty.all(buttonShape),
          padding: WidgetStateProperty.all(EdgeInsets.symmetric(
              horizontal: st.buttonPadH, vertical: st.buttonPadV)),
          textStyle: WidgetStateProperty.all(TextStyle(
              fontWeight: labelWeight, letterSpacing: st.letterSpacing)),
          overlayColor:
              WidgetStateProperty.all(primary.withValues(alpha: .12)),
        );

    final inputFill = switch (st.inputMode) {
      UiInputMode.container => tint(0.07),
      UiInputMode.sameBg => bg,
      UiInputMode.white => dark ? const Color(0xFF1E1E1E) : Colors.white,
      UiInputMode.translucent => tint(0.10),
      UiInputMode.pastel => primaryContainer,
      // Inset (Soft UI): clearly darker than the white cards so
      // the field reads as sunken/pressed into the surface.
      UiInputMode.inset => Color.lerp(bg, Colors.black, dark ? 0.28 : 0.10)!,
    };
    final insetEdge = Color.lerp(bg, Colors.white, dark ? 0.18 : 0.75)!;
    final inputText = ensureContrast(onSurface, [inputFill]);
    final inputHint = ensureContrast(onSurfaceVariant, [inputFill]);
    OutlineInputBorder inputBorder(Color c, double w) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(inputRadius),
        borderSide: BorderSide(color: c, width: w));

    final dialogColor = switch (st.dialogMode) {
      UiDialogMode.surface => tint(0.03),
      UiDialogMode.translucent => tint(0.05),
      UiDialogMode.retro =>
        dark ? const Color(0xFF3A3A3A) : const Color(0xFFD4D0C8),
      UiDialogMode.sameBg => bg,
    };
    final dialogText = ensureContrast(onSurface, [dialogColor]);

    // Chip colours: label + selected label explicitly readable —
    // this is the filter-chip text that vanished in v2.17.
    final chipBg = fixedSurface ??
        switch (st.surfaceMode) {
          UiSurfaceMode.sameBg => bg,
          UiSurfaceMode.retro =>
            dark ? const Color(0xFF4A4A4A) : const Color(0xFFC0C0C0),
          _ => tint(0.06),
        };
    final chipLabel = ensureContrast(onSurface, [chipBg, ...textSurfaces]);
    final chipSelectedBg = accent ?? primaryContainer;
    final chipSelectedLabel = accent != null
        ? readableOn(accent)
        : ensureContrast(scheme.onPrimaryContainer, [primaryContainer]);
    // Selected states that sit on primaryContainer (tabs, nav,
    // list tiles) keep a container-readable label, distinct from
    // the solid-accent chip label above.
    final containerSelectedLabel =
        ensureContrast(scheme.onPrimaryContainer, [primaryContainer]);

    final base = ThemeData(
      useMaterial3: true,
      brightness: effective,
      colorScheme: scheme,
      visualDensity: st.usePreset ? preset.density : st.visualDensity,
      extensions: [ext],
    );
    // Text theme with explicit readable colours on every style.
    final textTheme = AppFonts.textTheme(font, base.textTheme).apply(
      bodyColor: onSurface,
      displayColor: onSurface,
    );

    return base.copyWith(
      scaffoldBackgroundColor:
          st.gradientBackground ? Colors.transparent : bg,
      textTheme: textTheme,
      primaryTextTheme: textTheme,
      iconTheme: IconThemeData(color: onSurface),
      primaryIconTheme: IconThemeData(
          color: coloredAppBar ? readableOn(primary) : onSurface),
      cardTheme: CardThemeData(
        elevation: elevation,
        color: surfaceColor,
        shadowColor: st.shadowKind == UiShadowKind.softUi
            ? const Color(0xFFA3B1C6)
            : (st.hardBorder ? hard : primary.withValues(alpha: .35)),
        shape: cardShape,
        margin: st.id == 'bento'
            ? const EdgeInsets.symmetric(horizontal: 12, vertical: 5)
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      appBarTheme: AppBarTheme(
        elevation: elevation > 4 ? 4 : 0,
        scrolledUnderElevation: elevation,
        shadowColor: primary.withValues(alpha: .35),
        backgroundColor: coloredAppBar
            ? primary
            : (st.gradientBackground ? Colors.transparent : bg),
        foregroundColor: coloredAppBar ? readableOn(primary) : onSurface,
        centerTitle: false,
        shape: borderWidth > 0
            ? Border(bottom: BorderSide(color: borderColor, width: borderWidth))
            : null,
        titleTextStyle: TextStyle(
            fontSize: 20, fontWeight: labelWeight,
            letterSpacing: st.letterSpacing,
            color: coloredAppBar ? readableOn(primary) : onSurface),
        iconTheme: IconThemeData(
            color: coloredAppBar ? readableOn(primary) : onSurface),
        actionsIconTheme: IconThemeData(
            color: coloredAppBar ? readableOn(primary) : onSurface),
      ),
      filledButtonTheme: FilledButtonThemeData(style: btnStyle(filled: true)),
      elevatedButtonTheme:
          ElevatedButtonThemeData(style: btnStyle(filled: true)),
      outlinedButtonTheme:
          OutlinedButtonThemeData(style: btnStyle(filled: false)),
      textButtonTheme: TextButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.all(primary),
          iconColor: WidgetStateProperty.all(primary),
          shape: WidgetStateProperty.all(buttonShape),
          textStyle: WidgetStateProperty.all(
              TextStyle(fontWeight: labelWeight)),
          overlayColor:
              WidgetStateProperty.all(primary.withValues(alpha: .12)),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? chipSelectedLabel
                  : onSurface),
          shape: WidgetStateProperty.all(buttonShape),
          side: WidgetStateProperty.all(borderWidth > 0
              ? BorderSide(color: borderColor, width: borderWidth)
              : BorderSide.none),
          backgroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? chipSelectedBg
                  : Colors.transparent),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? chipSelectedLabel
                  : chipLabel),
          iconColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? chipSelectedLabel
                  : chipLabel),
          shape: WidgetStateProperty.all(buttonShape),
          side: WidgetStateProperty.all(BorderSide(
              color: borderWidth > 0 ? borderColor : scheme.outline,
              width: borderWidth > 0 ? borderWidth : 1)),
          backgroundColor: WidgetStateProperty.resolveWith((s) =>
              s.contains(WidgetState.selected)
                  ? chipSelectedBg
                  : chipBg),
          textStyle: WidgetStateProperty.all(
              TextStyle(fontWeight: labelWeight)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        elevation: elevation + 2,
        highlightElevation: elevation + 4,
        backgroundColor: btnBg,
        foregroundColor: btnFg,
        shape: buttonRadius >= 999
            ? const CircleBorder()
            : shape(buttonRadius),
      ),
      chipTheme: ChipThemeData(
        elevation: elevation > 3 ? 3 : 0,
        pressElevation: 1,
        backgroundColor: chipBg,
        disabledColor: chipBg,
        selectedColor: chipSelectedBg,
        secondarySelectedColor: chipSelectedBg,
        checkmarkColor: chipSelectedLabel,
        deleteIconColor: chipLabel,
        labelStyle: TextStyle(color: chipLabel, fontWeight: labelWeight),
        secondaryLabelStyle:
            TextStyle(color: chipSelectedLabel, fontWeight: labelWeight),
        shape: shape(buttonRadius >= 999 ? 999 : inputRadius),
        side: BorderSide(
            color: borderWidth > 0 ? borderColor : scheme.outline,
            width: borderWidth > 0 ? borderWidth : 1),
        iconTheme: IconThemeData(color: chipLabel),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        labelStyle: TextStyle(color: inputHint),
        floatingLabelStyle: TextStyle(color: primary),
        hintStyle: TextStyle(color: inputHint),
        helperStyle: TextStyle(color: inputHint),
        counterStyle: TextStyle(color: inputHint),
        prefixIconColor: inputHint,
        suffixIconColor: inputHint,
        iconColor: inputHint,
        border: inputBorder(
            st.inputMode == UiInputMode.inset
                ? insetEdge
                : (borderWidth > 0 ? borderColor : scheme.outline),
            st.inputMode == UiInputMode.inset
                ? 1.5
                : (borderWidth > 0 ? borderWidth : 1)),
        enabledBorder: inputBorder(
            st.inputMode == UiInputMode.inset
                ? insetEdge
                : (borderWidth > 0 ? borderColor : scheme.outline),
            st.inputMode == UiInputMode.inset
                ? 1.5
                : (borderWidth > 0 ? borderWidth : 1)),
        focusedBorder: inputBorder(
            st.hardBorder ? hard : (accent ?? primary),
            borderWidth > 0 ? borderWidth + .5 : 2),
        errorBorder:
            inputBorder(error, borderWidth > 0 ? borderWidth : 1.5),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: WidgetStateProperty.all(elevation),
        backgroundColor: WidgetStateProperty.all(inputFill),
        textStyle: WidgetStateProperty.all(TextStyle(color: inputText)),
        hintStyle: WidgetStateProperty.all(TextStyle(color: inputHint)),
        shape: WidgetStateProperty.all(shape(inputRadius)),
        side: WidgetStateProperty.all(st.inputMode == UiInputMode.inset
            ? BorderSide(color: insetEdge, width: 1.5)
            : (borderWidth > 0
                ? BorderSide(color: borderColor, width: borderWidth)
                : BorderSide.none)),
      ),
      searchViewTheme: SearchViewThemeData(
        backgroundColor: dialogColor,
        headerTextStyle: TextStyle(color: dialogText),
        headerHintStyle: TextStyle(color: inputHint),
        shape: shape(cardRadius),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? readableOn(accent ?? primary)
                : onSurfaceVariant),
        trackColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? (accent ?? primary)
                : tint(0.16)),
        trackOutlineColor: WidgetStateProperty.all(
            borderWidth > 0 ? borderColor : scheme.outline),
        trackOutlineWidth:
            WidgetStateProperty.all(borderWidth > 0 ? borderWidth : 1),
        thumbIcon: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? Icon(Icons.check, size: 14, color: accent ?? primary)
                : null),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? (accent ?? primary)
                : Colors.transparent),
        checkColor: WidgetStateProperty.all(readableOn(accent ?? primary)),
        side: BorderSide(
            color: borderWidth > 0 ? borderColor : scheme.outline,
            width: borderWidth > 0 ? borderWidth : 1.6),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(st.checkboxRadius)),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) =>
            s.contains(WidgetState.selected)
                ? (accent ?? primary)
                : scheme.outline),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accent ?? primary,
        inactiveTrackColor: tint(0.16),
        thumbColor: st.hardBorder ? hard : (accent ?? primary),
        overlayColor: (accent ?? primary).withValues(alpha: .15),
        trackHeight: st.trackHeight,
        thumbShape: RoundSliderThumbShape(
            enabledThumbRadius: st.trackHeight >= 8 ? 13 : 10,
            elevation: elevation),
        valueIndicatorColor: accent ?? primary,
        valueIndicatorTextStyle:
            TextStyle(color: readableOn(accent ?? primary)),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: accent ?? primary,
        linearTrackColor: tint(0.16),
        circularTrackColor: tint(0.16),
        linearMinHeight: st.progressHeight,
        borderRadius:
            BorderRadius.circular(cardRadius == 0 ? 0 : 999),
      ),
      listTileTheme: ListTileThemeData(
        tileColor: st.id == 'bento' ? surfaceColor : null,
        textColor: onSurface,
        selectedTileColor: primaryContainer,
        selectedColor: containerSelectedLabel,
        iconColor: primary,
        shape: shape(cardRadius),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        titleTextStyle: TextStyle(color: onSurface, fontSize: 16),
        subtitleTextStyle: TextStyle(color: onSurfaceVariant, fontSize: 14),
        leadingAndTrailingTextStyle: TextStyle(color: onSurfaceVariant),
      ),
      expansionTileTheme: ExpansionTileThemeData(
        shape: shape(cardRadius),
        collapsedShape: shape(cardRadius),
        backgroundColor: surfaceColor,
        collapsedBackgroundColor: surfaceColor,
        textColor: onSurface,
        collapsedTextColor: onSurface,
        iconColor: primary,
        collapsedIconColor: onSurfaceVariant,
      ),
      dialogTheme: DialogThemeData(
        elevation: elevation + 8,
        backgroundColor: dialogColor,
        surfaceTintColor: Colors.transparent,
        shape: shape(cardRadius + 4),
        titleTextStyle: TextStyle(
            color: dialogText, fontSize: 20, fontWeight: labelWeight),
        contentTextStyle: TextStyle(color: dialogText, fontSize: 15),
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
        indicatorColor: primaryContainer,
        indicatorShape: shape(buttonRadius >= 999 ? 999 : inputRadius),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            color: s.contains(WidgetState.selected)
                ? containerSelectedLabel
                : onSurfaceVariant)),
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontWeight: labelWeight, fontSize: 12,
            color: s.contains(WidgetState.selected)
                ? onSurface
                : onSurfaceVariant)),
      ),
      tabBarTheme: TabBarThemeData(
        indicator: BoxDecoration(
          color: primaryContainer,
          borderRadius: BorderRadius.circular(buttonRadius),
          border: borderWidth > 0
              ? Border.all(color: borderColor, width: borderWidth)
              : null,
        ),
        labelColor: containerSelectedLabel,
        unselectedLabelColor: onSurfaceVariant,
        labelStyle: TextStyle(fontWeight: labelWeight),
        unselectedLabelStyle: TextStyle(fontWeight: labelWeight),
        dividerColor: borderWidth > 0 ? borderColor : scheme.outlineVariant,
      ),
      popupMenuTheme: PopupMenuThemeData(
        elevation: elevation + 6,
        color: dialogColor,
        surfaceTintColor: Colors.transparent,
        shape: shape(cardRadius),
        labelTextStyle: WidgetStateProperty.all(TextStyle(color: dialogText)),
        iconColor: dialogText,
      ),
      dropdownMenuTheme: DropdownMenuThemeData(
        textStyle: TextStyle(color: inputText),
        inputDecorationTheme: InputDecorationTheme(
          filled: true, fillColor: inputFill,
          labelStyle: TextStyle(color: inputHint),
          hintStyle: TextStyle(color: inputHint),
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
      menuButtonTheme: MenuButtonThemeData(
        style: ButtonStyle(
          foregroundColor: WidgetStateProperty.all(dialogText),
          iconColor: WidgetStateProperty.all(dialogText),
          textStyle: WidgetStateProperty.all(TextStyle(color: dialogText)),
        ),
      ),
      badgeTheme: BadgeThemeData(
        backgroundColor: accent ?? primary,
        textColor: readableOn(accent ?? primary),
        textStyle: TextStyle(fontWeight: labelWeight, fontSize: 11),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: hard.withValues(alpha: .92),
          borderRadius:
              BorderRadius.circular(cardRadius == 0 ? 0 : 8),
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
        thumbColor: WidgetStateProperty.all(primary.withValues(alpha: .55)),
        radius: Radius.circular(cardRadius == 0 ? 0 : 999),
        thickness: WidgetStateProperty.all(st.id == 'retro_os' ? 10 : 5),
      ),
      bottomAppBarTheme: BottomAppBarThemeData(
        elevation: elevation,
        color: raisedColor,
        surfaceTintColor: Colors.transparent,
        shadowColor: borderWidth > 0 ? borderColor : null,
      ),
    );
  }

  static ThemeData light(
          [ThemePreset? preset, FontChoice? font, UiStyle? style]) =>
      _theme(preset ?? presets.first, Brightness.light,
          font ?? AppFonts.byId(null), style);
  static ThemeData dark(
          [ThemePreset? preset, FontChoice? font, UiStyle? style]) =>
      _theme(preset ?? presets.first, Brightness.dark,
          font ?? AppFonts.byId(null), style);

  /// Gradient stops behind the app for gradient styles. Stops are
  /// container tints (never saturated primary), so body text keeps
  /// AA contrast over every stop — verified by tests.
  static List<Color> _gradientColors(
      ThemePreset preset, Brightness brightness, UiStyle style) {
    if (!style.gradientBackground) return const [];
    final dark = preset.forceDark || style.forceDark ||
        brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
        seedColor: preset.seed,
        brightness: dark ? Brightness.dark : Brightness.light);
    final bg = dark
        ? (preset.darkBackground ?? scheme.surface)
        : (preset.lightBackground ?? scheme.surface);
    Color wash(Color c, double t) => Color.lerp(bg, c, t)!;
    return switch (style.gradientMode) {
      UiGradientMode.aurora => [
          wash(scheme.primary, dark ? .38 : .30),
          wash(scheme.secondary, dark ? .34 : .26),
          wash(scheme.tertiary, dark ? .38 : .30),
          bg,
        ],
      UiGradientMode.clay => [
          wash(scheme.primary, dark ? .26 : .20),
          bg,
          wash(scheme.tertiary, dark ? .26 : .20),
        ],
      UiGradientMode.glass || UiGradientMode.spatial => [
          wash(scheme.primary, dark ? .34 : .24),
          bg,
          wash(scheme.tertiary, dark ? .30 : .20),
        ],
      UiGradientMode.none => const [],
    };
  }

  static BoxDecoration? backgroundDecoration(
      ThemePreset preset, Brightness brightness, UiStyle style) {
    final colors = _gradientColors(preset, brightness, style);
    if (colors.isEmpty) return null;
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
    );
  }
}
