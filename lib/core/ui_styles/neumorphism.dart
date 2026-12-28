import '../ui_style_tokens.dart';

/// Neumorphism — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Neumorphism looks; no other style can
/// override it, and it overrides no other style.
const neumorphismStyle = UiStyle(
  id: 'neumorphism', name: 'Neumorphism', tagline: 'Soft raised surfaces, gentle shadows',
  usePreset: false,
  cardRadius: 24, buttonRadius: 18, inputRadius: 18,
  borderWidth: 0, hardBorder: false, elevation: 4,
  shadowKind: UiShadowKind.dualSoft, blurSigma: 0,
  density: UiDensity.standard, forceDark: false, mono: false,
  gradientMode: UiGradientMode.none, cardAlpha: 1,
  sameSurfaceCards: true, coloredAppBar: false,
  filledInputs: true, labelWeight: 600, letterSpacing: 0,
  buttonPadH: 20, buttonPadV: 14,
  surfaceMode: UiSurfaceMode.sameBg, buttonMode: UiButtonMode.surfaceRaised,
  inputMode: UiInputMode.sameBg, dialogMode: UiDialogMode.sameBg,
  trackHeight: 4, progressHeight: 6, checkboxRadius: 7,
  lightBackground: null,
  darkBackground: null,
);
