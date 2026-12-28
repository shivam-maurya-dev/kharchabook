import '../ui_style_tokens.dart';

/// Brutalist UI — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Brutalist UI looks; no other style can
/// override it, and it overrides no other style.
const brutalistStyle = UiStyle(
  id: 'brutalist', name: 'Brutalist UI', tagline: 'Raw, square, black outlines, no decoration',
  usePreset: false,
  cardRadius: 0, buttonRadius: 0, inputRadius: 0,
  borderWidth: 2, hardBorder: true, elevation: 0,
  shadowKind: UiShadowKind.none, blurSigma: 0,
  density: UiDensity.compact, forceDark: false, mono: true,
  gradientMode: UiGradientMode.none, cardAlpha: 1,
  sameSurfaceCards: false, coloredAppBar: false,
  filledInputs: false, labelWeight: 800, letterSpacing: 1.1,
  buttonPadH: 16, buttonPadV: 11,
  surfaceMode: UiSurfaceMode.container, buttonMode: UiButtonMode.hard,
  inputMode: UiInputMode.white, dialogMode: UiDialogMode.surface,
  trackHeight: 3, progressHeight: 4, checkboxRadius: 0,
  lightBackground: null,
  darkBackground: null,
);
