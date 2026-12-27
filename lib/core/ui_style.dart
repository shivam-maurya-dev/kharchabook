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
