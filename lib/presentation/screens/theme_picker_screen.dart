import 'package:flutter/material.dart';
import '../widgets/swipe_actions.dart';
import '../../core/app_fonts.dart';
import '../../core/app_theme.dart';
import '../state/app_state.dart';

/// Theme picker: 20 real themes (10 design families x 2 colours).
/// Each card is a mini mock of the app in that theme — background,
/// app bar, card shape and button — so the difference is visible
/// before tapping. Applies app-wide immediately and persists.
class ThemePickerScreen extends StatelessWidget {
  final AppState state;
  const ThemePickerScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Scaffold(
      appBar: AppBar(title: const Text('App theme')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomClearance(context)),
        children: [
          Text(
            'Default (original) + 20 themes — 10 designs, 2 colours each. Tap one to apply it across the whole app.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
                child: _ThemeCard(
                    preset: AppTheme.presets.first,
                    brightness: brightness,
                    selected: state.themePresetId == 'default',
                    label: 'Default',
                    onTap: () => state.setThemePreset('default'))),
            const SizedBox(width: 12),
            const Expanded(child: SizedBox()),
          ]),
          const SizedBox(height: 20),
          for (final family in AppTheme.families) ...[
            Text(family,
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Row(
              children: [
                for (final preset in AppTheme.presets
                    .where((p) => p.family == family)) ...[
                  Expanded(
                      child: _ThemeCard(
                          preset: preset,
                          brightness: brightness,
                          selected: state.themePresetId == preset.id,
                          onTap: () => state.setThemePreset(preset.id))),
                  const SizedBox(width: 12),
                ],
              ],
            ),
            const SizedBox(height: 20),
          ],
        ],
      ),
    );
  }
}

class _ThemeCard extends StatelessWidget {
  final ThemePreset preset;
  final Brightness brightness;
  final bool selected;
  final VoidCallback onTap;
  final String? label;
  const _ThemeCard(
      {required this.preset,
      required this.brightness,
      required this.selected,
      required this.onTap,
      this.label});

  @override
  Widget build(BuildContext context) {
    // Build the actual theme so the mock matches what the app becomes.
    final theme = brightness == Brightness.dark
        ? AppTheme.dark(preset)
        : AppTheme.light(preset);
    final scheme = theme.colorScheme;
    final bg = theme.scaffoldBackgroundColor;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 3 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Mini app bar
            Container(
              height: 22,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              alignment: Alignment.centerLeft,
              decoration: BoxDecoration(
                color: theme.appBarTheme.backgroundColor,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text('KharchaBook',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: theme.appBarTheme.foregroundColor)),
            ),
            const SizedBox(height: 8),
            // Mini balance card in the family's card shape
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.cardTheme.color ?? scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(preset.cardRadius),
                border: preset.cardBorderWidth > 0
                    ? Border.all(
                        color: preset.forceDark
                            ? scheme.primary.withValues(alpha: 0.45)
                            : scheme.outlineVariant,
                        width: preset.cardBorderWidth)
                    : null,
                boxShadow: preset.cardElevation > 0
                    ? [
                        BoxShadow(
                            color: Colors.black.withValues(alpha: 0.18),
                            blurRadius: preset.cardElevation * 3,
                            offset: Offset(0, preset.cardElevation))
                      ]
                    : null,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total balance',
                      style:
                          TextStyle(fontSize: 9, color: scheme.onSurfaceVariant)),
                  Text('₹12,500',
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: scheme.onSurface)),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // Mini button in the family's button shape
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: scheme.primary,
                borderRadius: BorderRadius.circular(preset.buttonRadius),
              ),
              child: Text('+ Add',
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: scheme.onPrimary)),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(label ?? preset.variant,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight:
                              selected ? FontWeight.bold : FontWeight.normal,
                          color: scheme.onSurface)),
                ),
                if (selected)
                  Icon(Icons.check_circle, size: 18, color: scheme.primary),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Font picker: 20 text designs, previewed in English + Hindi +
/// Gujarati. Applies app-wide immediately and persists. Fonts
/// download once (google_fonts) and then work offline; Hindi and
/// Gujarati always render through the system fallback chain.
class FontPickerScreen extends StatelessWidget {
  final AppState state;
  const FontPickerScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Text design (font)')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomClearance(context)),
        children: [
          Text(
            'Default (original font) + 20 text designs — tap one to apply it across the whole app. Hindi and Gujarati render correctly in every font.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          for (final font in AppFonts.choices)
            Card(
              child: ListTile(
                onTap: () => state.setFont(font.id),
                title: Text(
                  'KharchaBook  ₹1,250',
                  style: AppFonts.style(font,
                      fontSize: 19, fontWeight: FontWeight.w600),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('खर्चा बुक  •  ખર્ચા બુક',
                        style: AppFonts.style(font, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(
                      '${font.family} — ${font.style}'
                      '${font.devanagari ? ' • Hindi font' : ''}'
                      '${font.gujarati ? ' • Gujarati font' : ''}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
                trailing: state.fontId == font.id
                    ? Icon(Icons.check_circle,
                        color: Theme.of(context).colorScheme.primary)
                    : null,
              ),
            ),
        ],
      ),
    );
  }
}
