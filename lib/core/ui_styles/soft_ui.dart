import 'package:flutter/material.dart';
import '../ui_style_tokens.dart';

/// Soft UI — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Soft UI looks; no other style can
/// override it, and it overrides no other style.
///
/// Reel look: light grey (#E0E5EC) background, extruded white/grey
/// cards and buttons with dual soft shadows (light top-left, grey
/// bottom-right), inset (pressed-in) inputs and search, and a
/// strong orange accent on primary buttons, toggles, sliders,
/// progress and selected chips. Dark mode keeps the same character
/// on a soft charcoal grey so text stays readable.
const softUiStyle = UiStyle(
  id: 'soft_ui', name: 'Soft UI',
  tagline: 'Extruded soft surfaces, inset inputs, orange accent',
  usePreset: false,
  cardRadius: 20, buttonRadius: 16, inputRadius: 16,
  borderWidth: 0, hardBorder: false, elevation: 5,
  shadowKind: UiShadowKind.softUi, blurSigma: 0,
  density: UiDensity.standard, forceDark: false, mono: false,
  gradientMode: UiGradientMode.none, cardAlpha: 1,
  sameSurfaceCards: true, coloredAppBar: false,
  filledInputs: true, labelWeight: 700, letterSpacing: 0,
  buttonPadH: 22, buttonPadV: 15,
  surfaceMode: UiSurfaceMode.sameBg, buttonMode: UiButtonMode.primary,
  inputMode: UiInputMode.inset, dialogMode: UiDialogMode.sameBg,
  trackHeight: 6, progressHeight: 8, checkboxRadius: 6,
  lightBackground: Color(0xFFE0E5EC),
  darkBackground: Color(0xFF262B33),
  accentColor: Color(0xFFF97316),
);
