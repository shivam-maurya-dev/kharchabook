import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ui_style.dart';

/// Liquid Glass bottom tab bar (v2.7.0, original implementation).
///
/// A floating frosted-glass pill: the content scrolls underneath it and
/// shows through a [BackdropFilter] blur. The selected tab sits inside a
/// translucent "liquid" bubble that slides to the next tab with an elastic
/// overshoot while stretching horizontally (and squashing vertically) in
/// proportion to how far it travels, then settles. Tapping a tab also
/// gives a small press-scale dip and a haptic tick.
///
/// Purely a UI replacement for the old Material [NavigationBar]: the same
/// tabs, the same selection callback, no behaviour change. All colours
/// come from the active [ColorScheme], so it follows every theme in both
/// light and dark mode, and it honours the phone's "disable animations"
/// accessibility setting by jumping straight to the new tab.

class LiquidGlassTab {
  final IconData icon;
  final String label;
  const LiquidGlassTab({required this.icon, required this.label});
}

/// Height of the glass pill itself (excluding the floating margins).
const double kLiquidGlassBarHeight = 68;

/// Space the floating bar occupies from the bottom of the screen,
/// including its bottom margin (before the system safe-area inset).
/// Screens whose content scrolls under the bar should pad their lists
/// by at least this much so the last item is never hidden behind it.
const double kLiquidGlassBarClearance = kLiquidGlassBarHeight + 44;

class LiquidGlassTabBar extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final List<LiquidGlassTab> tabs;


  const LiquidGlassTabBar({
    super.key,
    required this.selectedIndex,
    required this.onSelected,
    required this.tabs,
  });


  @override
  State<LiquidGlassTabBar> createState() => _LiquidGlassTabBarState();
}

class _LiquidGlassTabBarState extends State<LiquidGlassTabBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  double _from = 0; // bubble position (in tab units) at animation start
  double _to = 0; // bubble position it is travelling to
  int? _pressedIndex;

  @override
  void initState() {
    super.initState();
    _from = _to = widget.selectedIndex.toDouble();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
      value: 1,
    );
  }

  @override
  void didUpdateWidget(LiquidGlassTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selectedIndex != oldWidget.selectedIndex) {
      // Start from wherever the bubble currently is, so rapid tab taps
      // redirect the liquid mid-flight instead of snapping back.
      _from = _bubblePosition;
      _to = widget.selectedIndex.toDouble();
      if (MediaQuery.of(context).disableAnimations) {
        _from = _to;
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Current bubble centre, in tab units. Elastic-out overshoots the
  /// target slightly and wobbles back, like a droplet settling.
  double get _bubblePosition {
    final t = Curves.elasticOut.transform(_controller.value);
    return _from + (_to - _from) * t;
  }

  /// 0 at rest, peaks mid-flight: how stretched the bubble is right now.
  /// Longer trips stretch more, capped so it never looks broken.
  double get _stretch {
    if (_controller.value >= 1) return 0;
    final distance = (_to - _from).abs();
    final peak = math.min(0.42, 0.16 + 0.13 * distance);
    return math.sin(math.pi * _controller.value) * peak;
  }

  void _tap(int index) {
    if (index != widget.selectedIndex) {
      HapticFeedback.selectionClick();
    }
    widget.onSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ext = UiStyleTheme.of(context);
    // Bar shape follows the UI style: square for Brutalist/Retro,
    // pill for Glass/Clay/Spatial, boxed for Bento, etc.
    final radius = BorderRadius.circular(ext.isOriginal
        ? 34
        : ext.buttonRadius >= 999
            ? 34
            : ext.cardRadius.clamp(0.0, 34.0));

    // Frosted glass tint: mostly the theme surface, kept translucent so
    // the blurred content underneath reads through it.
    final glassTop = (dark ? scheme.surfaceContainerHighest : scheme.surface)
        .withValues(alpha: dark ? 0.55 : 0.62);
    final glassBottom =
        (dark ? scheme.surfaceContainer : scheme.surfaceContainerLowest)
            .withValues(alpha: dark ? 0.42 : 0.48);
    final edgeHighlight =
        Colors.white.withValues(alpha: dark ? 0.22 : 0.65);
    final edgeShade = scheme.outlineVariant.withValues(alpha: 0.45);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            boxShadow: ext.isOriginal
                ? [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: dark ? .45 : .18),
                        blurRadius: 24,
                        offset: const Offset(0, 8))
                  ]
                : ext.shadows(scheme, strong: true),
          ),
          child: ClipRRect(
            borderRadius: radius,
            child: BackdropFilter(
              filter: ImageFilter.blur(
                  sigmaX: ext.isOriginal ? 18 : ext.blurSigma,
                  sigmaY: ext.isOriginal ? 18 : ext.blurSigma),
              child: Container(
                height: kLiquidGlassBarHeight,
                decoration: ext.isOriginal
                    ? BoxDecoration(
                        borderRadius: radius,
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [glassTop, glassBottom],
                        ),
                        border: Border.all(color: edgeShade, width: 0.8),
                      )
                    : ext.isGlassLike || ext.surfaceGradient != null
                    ? ext.decoration(scheme,
                        radius: radius.topLeft.x)
                    : BoxDecoration(
                        borderRadius: radius,
                        gradient: ext.id == 'material' || ext.id == 'dark_mode'
                            ? LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [glassTop, glassBottom],
                              )
                            : null,
                        color: ext.id == 'material' || ext.id == 'dark_mode'
                            ? null
                            : ext.raisedColor,
                        border: ext.borderWidth > 0
                            ? Border.all(
                                color: ext.borderColor, width: ext.borderWidth)
                            : Border.all(color: edgeShade, width: 0.8),
                      ),
                child: Stack(
                  children: [
                    // Specular highlight along the top edge of the glass.
                    Positioned(
                      top: 0,
                      left: 24,
                      right: 24,
                      height: 1.4,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: [
                            edgeHighlight.withValues(alpha: 0),
                            edgeHighlight,
                            edgeHighlight.withValues(alpha: 0),
                          ]),
                        ),
                      ),
                    ),
                    AnimatedBuilder(
                      animation: _controller,
                      builder: (context, _) => LayoutBuilder(
                        builder: (context, constraints) {
                          final slot =
                              constraints.maxWidth / widget.tabs.length;
                          final stretch = _stretch;
                          final bubbleWidth = (slot - 10) * (1 + stretch);
                          final bubbleHeight =
                              (kLiquidGlassBarHeight - 14) *
                                  (1 - stretch * 0.35);
                          final centre = slot * (_bubblePosition + 0.5);
                          return Stack(
                            children: [
                              // The liquid bubble behind the selected tab.
                              Positioned(
                                left: centre - bubbleWidth / 2,
                                top: (kLiquidGlassBarHeight - bubbleHeight) / 2,
                                width: bubbleWidth,
                                height: bubbleHeight,
                                child: _GlassBubble(scheme: scheme, dark: dark, ext: ext),
                              ),
                              Row(
                                children: [
                                  for (var i = 0;
                                      i < widget.tabs.length;
                                      i++)
                                    Expanded(child: _tab(context, i)),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int index) {
    final scheme = Theme.of(context).colorScheme;
    final tab = widget.tabs[index];
    final selected = index == widget.selectedIndex;
    final pressed = index == _pressedIndex;
    final colour =
        selected ? scheme.primary : scheme.onSurfaceVariant;

    return Semantics(
      button: true,
      selected: selected,
      label: tab.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressedIndex = index),
        onTapCancel: () => setState(() => _pressedIndex = null),
        onTapUp: (_) => setState(() => _pressedIndex = null),
        onTap: () => _tap(index),
        child: AnimatedScale(
          scale: pressed ? 0.86 : 1,
          duration: const Duration(milliseconds: 130),
          curve: Curves.easeOut,
          child: SizedBox(
            height: kLiquidGlassBarHeight,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: selected ? 1.12 : 1,
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutBack,
                  child: Icon(tab.icon, size: 23, color: colour),
                ),
                const SizedBox(height: 3),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 220),
                  style: (Theme.of(context).textTheme.labelMedium ??
                          const TextStyle())
                      .copyWith(
                    fontSize: widget.tabs.length > 4 ? 10.5 : 11.5,
                    height: 1,
                    fontWeight:
                        selected ? FontWeight.w700 : FontWeight.w500,
                    color: colour,
                  ),
                  child: Text(tab.label,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The translucent droplet that carries the selected tab: a tinted glass
/// capsule with a bright rim and a soft inner highlight at the top.
class _GlassBubble extends StatelessWidget {
  final ColorScheme scheme;
  final bool dark;
  final UiStyleTheme ext;
  const _GlassBubble(
      {required this.scheme, required this.dark, required this.ext});

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(ext.isOriginal
        ? 27
        : ext.buttonRadius >= 999
            ? 27
            : ext.inputRadius.clamp(0.0, 27.0));
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            scheme.primaryContainer.withValues(alpha: dark ? 0.55 : 0.75),
            scheme.primary.withValues(alpha: dark ? 0.28 : 0.20),
          ],
        ),
        border: Border.all(
          color: !ext.isOriginal && ext.borderWidth > 0
              ? ext.borderColor
              : scheme.primary.withValues(alpha: dark ? 0.45 : 0.35),
          width: !ext.isOriginal && ext.borderWidth > 0 ? ext.borderWidth : 0.8,
        ),
        boxShadow: ext.isOriginal
            ? [
                BoxShadow(
                    color: scheme.primary.withValues(alpha: .18),
                    blurRadius: 12,
                    offset: const Offset(0, 4))
              ]
            : ext.shadows(scheme),
      ),
      child: Stack(
        children: [
          Positioned(
            top: 2,
            left: 14,
            right: 14,
            height: 10,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white.withValues(alpha: dark ? 0.28 : 0.55),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
