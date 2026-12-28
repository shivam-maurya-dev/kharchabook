import '../ui_style_tokens.dart';

/// Minimal mono — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Minimal mono looks; no other style can
/// override it, and it overrides no other style.
const minimalMonoStyle = UiStyle(
  id: 'minimal_mono', name: 'Minimal mono', tagline: 'Black, white and greys only',
  usePreset: false,
  cardRadius: 8, buttonRadius: 8, inputRadius: 8,
  borderWidth: 1, hardBorder: false, elevation: 0,
  shadowKind: UiShadowKind.none, blurSigma: 0,
  density: UiDensity.compact, forceDark: false, mono: true,
  gradientMode: UiGradientMode.none, cardAlpha: 1,
  sameSurfaceCards: false, coloredAppBar: false,
  filledInputs: false, labelWeight: 600, letterSpacing: 0,
  buttonPadH: 16, buttonPadV: 11,
  surfaceMode: UiSurfaceMode.mono, buttonMode: UiButtonMode.primary,
  inputMode: UiInputMode.container, dialogMode: UiDialogMode.surface,
  trackHeight: 2, progressHeight: 4, checkboxRadius: 2,
  lightBackground: null,
  darkBackground: null,
);
