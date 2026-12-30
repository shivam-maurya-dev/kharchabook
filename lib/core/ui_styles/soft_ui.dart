import 'package:flutter/material.dart';
import '../ui_style_tokens.dart';

/// Soft UI — complete, isolated design tokens (like its own CSS file).
/// Only this file defines how Soft UI looks; no other style can
/// override it, and it overrides no other style.
///
/// Reel look: blank white/off-white background, WHITE extruded
/// cards and buttons with dual soft shadows (light top-left, grey
/// bottom-right), clearly sunken/inset form inputs and search, and
/// orange ONLY as a small accent (toggle, slider, progress, active
/// state, filled button). The scheme is neutral: whichever colour
/// theme the user picked, Soft UI surfaces stay white — no theme
/// colour and no chocolate/brown leak. Dark mode is the same idea
/// on soft dark grey with white text.
const softUiStyle = UiStyle(
  id: 'soft_ui', name: 'Soft UI',
  tagline: 'White extruded surfaces, inset inputs, orange accent',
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
  lightBackground: Color(0xFFF4F6F9),
  darkBackground: Color(0xFF22262D),
  lightSurface: Color(0xFFFFFFFF),
  darkSurface: Color(0xFF2B3038),
  accentColor: Color(0xFFF97316),
  neutralScheme: true,
);
