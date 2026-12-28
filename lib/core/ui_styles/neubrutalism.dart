import '../ui_style_tokens.dart';

/// Neubrutalism — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Neubrutalism looks; no other style can
/// override it, and it overrides no other style.
const neubrutalismStyle = UiStyle(
  id: 'neubrutalism', name: 'Neubrutalism', tagline: 'Bold colours, thick black borders, hard shadows',
  usePreset: false,
  cardRadius: 6, buttonRadius: 6, inputRadius: 6,
  borderWidth: 2.5, hardBorder: true, elevation: 0,
  shadowKind: UiShadowKind.hardOffset, blurSigma: 0,
  density: UiDensity.standard, forceDark: false, mono: false,
  gradientMode: UiGradientMode.none, cardAlpha: 1,
  sameSurfaceCards: false, coloredAppBar: false,
  filledInputs: true, labelWeight: 800, letterSpacing: 0,
  buttonPadH: 20, buttonPadV: 14,
  surfaceMode: UiSurfaceMode.container, buttonMode: UiButtonMode.primary,
  inputMode: UiInputMode.white, dialogMode: UiDialogMode.surface,
  trackHeight: 4, progressHeight: 6, checkboxRadius: 2,
  lightBackground: null,
  darkBackground: null,
);
