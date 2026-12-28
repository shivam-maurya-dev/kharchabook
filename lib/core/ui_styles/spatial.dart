import '../ui_style_tokens.dart';

/// Spatial UI — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Spatial UI looks; no other style can
/// override it, and it overrides no other style.
const spatialStyle = UiStyle(
  id: 'spatial', name: 'Spatial UI', tagline: 'Floating dark glass, depth and space',
  usePreset: false,
  cardRadius: 28, buttonRadius: 999, inputRadius: 20,
  borderWidth: 1.2, hardBorder: false, elevation: 0,
  shadowKind: UiShadowKind.floating, blurSigma: 18,
  density: UiDensity.standard, forceDark: true, mono: false,
  gradientMode: UiGradientMode.spatial, cardAlpha: 0.86,
  sameSurfaceCards: false, coloredAppBar: false,
  filledInputs: true, labelWeight: 600, letterSpacing: 0,
  buttonPadH: 20, buttonPadV: 14,
  surfaceMode: UiSurfaceMode.translucent, buttonMode: UiButtonMode.translucentPrimary,
  inputMode: UiInputMode.translucent, dialogMode: UiDialogMode.translucent,
  trackHeight: 4, progressHeight: 6, checkboxRadius: 7,
  lightBackground: null,
  darkBackground: null,
);
