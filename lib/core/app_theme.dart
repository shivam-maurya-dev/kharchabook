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
    final effective =
        (preset.forceDark || st.forceDark) ? Brightness.dark : brightness;
    var scheme = ColorScheme.fromSeed(
        seedColor: st.mono ? const Color(0xFF616161) : preset.seed,
        brightness: effective);
    if (st.mono) {
      // True black/white/grey: strip the seed tint from accents too.
      final dark = effective == Brightness.dark;
      scheme = scheme.copyWith(
        primary: dark ? const Color(0xFFE0E0E0) : const Color(0xFF212121),
        onPrimary: dark ? const Color(0xFF212121) : Colors.white,
        secondary: dark ? const Color(0xFFBDBDBD) : const Color(0xFF424242),
        tertiary: dark ? const Color(0xFF9E9E9E) : const Color(0xFF616161),
        primaryContainer:
            dark ? const Color(0xFF424242) : const Color(0xFFE0E0E0),
        onPrimaryContainer:
            dark ? Colors.white : const Color(0xFF212121),
      );
    }
    var background = effective == Brightness.dark
        ? (st.darkBackground ?? preset.darkBackground)
        : (st.lightBackground ?? preset.lightBackground);
    var cardColor =
        effective == Brightness.dark ? preset.darkCard : preset.lightCard;
    // Style shape/surface overrides; null keeps the colour theme's.
    final cardRadius = st.cardRadius ?? preset.cardRadius;
    final cardElevation = st.cardElevation ?? preset.cardElevation;
    final cardBorderWidth = st.cardBorderWidth ?? preset.cardBorderWidth;
    final buttonRadius = st.buttonRadius ?? preset.buttonRadius;
    final inputRadius = st.inputRadius ?? preset.inputRadius;
    final coloredAppBar = st.coloredAppBar ?? preset.coloredAppBar;
    final filledInputs = st.filledInputs ?? preset.filledInputs;
    if (st.sameSurfaceCards) {
      background ??= scheme.surface;
      cardColor = background;
    }
    if (st.cardAlpha != null) {
      cardColor = (cardColor ?? scheme.surfaceContainerLow)
          .withValues(alpha: st.cardAlpha!);
    }
    if (background != null) {
      scheme = scheme.copyWith(surface: background);
    }
    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(cardRadius),
      side: cardBorderWidth > 0
          ? BorderSide(
              color: st.hardBorder
                  ? (effective == Brightness.dark
                      ? Colors.white
                      : Colors.black)
                  : (preset.forceDark
                      ? scheme.primary.withValues(alpha: 0.45)
                      : scheme.outlineVariant),
              width: cardBorderWidth)
          : BorderSide.none,
    );
    final buttonShape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(buttonRadius));
    final base = ThemeData(
      useMaterial3: true,
      brightness: effective,
      colorScheme: scheme,
      visualDensity: st.density ?? preset.density,
    );
    return base.copyWith(
      scaffoldBackgroundColor:
          st.gradientBackground ? Colors.transparent : (background ?? scheme.surface),
      cardTheme: CardThemeData(
        elevation: cardElevation,
        color: cardColor,
        shape: cardShape,
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      ),
      appBarTheme: AppBarTheme(
        elevation: coloredAppBar ? 0 : 0,
        backgroundColor:
            coloredAppBar ? scheme.primary : (background ?? scheme.surface),
        foregroundColor:
            coloredAppBar ? scheme.onPrimary : scheme.onSurface,
        centerTitle: false,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: buttonShape,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          shape: buttonShape,
          elevation: cardElevation,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: buttonShape,
          side: BorderSide(
              color: scheme.primary,
              width: cardBorderWidth > 0 ? 1.5 : 1),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(shape: buttonShape),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: filledInputs,
        fillColor: filledInputs
            ? scheme.surfaceContainerHighest.withValues(alpha: 0.55)
            : null,
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(inputRadius)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: scheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(inputRadius),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(buttonRadius >= 999 ? 999 : inputRadius)),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
                buttonRadius >= 999 ? 999 : cardRadius)),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardColor ?? scheme.surfaceContainer,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(
                buttonRadius >= 999 ? 999 : inputRadius)),
      ),
      listTileTheme: ListTileThemeData(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(cardRadius)),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(cardRadius + 4)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
              top: Radius.circular(cardRadius + 8)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: cardBorderWidth > 0 ? 1 : 0.6,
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
    return BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: dark
            ? [
                scheme.primary.withValues(alpha: 0.55),
                scheme.surface,
                scheme.tertiary.withValues(alpha: 0.45),
              ]
            : [
                scheme.primaryContainer,
                scheme.surface,
                scheme.tertiaryContainer,
              ],
        stops: const [0, 0.55, 1],
      ),
    );
  }
}
