import '../ui_style_tokens.dart';

/// Skeuomorphism — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Skeuomorphism looks; no other style can
/// override it, and it overrides no other style.
const skeuomorphismStyle = UiStyle(
  id: 'skeuomorphism', name: 'Skeuomorphism', tagline: 'Real-world depth, bevels and texture feel',
  usePreset: false,
  cardRadius: 12, buttonRadius: 10, inputRadius: 8,
  borderWidth: 1, hardBorder: false, elevation: 6,
  shadowKind: UiShadowKind.bevel, blurSigma: 0,
  density: UiDensity.standard, forceDark: false, mono: false,
  gradientMode: UiGradientMode.none, cardAlpha: 1,
  sameSurfaceCards: false, coloredAppBar: true,
  filledInputs: false, labelWeight: 600, letterSpacing: 0,
  buttonPadH: 20, buttonPadV: 14,
  surfaceMode: UiSurfaceMode.container, buttonMode: UiButtonMode.primary,
  inputMode: UiInputMode.container, dialogMode: UiDialogMode.surface,
  trackHeight: 8, progressHeight: 9, checkboxRadius: 2,
  lightBackground: null,
  darkBackground: null,
);
