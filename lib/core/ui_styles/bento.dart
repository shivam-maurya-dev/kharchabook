import '../ui_style_tokens.dart';

/// Bento grid — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Bento grid looks; no other style can
/// override it, and it overrides no other style.
const bentoStyle = UiStyle(
  id: 'bento', name: 'Bento grid', tagline: 'Neat boxed tiles with clear gaps',
  usePreset: false,
  cardRadius: 20, buttonRadius: 14, inputRadius: 14,
  borderWidth: 1, hardBorder: false, elevation: 0,
  shadowKind: UiShadowKind.material, blurSigma: 0,
  density: UiDensity.standard, forceDark: false, mono: false,
  gradientMode: UiGradientMode.none, cardAlpha: 1,
  sameSurfaceCards: false, coloredAppBar: false,
  filledInputs: true, labelWeight: 700, letterSpacing: 0,
  buttonPadH: 20, buttonPadV: 14,
  surfaceMode: UiSurfaceMode.container, buttonMode: UiButtonMode.primary,
  inputMode: UiInputMode.container, dialogMode: UiDialogMode.surface,
  trackHeight: 4, progressHeight: 6, checkboxRadius: 4,
  lightBackground: null,
  darkBackground: null,
);
