import '../ui_style_tokens.dart';

/// Clay morphism — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Clay morphism looks; no other style can
/// override it, and it overrides no other style.
const clayStyle = UiStyle(
  id: 'clay', name: 'Clay morphism', tagline: 'Puffy rounded shapes, pastel feel',
  usePreset: false,
  cardRadius: 32, buttonRadius: 999, inputRadius: 24,
  borderWidth: 0, hardBorder: false, elevation: 6,
  shadowKind: UiShadowKind.clayInner, blurSigma: 0,
  density: UiDensity.standard, forceDark: false, mono: false,
  gradientMode: UiGradientMode.clay, cardAlpha: 1,
  sameSurfaceCards: false, coloredAppBar: false,
  filledInputs: true, labelWeight: 700, letterSpacing: 0,
  buttonPadH: 24, buttonPadV: 17,
  surfaceMode: UiSurfaceMode.container, buttonMode: UiButtonMode.primary,
  inputMode: UiInputMode.pastel, dialogMode: UiDialogMode.surface,
  trackHeight: 8, progressHeight: 9, checkboxRadius: 7,
  lightBackground: null,
  darkBackground: null,
);
