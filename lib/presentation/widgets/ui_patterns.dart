import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ui_style.dart';

/// Mobile UI patterns added in v2.6.0: skeleton loading placeholders
/// and an expanding speed-dial FAB. All colours come from the active
/// theme's ColorScheme, so every one of the 20 themes works unchanged.

/// One shimmering placeholder block. The shimmer is a moving highlight
/// over a muted surface colour; with the phone's "disable animations"
/// accessibility setting on it renders as a static block instead.
class SkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final double radius;
  const SkeletonBox({super.key, this.width, this.height = 16, this.radius = 8});

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200))
    ..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final base = scheme.surfaceContainerHighest;
    final highlight = scheme.surfaceContainerLowest;
    final shape = RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(widget.radius));
    if (MediaQuery.disableAnimationsOf(context)) {
      return Container(
          width: widget.width,
          height: widget.height,
          decoration: ShapeDecoration(color: base, shape: shape));
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        // Slide a soft highlight band across the block, looping.
        final t = _controller.value * 2 - 1; // -1 .. 1
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: ShapeDecoration(
            shape: shape,
            gradient: LinearGradient(
              begin: Alignment(t - 1, 0),
              end: Alignment(t + 1, 0),
              colors: [base, highlight, base],
              stops: const [0.35, 0.5, 0.65],
            ),
          ),
        );
      },
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();
  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          SkeletonBox(width: 40, height: 40, radius: 20),
          SizedBox(width: 12),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 140, height: 14),
                  SizedBox(height: 8),
                  SkeletonBox(width: 200, height: 12),
                ]),
          ),
          SkeletonBox(width: 64, height: 14),
        ]),
      );
}

/// Placeholder matching the Home layout (balance card + recent rows),
/// shown only while real data is loading — no artificial delay.
class HomeSkeleton extends StatelessWidget {
  const HomeSkeleton({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: ListView(padding: const EdgeInsets.all(16), children: const [
          SkeletonBox(height: 150, radius: 16),
          SizedBox(height: 20),
          SkeletonBox(width: 120, height: 18),
          SizedBox(height: 8),
          _SkeletonRow(),
          _SkeletonRow(),
          _SkeletonRow(),
          _SkeletonRow(),
          _SkeletonRow(),
        ]),
      );
}

/// Placeholder matching the History layout (search field + rows).
class HistorySkeleton extends StatelessWidget {
  const HistorySkeleton({super.key});
  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Loading',
        child: ListView(padding: const EdgeInsets.all(16), children: const [
          SkeletonBox(height: 56, radius: 12),
          SizedBox(height: 16),
          _SkeletonRow(),
          _SkeletonRow(),
          _SkeletonRow(),
          _SkeletonRow(),
          _SkeletonRow(),
          _SkeletonRow(),
          _SkeletonRow(),
        ]),
      );
}

/// One speed-dial action: icon + label chip + tap handler.
class SpeedDialAction {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  const SpeedDialAction(
      {required this.icon, required this.label, required this.onTap});
}

/// Speed-dial FAB: tapping the main button fans the actions out above
/// it (staggered fade/slide/scale, main icon rotates + to x); tapping
/// an action or the main button again collapses it.
class SpeedDialFab extends StatefulWidget {
  final List<SpeedDialAction> actions;
  final String label;
  const SpeedDialFab({super.key, required this.actions, this.label = 'Add'});

  @override
  State<SpeedDialFab> createState() => _SpeedDialFabState();
}

class _SpeedDialFabState extends State<SpeedDialFab>
    with SingleTickerProviderStateMixin {
  bool _open = false;
  late final _controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 260));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.selectionClick();
    setState(() => _open = !_open);
    if (_open) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  void _run(SpeedDialAction action) {
    setState(() => _open = false);
    _controller.reverse();
    action.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Stack (not Column): collapsed actions take NO layout height, so
    // the main Add button sits exactly where the Scaffold puts it and
    // can never be pushed down behind the tab bar / nav bar.
    // Explicit height so expanded actions lie INSIDE the Stack bounds
    // and stay hit-testable (Positioned overflow outside a Stack is
    // painted with Clip.none but cannot receive taps).
    return SizedBox(
      width: 240,
      height: 64 + widget.actions.length * 60.0,
      child: Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomRight,
      children: [
        for (var i = 0; i < widget.actions.length; i++)
          Positioned(
            right: 0,
            bottom: 64 + (widget.actions.length - 1 - i) * 60,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                final start = (widget.actions.length - 1 - i) * 0.12;
                final t = Curves.easeOut.transform(
                    ((_controller.value - start) / (1 - start)).clamp(0, 1));
                return IgnorePointer(
                  ignoring: !_open,
                  child: Opacity(
                    opacity: t,
                    child: Transform.translate(
                      offset: Offset(0, 16 * (1 - t)),
                      child:
                          Transform.scale(scale: 0.8 + 0.2 * t, child: child),
                    ),
                  ),
                );
              },
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  decoration: UiStyleTheme.of(context).isOriginal
                      ? BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                                color: Colors.black.withValues(alpha: .15),
                                blurRadius: 10,
                                offset: const Offset(0, 4))
                          ],
                        )
                      : UiStyleTheme.of(context).decoration(scheme,
                          color: scheme.surfaceContainerHigh,
                          radius: UiStyleTheme.of(context).inputRadius),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    child: Text(widget.actions[i].label,
                        style: Theme.of(context).textTheme.labelLarge),
                  ),
                ),
                const SizedBox(width: 10),
                FloatingActionButton.small(
                  heroTag: 'speedDial$i',
                  tooltip: widget.actions[i].label,
                  onPressed: () => _run(widget.actions[i]),
                  child: Icon(widget.actions[i].icon),
                ),
              ]),
            ),
          ),
        FloatingActionButton.extended(
          heroTag: 'speedDialMain',
          onPressed: _toggle,
          icon: AnimatedRotation(
            turns: _open ? 0.125 : 0,
            duration: const Duration(milliseconds: 200),
            child: const Icon(Icons.add),
          ),
          label: Text(widget.label),
        ),
      ],
      ),
    );
  }
}
