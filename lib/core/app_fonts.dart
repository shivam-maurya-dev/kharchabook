import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// One selectable text design (font).
///
/// Fonts load through google_fonts: downloaded once when the phone is
/// online, then cached on-device and used offline. Until a font has
/// downloaded (or if the phone is offline), text falls back to the
/// system font — Hindi/Gujarati always render through the fallback
/// chain below, so no script ever shows as boxes.
class FontChoice {
  final String id;

  /// Google Fonts family name.
  final String family;

  /// Short Hinglish description shown in the picker.
  final String style;

  /// True when the font itself contains Devanagari (Hindi) glyphs.
  final bool devanagari;

  /// True when the font itself contains Gujarati glyphs.
  final bool gujarati;

  const FontChoice(this.id, this.family, this.style,
      {this.devanagari = false, this.gujarati = false});
}

class AppFonts {
  /// System fonts that cover Hindi/Gujarati on Android. Every chosen
  /// font falls back to these for scripts it does not contain.
  static const fallbackChain = <String>[
    'Noto Sans Devanagari',
    'Noto Sans Gujarati',
    'sans-serif',
  ];

  /// 20 text designs. 16 carry Hindi or Gujarati glyphs themselves;
  /// the 4 Latin display fonts rely on the fallback chain for
  /// Hindi/Gujarati words (they still render, in system font).
  /// Default = Poppins, the original font the app shipped with
  /// before the font picker existed, so picking Default restores
  /// exactly the original look.
  static const defaultChoice =
      FontChoice('default', 'Poppins', 'Original font',
          devanagari: true, gujarati: true);

  static const choices = <FontChoice>[
    defaultChoice,
    FontChoice('poppins', 'Poppins', 'Clean and rounded, most popular',
        devanagari: true),
    FontChoice('hind', 'Hind', 'Clean, made for Hindi',
        devanagari: true),
    FontChoice('mukta', 'Mukta', 'Slim and stylish', devanagari: true),
    FontChoice('baloo2', 'Baloo 2', 'Soft and rounded',
        devanagari: true),
    FontChoice('rajdhani', 'Rajdhani', 'Squared, technical look',
        devanagari: true),
    FontChoice('teko', 'Teko', 'Tall and slim, poster style',
        devanagari: true),
    FontChoice('yantramanav', 'Yantramanav', 'Simple and formal',
        devanagari: true),
    FontChoice('martel', 'Martel', 'Book-style serif', devanagari: true),
    FontChoice('tiro_hindi', 'Tiro Devanagari Hindi',
        'Classic Hindi book serif', devanagari: true),
    FontChoice('yatra_one', 'Yatra One', 'Decorative truck-art style',
        devanagari: true),
    FontChoice('rozha_one', 'Rozha One', 'Bold royal serif',
        devanagari: true),
    FontChoice('kumar_one', 'Kumar One', 'Decorative bold Gujarati',
        gujarati: true),
    FontChoice('rasa', 'Rasa', 'Gujarati book serif', gujarati: true),
    FontChoice('hind_vadodara', 'Hind Vadodara', 'Clean, made for Gujarati',
        gujarati: true),
    FontChoice('mukta_vaani', 'Mukta Vaani', 'Slim, stylish Gujarati',
        gujarati: true),
    FontChoice('shrikhand', 'Shrikhand', 'Bold Gujarati poster style',
        gujarati: true),
    FontChoice('nunito', 'Nunito', 'Soft, rounded English'),
    FontChoice('inter', 'Inter', 'Clean, modern app style'),
    FontChoice('playfair', 'Playfair Display', 'Elegant English serif'),
    FontChoice('caveat', 'Caveat', 'Handwriting style'),
  ];

  static FontChoice byId(String? id) =>
      choices.firstWhere((f) => f.id == id, orElse: () => defaultChoice);


  /// Text theme in the chosen font, with Hindi/Gujarati fallback on
  /// every style so mixed-script text never breaks.
  static TextTheme textTheme(FontChoice font, TextTheme base) {
    if (!GoogleFonts.config.allowRuntimeFetching) {
      return base.apply(
          fontFamily: font.family, fontFamilyFallback: fallbackChain);
    }
    final themed = GoogleFonts.getTextTheme(font.family, base);
    return themed.apply(fontFamilyFallback: fallbackChain);
  }

  /// Single style in the chosen font (picker previews).
  static TextStyle style(FontChoice font,
      {double? fontSize, FontWeight? fontWeight, Color? color}) {
    if (!GoogleFonts.config.allowRuntimeFetching) {
      return TextStyle(
              fontFamily: font.family,
              fontSize: fontSize,
              fontWeight: fontWeight,
              color: color)
          .copyWith(fontFamilyFallback: fallbackChain);
    }
    return GoogleFonts.getFont(
      font.family,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
    ).copyWith(fontFamilyFallback: fallbackChain);
  }
}
