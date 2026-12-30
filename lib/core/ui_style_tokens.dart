import 'package:flutter/material.dart';

/// Complete design tokens for ONE UI style (v2.18).
///
/// Every style lives in its own file under `ui_styles/` — like a
/// separate CSS file per style — and every field here is required
/// and non-nullable. There is no shared/partial definition and no
/// "null means inherit from somewhere else": the chosen style's file
/// is the whole truth for how that style looks, so styles cannot
/// conflict with or override each other. AppTheme only *applies*
/// these tokens; it contains no per-style branching of its own.
///
/// The single exception is [usePreset] (the Default style): it
/// restores the original pre-UI-styles look, where shape came from
/// the chosen colour theme preset.
class UiStyle {
  final String id;
  final String name;
  final String tagline;

  /// Default only: shape/surface come from the colour theme preset,
  /// exactly as the app looked before UI styles existed.
  final bool usePreset;

  final double cardRadius;
  final double buttonRadius;
  final double inputRadius;
  final double borderWidth;
  final bool hardBorder;
  final double elevation;
  final UiShadowKind shadowKind;
  final double blurSigma;
  final UiDensity density;
  final bool forceDark;
  final bool mono;
  final UiGradientMode gradientMode;

  /// Card opacity over the background (1 = solid). Glass-like styles
  /// stay >= 0.82 so text on cards always stays readable.
  final double cardAlpha;
  final bool sameSurfaceCards;
  final bool coloredAppBar;
  final bool filledInputs;
  final int labelWeight;
  final double letterSpacing;
  final double buttonPadH;
  final double buttonPadV;
  final UiSurfaceMode surfaceMode;
  final UiButtonMode buttonMode;
  final UiInputMode inputMode;
  final UiDialogMode dialogMode;
  final double trackHeight;
  final double progressHeight;
  final double checkboxRadius;
  final Color? lightBackground;
  final Color? darkBackground;

  /// Optional fixed accent for a style whose identity is a
  /// specific accent colour (Soft UI orange). It is used ONLY for
  /// small accent states (filled button, toggle, slider, progress,
  /// selected chip) — never as the scheme seed, so it can never
  /// tint surfaces or be contrast-darkened into brown. Null = the
  /// chosen colour theme's seed drives the scheme, as before.
  final Color? accentColor;

  /// True = the colour scheme is neutral (white/grey in light,
  /// soft dark grey in dark) no matter which colour theme the
  /// user picked: the theme seed must not tint this style's
  /// surfaces at all (Soft UI stays white like its reel).
  final bool neutralScheme;

  /// Optional fixed card/surface colours (Soft UI white cards on
  /// an off-white background). Null = surfaceMode decides.
  final Color? lightSurface;
  final Color? darkSurface;

  const UiStyle({
    required this.id,
    required this.name,
    required this.tagline,
    required this.usePreset,
    required this.cardRadius,
    required this.buttonRadius,
    required this.inputRadius,
    required this.borderWidth,
    required this.hardBorder,
    required this.elevation,
    required this.shadowKind,
    required this.blurSigma,
    required this.density,
    required this.forceDark,
    required this.mono,
    required this.gradientMode,
    required this.cardAlpha,
    required this.sameSurfaceCards,
    required this.coloredAppBar,
    required this.filledInputs,
    required this.labelWeight,
    required this.letterSpacing,
    required this.buttonPadH,
    required this.buttonPadV,
    required this.surfaceMode,
    required this.buttonMode,
    required this.inputMode,
    required this.dialogMode,
    required this.trackHeight,
    required this.progressHeight,
    required this.checkboxRadius,
    required this.lightBackground,
    required this.darkBackground,
    this.accentColor,
    this.neutralScheme = false,
    this.lightSurface,
    this.darkSurface,
  });

  bool get gradientBackground => gradientMode != UiGradientMode.none;
  FontWeight get fontWeight => FontWeight.values[(labelWeight ~/ 100) - 1];
  VisualDensity get visualDensity => switch (density) {
        UiDensity.compact => VisualDensity.compact,
        UiDensity.comfortable => VisualDensity.comfortable,
        UiDensity.standard => VisualDensity.standard,
      };
}

enum UiDensity { compact, standard, comfortable }

enum UiGradientMode { none, glass, clay, aurora, spatial }

enum UiSurfaceMode { preset, container, sameBg, translucent, retro, mono }

enum UiButtonMode { primary, surfaceRaised, retro, hard, translucentPrimary }

enum UiInputMode { container, sameBg, white, translucent, pastel, inset }

enum UiDialogMode { surface, translucent, retro, sameBg }

/// How a style casts its shadow. Material elevation alone cannot
/// express most of these (hard offset, dual soft, bevel, inner clay),
/// so custom surfaces read them from UiStyleTheme while stock
/// widgets get the closest ThemeData equivalent.
enum UiShadowKind {
  none,
  material,
  dualSoft,
  glass,
  clayInner,
  bevel,
  hardOffset,
  retroBevel,
  floating,
  softUi,
}
