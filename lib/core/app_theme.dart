import 'package:flutter/material.dart';

/// One colour palette preset. The seed colour drives the whole
/// Material 3 colour scheme (light and dark variants are generated
/// from the same seed), so every preset works in both modes.
class ThemePreset {
  final String id;
  final String name;
  final Color seed;
  const ThemePreset(this.id, this.name, this.seed);
}

class AppTheme {
  static const seed = Color(0xFF0F766E); // Kharcha Teal, the original

  /// 48 palette presets. First entry is the default/original theme.
  static const presets = <ThemePreset>[
    ThemePreset('kharcha_teal', 'Kharcha Teal', Color(0xFF0F766E)),
    ThemePreset('emerald', 'Emerald', Color(0xFF059669)),
    ThemePreset('forest', 'Forest', Color(0xFF166534)),
    ThemePreset('mint', 'Mint', Color(0xFF10B981)),
    ThemePreset('jade', 'Jade', Color(0xFF0D9488)),
    ThemePreset('turquoise', 'Turquoise', Color(0xFF06B6D4)),
    ThemePreset('aqua', 'Aqua', Color(0xFF0891B2)),
    ThemePreset('peacock', 'Peacock', Color(0xFF0E7490)),
    ThemePreset('ocean', 'Ocean', Color(0xFF0369A1)),
    ThemePreset('sky', 'Sky', Color(0xFF0284C7)),
    ThemePreset('royal_blue', 'Royal Blue', Color(0xFF2563EB)),
    ThemePreset('navy', 'Navy', Color(0xFF1E40AF)),
    ThemePreset('denim', 'Denim', Color(0xFF3B5BDB)),
    ThemePreset('indigo', 'Indigo', Color(0xFF4F46E5)),
    ThemePreset('violet', 'Violet', Color(0xFF7C3AED)),
    ThemePreset('purple', 'Purple', Color(0xFF9333EA)),
    ThemePreset('orchid', 'Orchid', Color(0xFFA855F7)),
    ThemePreset('lavender', 'Lavender', Color(0xFF8B7CF6)),
    ThemePreset('plum', 'Plum', Color(0xFF86198F)),
    ThemePreset('fuchsia', 'Fuchsia', Color(0xFFC026D3)),
    ThemePreset('magenta', 'Magenta', Color(0xFFDB2777)),
    ThemePreset('rose', 'Rose', Color(0xFFE11D48)),
    ThemePreset('ruby', 'Ruby', Color(0xFFBE123C)),
    ThemePreset('crimson', 'Crimson', Color(0xFFDC2626)),
    ThemePreset('wine', 'Wine', Color(0xFF9F1239)),
    ThemePreset('berry', 'Berry', Color(0xFF9D174D)),
    ThemePreset('coral', 'Coral', Color(0xFFF43F5E)),
    ThemePreset('peach', 'Peach', Color(0xFFF97316)),
    ThemePreset('sunset', 'Sunset Orange', Color(0xFFEA580C)),
    ThemePreset('terracotta', 'Terracotta', Color(0xFFC2410C)),
    ThemePreset('saffron', 'Saffron', Color(0xFFF59E0B)),
    ThemePreset('marigold', 'Marigold', Color(0xFFFB923C)),
    ThemePreset('amber', 'Amber', Color(0xFFD97706)),
    ThemePreset('golden', 'Golden', Color(0xFFCA8A04)),
    ThemePreset('mustard', 'Mustard', Color(0xFFA16207)),
    ThemePreset('lime', 'Lime', Color(0xFF65A30D)),
    ThemePreset('leaf', 'Leaf', Color(0xFF16A34A)),
    ThemePreset('moss', 'Moss', Color(0xFF4D7C0F)),
    ThemePreset('olive', 'Olive', Color(0xFF6B7F3E)),
    ThemePreset('coffee', 'Coffee', Color(0xFF92400E)),
    ThemePreset('chocolate', 'Chocolate', Color(0xFF78350F)),
    ThemePreset('sand', 'Sand', Color(0xFFB45309)),
    ThemePreset('stone', 'Stone', Color(0xFF57534E)),
    ThemePreset('slate', 'Slate', Color(0xFF475569)),
    ThemePreset('steel', 'Steel', Color(0xFF64748B)),
    ThemePreset('graphite', 'Graphite', Color(0xFF3F3F46)),
    ThemePreset('charcoal', 'Charcoal', Color(0xFF27272A)),
    ThemePreset('cyan_pop', 'Cyan Pop', Color(0xFF00ACC1)),
  ];

  static ThemePreset presetById(String? id) => presets.firstWhere(
        (p) => p.id == id,
        orElse: () => presets.first,
      );

  static ThemeData _theme(Color seedColor, Brightness brightness) =>
      ThemeData(
        useMaterial3: true,
        brightness: brightness,
        colorSchemeSeed: seedColor,
        cardTheme: const CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(16)),
          ),
        ),
      );

  static ThemeData light([ThemePreset? preset]) =>
      _theme((preset ?? presets.first).seed, Brightness.light);
  static ThemeData dark([ThemePreset? preset]) =>
      _theme((preset ?? presets.first).seed, Brightness.dark);
}
