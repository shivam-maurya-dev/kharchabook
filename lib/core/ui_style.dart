import 'package:flutter/material.dart';

/// One of the 14 UI styles (reel list). A style only changes how the
/// app looks — surfaces, cards, buttons, inputs, app bar, background,
/// shadows, borders and corner radius — through ThemeData. It never
/// touches logic, methods, flow or animations, and it combines with
/// the 20 colour themes and 20 fonts: theme gives the colour, font
/// gives the text, style gives the shape/surface character.
///
/// Null fields mean "keep whatever the colour theme preset says", so
/// the default Material style preserves the pre-v2.16 look exactly.
class UiStyle {
  final String id;
  final String name;
  final String tagline;

  final double? cardRadius;
  final double? cardElevation;
  final double? cardBorderWidth;

  /// Border painted in near-black instead of the outline colour
  /// (Brutalist / Neubrutalism / Retro OS hard outlines).
  final bool hardBorder;

  final double? buttonRadius;
  final double? inputRadius;
  final bool? coloredAppBar;
  final bool? filledInputs;
  final VisualDensity? density;

  /// Style is dark by design in both light and dark mode.
  final bool forceDark;

  /// Colour scheme desaturated to greys (Minimal mono / Brutalist).
  final bool mono;

  /// Cards the same colour as the background, separated only by
  /// soft shadow (Neumorphism).
  final bool sameSurfaceCards;

  /// Card colour made translucent so the background shows through
  /// (Glass morphism / Spatial UI).
  final double? cardAlpha;

  /// Gradient painted behind the whole app (Aurora / Glass / Spatial
  /// / Clay). Colours derive from the active colour theme.
  final bool gradientBackground;

  /// Fixed background override (light / dark), e.g. Retro OS grey.
  final Color? lightBackground;
  final Color? darkBackground;

  const UiStyle({
    required this.id,
    required this.name,
    required this.tagline,
    this.cardRadius,
    this.cardElevation,
    this.cardBorderWidth,
    this.hardBorder = false,
    this.buttonRadius,
    this.inputRadius,
    this.coloredAppBar,
    this.filledInputs,
    this.density,
    this.forceDark = false,
    this.mono = false,
    this.sameSurfaceCards = false,
    this.cardAlpha,
    this.gradientBackground = false,
    this.lightBackground,
    this.darkBackground,
  });

  static const styles = <UiStyle>[
    UiStyle(
      id: 'flat', name: 'Flat', tagline: 'Clean, no shadows, solid colours',
      cardRadius: 10, cardElevation: 0, cardBorderWidth: 0,
      buttonRadius: 8, inputRadius: 8, filledInputs: true,
    ),
    UiStyle(
      id: 'material', name: 'Material',
      tagline: 'The classic KharchaBook look',
    ),
    UiStyle(
      id: 'neumorphism', name: 'Neumorphism',
      tagline: 'Soft raised surfaces, gentle shadows',
      cardRadius: 24, cardElevation: 3, cardBorderWidth: 0,
      buttonRadius: 18, inputRadius: 18, filledInputs: true,
      sameSurfaceCards: true,
    ),
    UiStyle(
      id: 'glass', name: 'Glass morphism',
      tagline: 'Frosted translucent panels over colour',
      cardRadius: 24, cardElevation: 0, cardBorderWidth: 1,
      buttonRadius: 999, inputRadius: 18, filledInputs: true,
      cardAlpha: 0.55, gradientBackground: true,
    ),
    UiStyle(
      id: 'clay', name: 'Clay morphism',
      tagline: 'Puffy rounded shapes, pastel feel',
      cardRadius: 32, cardElevation: 4, cardBorderWidth: 0,
      buttonRadius: 999, inputRadius: 24, filledInputs: true,
      gradientBackground: true,
    ),
    UiStyle(
      id: 'skeuomorphism', name: 'Skeuomorphism',
      tagline: 'Real-world depth, bevels and texture feel',
      cardRadius: 12, cardElevation: 5, cardBorderWidth: 1,
      buttonRadius: 10, inputRadius: 8, coloredAppBar: true,
    ),
    UiStyle(
      id: 'brutalist', name: 'Brutalist UI',
      tagline: 'Raw, square, black outlines, no decoration',
      cardRadius: 0, cardElevation: 0, cardBorderWidth: 2,
      hardBorder: true, buttonRadius: 0, inputRadius: 0,
      filledInputs: false, mono: true,
      density: VisualDensity.compact,
    ),
    UiStyle(
      id: 'bento', name: 'Bento grid',
      tagline: 'Neat boxed tiles with clear gaps',
      cardRadius: 20, cardElevation: 0, cardBorderWidth: 1,
      buttonRadius: 14, inputRadius: 14, filledInputs: true,
    ),
    UiStyle(
      id: 'dark_mode', name: 'Dark mode',
      tagline: 'Always dark, easy on the eyes',
      forceDark: true,
    ),
    UiStyle(
      id: 'minimal_mono', name: 'Minimal mono',
      tagline: 'Black, white and greys only',
      cardRadius: 8, cardElevation: 0, cardBorderWidth: 1,
      buttonRadius: 8, inputRadius: 8, mono: true,
      density: VisualDensity.compact,
    ),
    UiStyle(
      id: 'retro_os', name: 'Retro OS',
      tagline: 'Old computer windows, grey and square',
      cardRadius: 2, cardElevation: 2, cardBorderWidth: 2,
      hardBorder: true, buttonRadius: 2, inputRadius: 2,
      filledInputs: false, coloredAppBar: true,
      density: VisualDensity.compact,
      lightBackground: Color(0xFFC0C0C0), darkBackground: Color(0xFF2B2B2B),
    ),
    UiStyle(
      id: 'neubrutalism', name: 'Neubrutalism',
      tagline: 'Bold colours, thick black borders, hard shadows',
      cardRadius: 6, cardElevation: 4, cardBorderWidth: 2.5,
      hardBorder: true, buttonRadius: 6, inputRadius: 6,
      filledInputs: true,
    ),
    UiStyle(
      id: 'aurora', name: 'Aurora gradient UI',
      tagline: 'Flowing colour gradient behind everything',
      cardRadius: 24, cardElevation: 0, cardBorderWidth: 1,
      buttonRadius: 999, inputRadius: 18, filledInputs: true,
      cardAlpha: 0.82, gradientBackground: true,
    ),
    UiStyle(
      id: 'spatial', name: 'Spatial UI',
      tagline: 'Floating dark glass, depth and space',
      cardRadius: 28, cardElevation: 0, cardBorderWidth: 1,
      buttonRadius: 999, inputRadius: 20, filledInputs: true,
      forceDark: true, cardAlpha: 0.6, gradientBackground: true,
    ),
  ];

  static UiStyle byId(String? id) => styles.firstWhere((s) => s.id == id,
      orElse: () => styles[1]); // material = original look
}

/// How a style casts its shadow. Material elevation alone cannot
/// express most of these (hard offset, dual soft, bevel, inner clay),
/// so custom surfaces (tab bar, toast, drawer, speed-dial labels,
/// swipe actions, mic, confirm dialog) read them from [UiStyleTheme]
/// while stock widgets get the closest ThemeData equivalent.
enum UiShadowKind {
  none, // Flat / Brutalist / Minimal mono
  material, // Material / Dark mode / Bento
  dualSoft, // Neumorphism: light top-left + dark bottom-right
  glass, // Glass / Aurora: soft coloured glow under translucent panel
  clayInner, // Clay: puffy, lit from inside (gradient + soft drop)
  bevel, // Skeuomorphism: glossy gradient + deep drop
  hardOffset, // Neubrutalism: solid black offset, no blur
  retroBevel, // Retro OS: white/black bevel edges
  floating, // Spatial: deep soft shadow, panel floats
}

/// Resolved per-style component character, built by AppTheme from the
/// active colour theme and carried as a ThemeExtension so every
/// custom widget transforms with the style, not just stock widgets.
class UiStyleTheme extends ThemeExtension<UiStyleTheme> {
  final String id;
  final double cardRadius;
  final double buttonRadius;
  final double inputRadius;
  final double borderWidth;
  final Color borderColor;
  final Color surfaceColor;
  final Color raisedColor;
  final UiShadowKind shadowKind;
  final double blurSigma;
  final Gradient? surfaceGradient;
  final Gradient? buttonGradient;

  const UiStyleTheme({
    required this.id,
    required this.cardRadius,
    required this.buttonRadius,
    required this.inputRadius,
    required this.borderWidth,
    required this.borderColor,
    required this.surfaceColor,
    required this.raisedColor,
    required this.shadowKind,
    this.blurSigma = 0,
    this.surfaceGradient,
    this.buttonGradient,
  });

  static UiStyleTheme of(BuildContext context) =>
      Theme.of(context).extension<UiStyleTheme>() ??
      const UiStyleTheme(
        id: 'material', cardRadius: 16, buttonRadius: 12, inputRadius: 12,
        borderWidth: 0, borderColor: Colors.transparent,
        surfaceColor: Colors.white, raisedColor: Colors.white,
        shadowKind: UiShadowKind.material,
      );

  bool get isGlassLike => blurSigma > 0;

  List<BoxShadow> shadows(ColorScheme scheme, {bool strong = false}) {
    final dark = scheme.brightness == Brightness.dark;
    return switch (shadowKind) {
      UiShadowKind.none => const [],
      UiShadowKind.material => [
          BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .4 : .16),
              blurRadius: strong ? 18 : 10,
              offset: Offset(0, strong ? 8 : 4)),
        ],
      UiShadowKind.dualSoft => [
          BoxShadow(
              color: Colors.white.withValues(alpha: dark ? .08 : .9),
              blurRadius: 12,
              offset: const Offset(-6, -6)),
          BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .55 : .22),
              blurRadius: 12,
              offset: const Offset(6, 6)),
        ],
      UiShadowKind.glass => [
          BoxShadow(
              color: scheme.primary.withValues(alpha: .28),
              blurRadius: 26,
              offset: const Offset(0, 10)),
        ],
      UiShadowKind.clayInner => [
          BoxShadow(
              color: scheme.primary.withValues(alpha: .32),
              blurRadius: 18,
              offset: const Offset(0, 10)),
          BoxShadow(
              color: Colors.white.withValues(alpha: dark ? .06 : .55),
              blurRadius: 8,
              offset: const Offset(-4, -4)),
        ],
      UiShadowKind.bevel => [
          BoxShadow(
              color: Colors.black.withValues(alpha: dark ? .6 : .35),
              blurRadius: 14,
              offset: const Offset(0, 7)),
        ],
      UiShadowKind.hardOffset => [
          BoxShadow(
              color: dark ? Colors.white : Colors.black,
              offset: Offset(strong ? 6 : 4, strong ? 6 : 4)),
        ],
      UiShadowKind.retroBevel => const [
          BoxShadow(color: Colors.white, offset: Offset(-1.5, -1.5)),
          BoxShadow(color: Color(0xFF404040), offset: Offset(1.5, 1.5)),
        ],
      UiShadowKind.floating => [
          BoxShadow(
              color: Colors.black.withValues(alpha: .5),
              blurRadius: 34,
              offset: const Offset(0, 16)),
          BoxShadow(
              color: scheme.primary.withValues(alpha: .25),
              blurRadius: 24,
              offset: const Offset(0, 6)),
        ],
    };
  }

  /// Full surface decoration in this style: colour/gradient, border
  /// and the style's own shadow. [selected] paints the accent border.
  BoxDecoration decoration(ColorScheme scheme,
      {Color? color, double? radius, bool selected = false, bool strong = false}) {
    final r = radius ?? cardRadius;
    return BoxDecoration(
      color: surfaceGradient == null ? (color ?? surfaceColor) : null,
      gradient: surfaceGradient,
      borderRadius: BorderRadius.circular(r),
      border: (borderWidth > 0 || selected)
          ? Border.all(
              color: selected ? scheme.primary : borderColor,
              width: selected && borderWidth < 2 ? 2 : borderWidth)
          : null,
      boxShadow: shadows(scheme, strong: strong),
    );
  }

  @override
  UiStyleTheme copyWith({String? id}) => UiStyleTheme(
        id: id ?? this.id,
        cardRadius: cardRadius, buttonRadius: buttonRadius,
        inputRadius: inputRadius, borderWidth: borderWidth,
        borderColor: borderColor, surfaceColor: surfaceColor,
        raisedColor: raisedColor, shadowKind: shadowKind,
        blurSigma: blurSigma, surfaceGradient: surfaceGradient,
        buttonGradient: buttonGradient,
      );

  @override
  UiStyleTheme lerp(ThemeExtension<UiStyleTheme>? other, double t) =>
      t < .5 ? this : (other as UiStyleTheme? ?? this);
}

/// Lets any screen restart the app root (used after picking a UI
/// style): the MaterialApp is recreated with the new style applied.
class AppRestart extends InheritedWidget {
  final VoidCallback restart;
  const AppRestart({super.key, required this.restart, required super.child});

  static VoidCallback? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppRestart>()?.restart;

  @override
  bool updateShouldNotify(AppRestart old) => restart != old.restart;
}
