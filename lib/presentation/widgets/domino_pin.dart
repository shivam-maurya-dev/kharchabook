import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Visual state of the domino PIN boxes.
enum DominoPinState {
  /// Digits are being entered; boxes stand upright.
  entering,

  /// Correct PIN: boxes topple one after another, left to right.
  success,

  /// Wrong PIN: the chain starts, stops at the second box, the boxes
  /// turn red and shake, then stand back up (reset).
  failure,
}

/// Four PIN boxes standing like dominoes.
///
/// Original implementation of the domino-topple concept: on
/// [DominoPinState.success] each box rotates around its bottom edge and
/// falls onto the next in sequence; on [DominoPinState.failure] only the
/// first box falls, the second starts to tilt and stops, all boxes turn
/// the theme error colour and the row shakes before resetting upright.
///
/// [onAnimationComplete] fires once when a success/failure animation
/// finishes, so the caller can unlock (success) or clear the entry
/// (failure). Colours come from the active theme, so every app theme and
/// font applies. Respects the platform "disable animations" setting.
class DominoPinBoxes extends StatefulWidget {
  final int filledCount;
  final DominoPinState state;
  final VoidCallback? onAnimationComplete;

  /// Box width; height is derived (dominoes are taller than wide).
  final double boxWidth;

  const DominoPinBoxes({
    super.key,
    required this.filledCount,
    this.state = DominoPinState.entering,
    this.onAnimationComplete,
    this.boxWidth = 52,
  });

  static const int pinLength = 4;
  static const Duration successDuration = Duration(milliseconds: 1150);
  static const Duration failureDuration = Duration(milliseconds: 1050);

  @override
  State<DominoPinBoxes> createState() => _DominoPinBoxesState();
}

class _DominoPinBoxesState extends State<DominoPinBoxes>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this)
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_completed) {
          _completed = true;
          widget.onAnimationComplete?.call();
        }
      });
    if (widget.state != DominoPinState.entering) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _play());
    }
  }

  @override
  void didUpdateWidget(DominoPinBoxes oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state != oldWidget.state &&
        widget.state != DominoPinState.entering) {
      _play();
    } else if (widget.state == DominoPinState.entering &&
        oldWidget.state != DominoPinState.entering) {
      _controller.reset();
    }
  }

  void _play() {
    if (!mounted) return;
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ??
        false;
    _completed = false;
    _controller.duration = reduceMotion
        ? const Duration(milliseconds: 1)
        : widget.state == DominoPinState.success
            ? DominoPinBoxes.successDuration
            : DominoPinBoxes.failureDuration;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// Local 0..1 progress of box [index] within the overall [t].
  double _local(double t, double start, double end) =>
      ((t - start) / (end - start)).clamp(0.0, 1.0);

  /// Fall angle (radians, clockwise) of box [index] at progress [t].
  double _angle(int index, double t) {
    const maxAngle = 1.22; // ~70 degrees: clearly fallen, not flat.
    switch (widget.state) {
      case DominoPinState.entering:
        return 0;
      case DominoPinState.success:
        // Staggered starts so each domino knocks the next one over.
        final start = index * 0.19;
        final local = _local(t, start, start + 0.42);
        // Accelerate into the fall, then a tiny settle bounce.
        var angle = maxAngle * Curves.easeInQuad.transform(local);
        if (local > 0.82 && local < 1) {
          angle -= math.sin((local - 0.82) / 0.18 * math.pi) * 0.045;
        }
        return angle;
      case DominoPinState.failure:
        double angle;
        if (index == 0) {
          angle = maxAngle * Curves.easeInQuad.transform(_local(t, 0, 0.34));
        } else if (index == 1) {
          // Starts to fall, is stopped, and rebounds part-way: the chain
          // visibly fails here and never reaches boxes 3 and 4.
          final tilt = _local(t, 0.24, 0.46);
          final rebound = _local(t, 0.46, 0.62);
          angle = 0.42 * Curves.easeOut.transform(tilt) -
              0.24 * Curves.easeInOut.transform(rebound);
        } else {
          angle = 0;
        }
        // Reset phase: boxes stand back up before the entry clears.
        final reset = Curves.easeInOut.transform(_local(t, 0.78, 1));
        return angle * (1 - reset);
    }
  }

  /// 0 = normal colours, 1 = fully error-coloured (failure only).
  double _errorMix(double t) {
    if (widget.state != DominoPinState.failure) return 0;
    final on = Curves.easeOut.transform(_local(t, 0.34, 0.52));
    final off = Curves.easeInOut.transform(_local(t, 0.82, 1));
    return on * (1 - off);
  }

  /// Horizontal shake offset of the whole row (failure only).
  double _shake(double t) {
    if (widget.state != DominoPinState.failure || t < 0.4 || t > 0.82) {
      return 0;
    }
    final local = (t - 0.4) / 0.42;
    return math.sin(local * math.pi * 6) * 9 * (1 - local);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final boxHeight = widget.boxWidth * 1.46;
    return Semantics(
      label: 'PIN, ${widget.filledCount} of ${DominoPinBoxes.pinLength} '
          'digits entered',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = widget.state == DominoPinState.entering
              ? 0.0
              : _controller.value;
          final errorMix = _errorMix(t);
          return Transform.translate(
            offset: Offset(_shake(t), 0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < DominoPinBoxes.pinLength; i++) ...[
                      if (i > 0) SizedBox(width: widget.boxWidth * 0.27),
                      _box(context, scheme, i, t, errorMix, boxHeight),
                    ],
                  ],
                ),
                const SizedBox(height: 6),
                // Ground line the dominoes stand on.
                Container(
                  width: widget.boxWidth * 5.1,
                  height: 3,
                  decoration: BoxDecoration(
                    color: Color.lerp(
                        scheme.outlineVariant, scheme.error, errorMix),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _box(BuildContext context, ColorScheme scheme, int index, double t,
      double errorMix, double boxHeight) {
    final filled = index < widget.filledCount ||
        widget.state == DominoPinState.success;
    final angle = _angle(index, t);
    final baseFill = filled ? scheme.primary : scheme.surfaceContainerHighest;
    final fill = Color.lerp(baseFill, scheme.error, errorMix)!;
    final baseBorder = filled ? scheme.primary : scheme.outline;
    final border = Color.lerp(baseBorder, scheme.error, errorMix)!;
    final pip = filled
        ? Color.lerp(scheme.onPrimary, scheme.onError, errorMix)!
        : scheme.outlineVariant;
    return Transform.translate(
      // Drift slightly in the fall direction so the topple reads as
      // weight shifting, not just spinning in place.
      offset: Offset(angle * 5, angle * 1.5),
      child: Transform.rotate(
        key: ValueKey('domino-box-$index'),
        angle: angle,
        alignment: Alignment.bottomCenter,
        child: AnimatedScale(
          // Little pop as each digit lands.
          scale: filled && widget.state == DominoPinState.entering ? 1.0 : 0.96,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: widget.boxWidth,
            height: boxHeight,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: BorderRadius.circular(widget.boxWidth * 0.2),
              border: Border.all(color: border, width: 1.6),
              boxShadow: [
                BoxShadow(
                  color: scheme.shadow.withValues(alpha: 0.18),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Expanded(child: Center(child: _pip(pip))),
                Container(
                  height: 1.4,
                  margin:
                      EdgeInsets.symmetric(horizontal: widget.boxWidth * 0.18),
                  color: pip.withValues(alpha: filled ? 0.55 : 0.8),
                ),
                Expanded(
                  child: Center(
                    child: filled
                        ? _pip(pip)
                        : SizedBox(
                            width: widget.boxWidth * 0.2,
                            height: widget.boxWidth * 0.2,
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _pip(Color color) {
    final size = widget.boxWidth * 0.2;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}

/// Round numeric keypad for PIN entry, theme-aware.
///
/// Bottom row is fingerprint (when [onFingerprint] is given) / blank,
/// 0, backspace — the layout users expect from lock screens.
class DominoPinKeypad extends StatelessWidget {
  final ValueChanged<String> onDigit;
  final VoidCallback onBackspace;
  final bool enabled;
  final VoidCallback? onFingerprint;
  final bool fingerprintBusy;

  const DominoPinKeypad({
    super.key,
    required this.onDigit,
    required this.onBackspace,
    this.enabled = true,
    this.onFingerprint,
    this.fingerprintBusy = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget digit(String d) => _key(
          context,
          semanticLabel: 'Digit $d',
          onTap: enabled ? () => onDigit(d) : null,
          child: Text(d, style: Theme.of(context).textTheme.headlineMedium),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [for (final d in row) digit(d)],
          ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (onFingerprint != null)
              _key(
                context,
                semanticLabel: 'Use fingerprint',
                onTap: enabled && !fingerprintBusy ? onFingerprint : null,
                child: fingerprintBusy
                    ? const SizedBox(
                        width: 26,
                        height: 26,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                    : Icon(Icons.fingerprint,
                        size: 32,
                        color: Theme.of(context).colorScheme.primary),
              )
            else
              const SizedBox(width: 84, height: 84),
            digit('0'),
            _key(
              context,
              semanticLabel: 'Backspace',
              onTap: enabled ? onBackspace : null,
              child: const Icon(Icons.backspace_outlined, size: 28),
            ),
          ],
        ),
      ],
    );
  }

  Widget _key(
    BuildContext context, {
    required String semanticLabel,
    required VoidCallback? onTap,
    required Widget child,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(6),
      child: Semantics(
        button: true,
        label: semanticLabel,
        child: Material(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: SizedBox(
              width: 72,
              height: 72,
              child: Center(child: child),
            ),
          ),
        ),
      ),
    );
  }
}
