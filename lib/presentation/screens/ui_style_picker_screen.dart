import 'package:flutter/material.dart';
import '../../core/app_theme.dart';
import '../../core/ui_style.dart';
import '../state/app_state.dart';
import '../widgets/swipe_actions.dart';

/// UI Style picker: Default (original look) first, then 15 styles
/// (Flat, Material, Neumorphism, Glass morphism, Clay morphism,
/// Skeuomorphism, Brutalist, Bento grid, Dark mode, Minimal mono,
/// Retro OS, Neubrutalism, Aurora gradient, Spatial UI, Soft UI).
///
/// Style combines with the 20 colour themes and 20 fonts — it only
/// changes surfaces/shapes/shadows/borders/background through
/// ThemeData, never logic or animations. Picking a style saves it
/// and shows the animated "Restart to apply this UI" popup (only a
/// Restart button, no Cancel); the app then actually closes and
/// relaunches to Home with the new style applied everywhere.
class UiStylePickerScreen extends StatelessWidget {
  final AppState state;
  const UiStylePickerScreen({super.key, required this.state});

  Future<void> _pick(BuildContext context, UiStyle style) async {
    if (style.id == state.uiStyleId) return;
    await state.setUiStyle(style.id);
    if (!context.mounted) return;
    final restart = AppRestart.of(context);
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _RestartPopup(
        style: style,
        onRestart: () async {
          // Native restart closes the process and reopens the app
          // on Home, so this dialog simply goes away with it. The
          // pop only matters for the in-process fallback path.
          await restart?.call();
          if (dialogContext.mounted) Navigator.of(dialogContext).pop();
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('UI style')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, bottomClearance(context)),
        children: [
          Text(
            'Default + 15 UI styles. Your colour theme and font stay as they are — '
            'the style changes the shape and surface of the whole app. '
            'The app restarts to apply it.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          for (var i = 0; i < UiStyles.all.length; i += 2) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                    child: _StyleCard(
                        state: state,
                        style: UiStyles.all[i],
                        selected: state.uiStyleId == UiStyles.all[i].id,
                        onTap: () => _pick(context, UiStyles.all[i]))),
                const SizedBox(width: 12),
                if (i + 1 < UiStyles.all.length)
                  Expanded(
                      child: _StyleCard(
                          state: state,
                          style: UiStyles.all[i + 1],
                          selected:
                              state.uiStyleId == UiStyles.all[i + 1].id,
                          onTap: () =>
                              _pick(context, UiStyles.all[i + 1])))
                else
                  const Expanded(child: SizedBox()),
              ],
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

/// Mini mock of the app in this style, using the user's current
/// colour theme — like the reel picture tiles.
class _StyleCard extends StatelessWidget {
  final AppState state;
  final UiStyle style;
  final bool selected;
  final VoidCallback onTap;
  const _StyleCard(
      {required this.state,
      required this.style,
      required this.selected,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final theme = brightness == Brightness.dark
        ? AppTheme.dark(state.themePreset, state.font, style)
        : AppTheme.light(state.themePreset, state.font, style);
    final scheme = theme.colorScheme;
    final decoration =
        AppTheme.backgroundDecoration(state.themePreset, brightness, style);
    final radius =
        style.usePreset ? state.themePreset.cardRadius : style.cardRadius;
    final borderWidth = style.usePreset
        ? state.themePreset.cardBorderWidth
        : style.borderWidth;
    final borderColor = style.hardBorder
        ? (theme.brightness == Brightness.dark ? Colors.white : Colors.black)
        : scheme.outlineVariant;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2.5 : 1),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Mini app mock in this style.
            Container(
              height: 140,
              padding: const EdgeInsets.all(8),
              decoration: decoration ??
                  BoxDecoration(
                      color: theme.scaffoldBackgroundColor,
                      borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 16,
                    decoration: BoxDecoration(
                      color: (style.usePreset
                              ? state.themePreset.coloredAppBar
                              : style.coloredAppBar)
                          ? scheme.primary
                          : scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(
                          ((style.usePreset ? state.themePreset.buttonRadius : style.buttonRadius).clamp(0, 12))),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: theme.cardTheme.color ?? scheme.surface,
                        borderRadius: BorderRadius.circular(radius),
                        border: borderWidth > 0
                            ? Border.all(
                                color: borderColor, width: borderWidth)
                            : null,
                        boxShadow: (style.usePreset
                                    ? state.themePreset.cardElevation
                                    : style.elevation) >
                                0
                            ? [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.25),
                                  blurRadius: 6,
                                  offset: style.hardBorder
                                      ? const Offset(3, 3)
                                      : const Offset(0, 3),
                                )
                              ]
                            : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                              width: 52,
                              height: 8,
                              color: scheme.onSurface
                                  .withValues(alpha: 0.75)),
                          const SizedBox(height: 6),
                          Container(
                              width: 34,
                              height: 8,
                              color: scheme.onSurface
                                  .withValues(alpha: 0.4)),
                          const Spacer(),
                          // Real components in this style's theme, so
                          // the preview shows the actual button /
                          // switch / chip the app will use.
                          Theme(
                            data: theme,
                            child: IgnorePointer(
                              child: Row(children: [
                                SizedBox(
                                  height: 26,
                                  child: FilledButton(
                                    onPressed: () {},
                                    style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 10),
                                        minimumSize: Size.zero,
                                        tapTargetSize:
                                            MaterialTapTargetSize.shrinkWrap),
                                    child: const Text('Add',
                                        style: TextStyle(fontSize: 10)),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Transform.scale(
                                  scale: .62,
                                  child: Switch(
                                      value: true, onChanged: (_) {}),
                                ),
                                const Spacer(),
                                SizedBox(
                                  height: 22,
                                  child: Chip(
                                    label: const Text('Food',
                                        style: TextStyle(fontSize: 9)),
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                              ]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(style.name,
                      style: Theme.of(context)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold)),
                ),
                if (selected)
                  Icon(Icons.check_circle,
                      size: 20, color: scheme.primary),
              ],
            ),
            const SizedBox(height: 2),
            Text(style.tagline,
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      ),
    );
  }
}

/// Animated popup shown after picking a style. Only one button —
/// Restart — no Cancel, and tapping outside does nothing.
class _RestartPopup extends StatelessWidget {
  final UiStyle style;
  final VoidCallback onRestart;
  const _RestartPopup({required this.style, required this.onRestart});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    return PopScope(
      canPop: false,
      child: Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 450),
          curve: Curves.easeOutBack,
          builder: (context, t, child) => Transform.scale(
            scale: 0.8 + 0.2 * t,
            child: Opacity(opacity: t.clamp(0, 1), child: child),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(colors: [
                      scheme.primary,
                      scheme.tertiary,
                    ]),
                    boxShadow: [
                      BoxShadow(
                          color: scheme.primary.withValues(alpha: 0.45),
                          blurRadius: 18,
                          offset: const Offset(0, 6)),
                    ],
                  ),
                  child: Icon(Icons.restart_alt,
                      size: 38, color: scheme.onPrimary),
                ),
                const SizedBox(height: 18),
                Text('Restart to apply this UI',
                    textAlign: TextAlign.center,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text(
                  '${style.name} style is saved. Restart the app to see '
                  'it everywhere.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: onRestart,
                    icon: const Icon(Icons.restart_alt),
                    label: const Text('Restart'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
