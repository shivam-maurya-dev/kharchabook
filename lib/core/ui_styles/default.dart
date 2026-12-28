import '../ui_style_tokens.dart';

/// Default — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Default looks; no other style can
/// override it, and it overrides no other style.
const defaultStyle = UiStyle(
  id: 'default', name: 'Default', tagline: 'Original KharchaBook look',
  usePreset: true,
  cardRadius: 14, buttonRadius: 12, inputRadius: 12,
  borderWidth: 0, hardBorder: false, elevation: 0,
  shadowKind: UiShadowKind.material, blurSigma: 0,
  density: UiDensity.standard, forceDark: false, mono: false,
  gradientMode: UiGradientMode.none, cardAlpha: 1,
  sameSurfaceCards: false, coloredAppBar: false,
  filledInputs: false, labelWeight: 600, letterSpacing: 0,
  buttonPadH: 20, buttonPadV: 14,
  surfaceMode: UiSurfaceMode.preset, buttonMode: UiButtonMode.primary,
  inputMode: UiInputMode.container, dialogMode: UiDialogMode.surface,
  trackHeight: 4, progressHeight: 6, checkboxRadius: 4,
  lightBackground: null,
  darkBackground: null,
);
