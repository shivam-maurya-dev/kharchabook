import '../ui_style_tokens.dart';

/// Dark mode — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Dark mode looks; no other style can
/// override it, and it overrides no other style.
const darkModeStyle = UiStyle(
  id: 'dark_mode', name: 'Dark mode', tagline: 'Always dark, easy on the eyes',
  usePreset: false,
  cardRadius: 16, buttonRadius: 12, inputRadius: 12,
  borderWidth: 0, hardBorder: false, elevation: 2,
  shadowKind: UiShadowKind.material, blurSigma: 0,
  density: UiDensity.standard, forceDark: true, mono: false,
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
