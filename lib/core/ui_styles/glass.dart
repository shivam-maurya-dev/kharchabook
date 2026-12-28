import '../ui_style_tokens.dart';

/// Glass morphism — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Glass morphism looks; no other style can
/// override it, and it overrides no other style.
const glassStyle = UiStyle(
  id: 'glass', name: 'Glass morphism', tagline: 'Frosted translucent panels over colour',
  usePreset: false,
  cardRadius: 24, buttonRadius: 999, inputRadius: 18,
  borderWidth: 1.2, hardBorder: false, elevation: 0,
  shadowKind: UiShadowKind.glass, blurSigma: 18,
  density: UiDensity.standard, forceDark: false, mono: false,
  gradientMode: UiGradientMode.glass, cardAlpha: 0.82,
  sameSurfaceCards: false, coloredAppBar: false,
  filledInputs: true, labelWeight: 600, letterSpacing: 0,
  buttonPadH: 20, buttonPadV: 14,
  surfaceMode: UiSurfaceMode.translucent, buttonMode: UiButtonMode.translucentPrimary,
  inputMode: UiInputMode.translucent, dialogMode: UiDialogMode.translucent,
  trackHeight: 4, progressHeight: 6, checkboxRadius: 7,
  lightBackground: null,
  darkBackground: null,
);
