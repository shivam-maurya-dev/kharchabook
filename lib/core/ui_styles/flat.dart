import '../ui_style_tokens.dart';

/// Flat — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Flat looks; no other style can
/// override it, and it overrides no other style.
const flatStyle = UiStyle(
  id: 'flat', name: 'Flat', tagline: 'Clean, no shadows, solid colours',
  usePreset: false,
  cardRadius: 10, buttonRadius: 8, inputRadius: 8,
  borderWidth: 0, hardBorder: false, elevation: 0,
  shadowKind: UiShadowKind.none, blurSigma: 0,
  density: UiDensity.standard, forceDark: false, mono: false,
  gradientMode: UiGradientMode.none, cardAlpha: 1,
  sameSurfaceCards: false, coloredAppBar: false,
  filledInputs: true, labelWeight: 600, letterSpacing: 0,
  buttonPadH: 20, buttonPadV: 14,
  surfaceMode: UiSurfaceMode.container, buttonMode: UiButtonMode.primary,
  inputMode: UiInputMode.container, dialogMode: UiDialogMode.surface,
  trackHeight: 2, progressHeight: 4, checkboxRadius: 2,
  lightBackground: null,
  darkBackground: null,
);
