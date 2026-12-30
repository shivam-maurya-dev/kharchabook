import 'package:flutter/material.dart';
import 'ui_style_tokens.dart';
import 'ui_styles/aurora.dart';
import 'ui_styles/bento.dart';
import 'ui_styles/brutalist.dart';
import 'ui_styles/clay.dart';
import 'ui_styles/dark_mode.dart';
import 'ui_styles/default.dart';
import 'ui_styles/flat.dart';
import 'ui_styles/glass.dart';
import 'ui_styles/material.dart';
import 'ui_styles/minimal_mono.dart';
import 'ui_styles/neubrutalism.dart';
import 'ui_styles/neumorphism.dart';
import 'ui_styles/retro_os.dart';
import 'ui_styles/skeuomorphism.dart';
import 'ui_styles/soft_ui.dart';
import 'ui_styles/spatial.dart';

export 'ui_style_tokens.dart';

/// The 16 UI style options: Default (original look) first, then the
/// 14 reel styles plus Soft UI. Each style's complete tokens live in its own
/// file under `ui_styles/`; only the chosen one is ever applied.
class UiStyles {
  static const all = <UiStyle>[
    defaultStyle,
    flatStyle,
    materialStyle,
    neumorphismStyle,
    glassStyle,
    clayStyle,
    skeuomorphismStyle,
    brutalistStyle,
    bentoStyle,
    darkModeStyle,
    minimalMonoStyle,
    retroOsStyle,
    neubrutalismStyle,
    auroraStyle,
    spatialStyle,
    softUiStyle,
  ];

  /// Unknown / missing id falls back to Default (original look).
  static UiStyle byId(String? id) =>
      all.firstWhere((s) => s.id == id, orElse: () => defaultStyle);
}

/// Resolved per-style component character, built by AppTheme from the
/// chosen style's tokens + colour theme, carried as a ThemeExtension
/// so custom widgets transform with the style too. Colours here are
/// already contrast-checked by AppTheme.
class UiStyleTheme extends ThemeExtension<UiStyleTheme> {
  final String id;
  final double cardRadius;
  final double buttonRadius;
  final double inputRadius;
  final double borderWidth;
  final Color borderColor;
  final Color surfaceColor;
  final Color raisedColor;

  /// Readable text colour on [surfaceColor] / background.
  final Color onSurfaceColor;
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
    required this.onSurfaceColor,
    required this.shadowKind,
    this.blurSigma = 0,
    this.surfaceGradient,
    this.buttonGradient,
  });

  static UiStyleTheme of(BuildContext context) =>
      Theme.of(context).extension<UiStyleTheme>() ??
      const UiStyleTheme(
        id: 'default', cardRadius: 14, buttonRadius: 12, inputRadius: 12,
        borderWidth: 0, borderColor: Colors.transparent,
        surfaceColor: Colors.white, raisedColor: Colors.white,
        onSurfaceColor: Colors.black,
        shadowKind: UiShadowKind.material,
      );

  bool get isGlassLike => blurSigma > 0;

  /// Default style: custom widgets must render exactly as they did
  /// before UI styles existed (v2.15 look), not through the style
  /// decoration engine.
  bool get isOriginal => id == 'default';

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
      UiShadowKind.softUi => [
          // Extruded Soft UI: bright highlight top-left, blue-grey
          // shadow bottom-right, on the same-colour surface.
          BoxShadow(
              color: Colors.white.withValues(alpha: dark ? .10 : .95),
              blurRadius: strong ? 20 : 16,
              offset: Offset(strong ? -9 : -7, strong ? -9 : -7)),
          BoxShadow(
              color: (dark
                      ? Colors.black
                      : const Color(0xFFA3B1C6))
                  .withValues(alpha: dark ? .65 : .60),
              blurRadius: strong ? 20 : 16,
              offset: Offset(strong ? 9 : 7, strong ? 9 : 7)),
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
        raisedColor: raisedColor, onSurfaceColor: onSurfaceColor,
        shadowKind: shadowKind, blurSigma: blurSigma,
        surfaceGradient: surfaceGradient, buttonGradient: buttonGradient,
      );

  @override
  UiStyleTheme lerp(ThemeExtension<UiStyleTheme>? other, double t) =>
      t < .5 ? this : (other as UiStyleTheme? ?? this);
}

/// Lets any screen restart the app (used after picking a UI
/// style): on Android the process actually closes and relaunches
/// to Home; the app root is only recreated as a fallback.
class AppRestart extends InheritedWidget {
  final Future<void> Function() restart;
  const AppRestart({super.key, required this.restart, required super.child});

  static Future<void> Function()? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppRestart>()?.restart;

  @override
  bool updateShouldNotify(AppRestart old) => restart != old.restart;
}
