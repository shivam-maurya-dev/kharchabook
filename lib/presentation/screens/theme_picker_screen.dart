import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../state/app_state.dart';

/// Theme picker: 48 colour palette presets with preview swatches.
/// Tapping a preset applies it app-wide immediately (light + dark
/// variants come from the same Material 3 seed) and persists the choice.
class ThemePickerScreen extends StatelessWidget {
  final AppState state;
  const ThemePickerScreen({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return Scaffold(
      appBar: AppBar(title: const Text('App theme')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '${AppTheme.presets.length} colour themes — tap one to apply '
            'it everywhere. Works with dark mode too.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 0.82,
            ),
            itemCount: AppTheme.presets.length,
            itemBuilder: (context, i) {
              final preset = AppTheme.presets[i];
              final scheme = ColorScheme.fromSeed(
                  seedColor: preset.seed, brightness: brightness);
              final selected = state.themePresetId == preset.id;
              return InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap: () => state.setThemePreset(preset.id),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: selected
                          ? scheme.primary
                          : scheme.outlineVariant,
                      width: selected ? 3 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Preview swatches: primary / secondary / tertiary
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _swatch(scheme.primary),
                          const SizedBox(width: 4),
                          _swatch(scheme.secondary),
                          const SizedBox(width: 4),
                          _swatch(scheme.tertiary),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Mini preview bar in the preset's primary colour
                      Container(
                        height: 10,
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(5),
                        ),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: 0.65,
                          child: Container(
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        preset.name,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              selected ? FontWeight.bold : FontWeight.normal,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (selected)
                        Icon(Icons.check_circle,
                            size: 18, color: scheme.primary),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _swatch(Color color) => Container(
        width: 22,
        height: 22,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
