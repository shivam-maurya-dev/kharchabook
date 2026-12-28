import 'package:flutter/material.dart';
import '../ui_style_tokens.dart';

/// Retro OS — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Retro OS looks; no other style can
/// override it, and it overrides no other style.
const retroOsStyle = UiStyle(
  id: 'retro_os', name: 'Retro OS', tagline: 'Old computer windows, grey and square',
  usePreset: false,
  cardRadius: 2, buttonRadius: 2, inputRadius: 2,
  borderWidth: 2, hardBorder: true, elevation: 2,
  shadowKind: UiShadowKind.retroBevel, blurSigma: 0,
  density: UiDensity.compact, forceDark: false, mono: false,
  gradientMode: UiGradientMode.none, cardAlpha: 1,
  sameSurfaceCards: false, coloredAppBar: true,
  filledInputs: false, labelWeight: 800, letterSpacing: 0,
  buttonPadH: 16, buttonPadV: 11,
  surfaceMode: UiSurfaceMode.retro, buttonMode: UiButtonMode.retro,
  inputMode: UiInputMode.white, dialogMode: UiDialogMode.retro,
  trackHeight: 3, progressHeight: 4, checkboxRadius: 0,
  lightBackground: Color(0xFFC0C0C0),
  darkBackground: Color(0xFF2B2B2B),
);
