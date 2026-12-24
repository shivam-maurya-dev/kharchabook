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
  static const choices = <FontChoice>[
    FontChoice('poppins', 'Poppins', 'Saaf gol, sabse popular',
        devanagari: true),
    FontChoice('hind', 'Hind', 'Hindi ke liye bana, saaf',
        devanagari: true),
    FontChoice('mukta', 'Mukta', 'Patla stylish', devanagari: true),
    FontChoice('baloo2', 'Baloo 2', 'Gol-gol naram, bachcho jaisa pyaara',
        devanagari: true),
    FontChoice('rajdhani', 'Rajdhani', 'Chaukor takneeki look',
        devanagari: true),
    FontChoice('teko', 'Teko', 'Lamba patla, poster jaisa',
        devanagari: true),
    FontChoice('yantramanav', 'Yantramanav', 'Saada seedha, daftar jaisa',
        devanagari: true),
    FontChoice('martel', 'Martel', 'Kitab jaisa serif', devanagari: true),
    FontChoice('tiro_hindi', 'Tiro Devanagari Hindi',
        'Purani kitab wala Hindi serif', devanagari: true),
    FontChoice('yatra_one', 'Yatra One', 'Truck-art wala sajawati',
        devanagari: true),
    FontChoice('rozha_one', 'Rozha One', 'Mota shaahi serif',
        devanagari: true),
    FontChoice('kumar_one', 'Kumar One', 'Gujarati sajawati mota akshar',
        gujarati: true),
    FontChoice('rasa', 'Rasa', 'Gujarati kitab serif', gujarati: true),
    FontChoice('hind_vadodara', 'Hind Vadodara', 'Gujarati ke liye saaf',
        gujarati: true),
    FontChoice('mukta_vaani', 'Mukta Vaani', 'Gujarati patla stylish',
        gujarati: true),
    FontChoice('shrikhand', 'Shrikhand', 'Gujarati poster jaisa mota',
        gujarati: true),
    FontChoice('nunito', 'Nunito', 'Naram gol English'),
    FontChoice('inter', 'Inter', 'Modern app wala saaf'),
    FontChoice('playfair', 'Playfair Display', 'Shaahi English serif'),
    FontChoice('caveat', 'Caveat', 'Haath ki likhawat jaisa'),
  ];

  static FontChoice byId(String? id) =>
      choices.firstWhere((f) => f.id == id, orElse: () => choices.first);

  /// Text theme in the chosen font, with Hindi/Gujarati fallback on
  /// every style so mixed-script text never breaks.
  static TextTheme textTheme(FontChoice font, TextTheme base) {
    if (!GoogleFonts.config.allowRuntimeFetching)
 return base.apply(fontFamily: font.family, fontFamilyFallback: fallbackChain);
        final themed = GoogleFonts.getTextTheme(font.family, base);
    return themed.apply(fontFamilyFallback: fallbackChain);
  }

  /// Single style in the chosen font (picker previews).
  static TextStyle style(FontChoice font,
      {double? fontSize, FontWeight? fontWeight, Color? color}) {
    return GoogleFonts.getFont(
      font.family,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
    ).copyWith(fontFamilyFallback: fallbackChain);
  }
}
