import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Visual state of the domino PIN scene.
enum DominoPinState { entering, success, failure }

/// 3D isometric domino PIN scene (original implementation).
///
/// Four tall white tiles recede diagonally to the upper-right on a ground
/// track, each showing its entered digit on the front face with visible
/// side/top thickness and a soft shadow. A pendulum stand on the left
/// swings its metal ball into the first tile: on success the tiles turn
/// green and topple flat one-by-one along the diagonal; on failure they
/// turn red and the fall stops at the second tile before resetting.
class DominoPinBoxes extends StatefulWidget {
  final int filledCount;
  final String digits;
  final DominoPinState state;
  final VoidCallback? onAnimationComplete;

  /// Scene width scale hint (kept for dialog use); height derives.
  final double boxWidth;

  const DominoPinBoxes({
    super.key,
    required this.filledCount,
    this.digits = '',
    this.state = DominoPinState.entering,
    this.onAnimationComplete,
    this.boxWidth = 52,
  });

  static const int pinLength = 4;
  static const Duration successDuration = Duration(milliseconds: 1950);
  static const Duration failureDuration = Duration(milliseconds: 1750);

  /// Fall progress 0..1 of tile [index] at overall progress [t].
  /// Exposed for tests.
  static double tileFall(DominoPinState state, int index, double t) {
    double local(double s, double e) =>
        ((t - s) / (e - s)).clamp(0.0, 1.0);
    switch (state) {
      case DominoPinState.entering:
        return 0;
      case DominoPinState.success:
        // Last tile: 0.69..0.98, fully flat before t=1.
        final start = 0.24 + index * 0.15;
        return Curves.easeInQuad.transform(local(start, start + 0.29));
      case DominoPinState.failure:
        double fall;
        if (index == 0) {
          fall = Curves.easeInQuad.transform(local(0.24, 0.52));
        } else if (index == 1) {
          // Tilts, is stopped, rebounds: chain dies here.
          fall = 0.38 * Curves.easeOut.transform(local(0.46, 0.62)) -
              0.22 * Curves.easeInOut.transform(local(0.62, 0.76));
        } else {
          fall = 0;
        }
        final reset = Curves.easeInOut.transform(local(0.84, 1));
        return fall * (1 - reset);
    }
  }

  /// Colour mix: 0 white, 1 green (success) / red (failure) per tile.
  static double tileColorMix(DominoPinState state, int index, double t) {
    double local(double s, double e) =>
        ((t - s) / (e - s)).clamp(0.0, 1.0);
    switch (state) {
      case DominoPinState.entering:
        return 0;
      case DominoPinState.success:
        return Curves.easeOut
            .transform(local(0.24 + index * 0.15, 0.50 + index * 0.15));
      case DominoPinState.failure:
        final on = Curves.easeOut.transform(local(0.44, 0.62));
        final off = Curves.easeInOut.transform(local(0.86, 1));
        return on * (1 - off);
    }
  }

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
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed && !_completed) {
          _completed = true;
          widget.onAnimationComplete?.call();
        }
      });
    if (widget.state != DominoPinState.entering) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _play());
    }
  }

  @override
  void didUpdateWidget(DominoPinBoxes old) {
    super.didUpdateWidget(old);
    if (widget.state != old.state &&
        widget.state != DominoPinState.entering) {
      _play();
    } else if (widget.state == DominoPinState.entering &&
        old.state != DominoPinState.entering) {
      _controller.reset();
    }
  }

  void _play() {
    if (!mounted) return;
    final reduce = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    _completed = false;
    _controller.duration = reduce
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

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final width = (widget.boxWidth * 5.5).clamp(238.0, 292.0);
    return Semantics(
      label: 'PIN, ${widget.filledCount} of ${DominoPinBoxes.pinLength} '
          'digits entered',
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = widget.state == DominoPinState.entering
              ? 0.0
              : _controller.value;
          return CustomPaint(
            key: const ValueKey('domino-scene'),
            size: Size(width, width * 0.62),
            painter: _DominoScenePainter(
              digits: widget.digits,
              filledCount: widget.filledCount,
              state: widget.state,
              t: t,
              accent: scheme.primary,
              ink: scheme.onSurface,
            ),
          );
        },
      ),
    );
  }
}

class _DominoScenePainter extends CustomPainter {
  final String digits;
  final int filledCount;
  final DominoPinState state;
  final double t;
  final Color accent;
  final Color ink;

  _DominoScenePainter({
    required this.digits,
    required this.filledCount,
    required this.state,
    required this.t,
    required this.accent,
    required this.ink,
  });

  static const _green = Color(0xFF22C55E);
  static const _red = Color(0xFFEF4444);

  double _local(double s, double e) => ((t - s) / (e - s)).clamp(0.0, 1.0);

  @override
  void paint(Canvas canvas, Size size) {
    final u = size.width / 340; // design units
    canvas.save();
    canvas.scale(u);

    // Failure shake.
    if (state == DominoPinState.failure && t > 0.5 && t < 0.84) {
      final l = (t - 0.5) / 0.34;
      canvas.translate(math.sin(l * math.pi * 6) * 5 * (1 - l), 0);
    }

    _groundTrack(canvas);
    // Far tiles first so nearer tiles overlap correctly.
    for (var i = DominoPinBoxes.pinLength - 1; i >= 0; i--) {
      _tile(canvas, i);
    }
    _pendulum(canvas);
    canvas.restore();
  }

  /// Base centre of tile i: diagonal receding upper-right, shrinking.
  Offset _base(int i) => Offset(118 + i * 52, 168 - i * 24);
  double _scale(int i) => 1.0 - i * 0.09;

  void _groundTrack(Canvas canvas) {
    // Soft diagonal track the tiles stand on.
    final track = Path()
      ..moveTo(52, 190)
      ..lineTo(300, 84)
      ..lineTo(326, 98)
      ..lineTo(84, 206)
      ..close();
    canvas.drawPath(
        track, Paint()..color = ink.withValues(alpha: 0.07));
    canvas.drawPath(
        track,
        Paint()
          ..color = ink.withValues(alpha: 0.16)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2);
    // Track centre line.
    canvas.drawLine(
        const Offset(68, 198),
        const Offset(312, 91),
        Paint()
          ..color = ink.withValues(alpha: 0.12)
          ..strokeWidth = 2);
  }

  void _tile(Canvas canvas, int i) {
    final s = _scale(i);
    final base = _base(i);
    final fall = DominoPinBoxes.tileFall(state, i, t);
    final mix = DominoPinBoxes.tileColorMix(state, i, t);
    final tint = state == DominoPinState.failure ? _red : _green;

    final w = 42 * s; // front width
    final h = 88 * s; // standing height
    final depth = Offset(15 * s, -11 * s); // thickness vector (side/top)

    // Fall: top swings along diagonal direction, height foreshortens.
    final ang = fall * math.pi / 2 * 0.96;
    final heightNow = h * math.cos(ang);
    final lean = Offset(0.82, -0.38) * (h * math.sin(ang));
    // Front face corners (bottom-left, bottom-right, top-right, top-left).
    final bl = base + Offset(-w / 2, 0);
    final br = base + Offset(w / 2, 0);
    final tr = br + lean + Offset(0, -heightNow);
    final tl = bl + lean + Offset(0, -heightNow);

    // Soft shadow on ground, grows/shifts as tile falls.
    final shadow = Path()
      ..moveTo(bl.dx - 6, bl.dy + 5)
      ..lineTo(br.dx + 16 + lean.dx * 0.7, br.dy + 5 + lean.dy * 0.7)
      ..lineTo(br.dx + 22 + lean.dx, br.dy - 2 + lean.dy)
      ..lineTo(bl.dx + 4 + lean.dx * 0.6, bl.dy - 2 + lean.dy * 0.6)
      ..close();
    canvas.drawPath(
        shadow,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.16)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5));

    final front = Color.lerp(Colors.white, tint, mix)!;
    final side = Color.lerp(const Color(0xFFD8DEE9), tint, mix * 0.85)!;
    final top = Color.lerp(const Color(0xFFF2F5FA), tint, mix * 0.6)!;
    final edge = Color.lerp(const Color(0xFFB9C2D4), tint, mix)!;

    Path poly(List<Offset> pts) => Path()..addPolygon(pts, true);

    // Side face (right thickness), then top face, then front.
    final sidePts = [br, br + depth, tr + depth, tr];
    final topPts = [tl, tr, tr + depth, tl + depth];
    final frontPts = [bl, br, tr, tl];
    for (final (pts, color) in [
      (sidePts, side),
      (topPts, top),
      (frontPts, front),
    ]) {
      canvas.drawPath(poly(pts), Paint()..color = color);
      canvas.drawPath(
          poly(pts),
          Paint()
            ..color = edge
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.1
            ..strokeJoin = StrokeJoin.round);
    }

    // Digit on front face, foreshortening with the fall.
    final entered = i < digits.length;
    final label = entered ? digits[i] : (i < filledCount ? '•' : '–');
    final digitColor = mix > 0.45
        ? Colors.white
        : (entered ? const Color(0xFF1F2937) : const Color(0xFFC3CAD8));
    final centre = Offset(
      (bl.dx + br.dx + tr.dx + tl.dx) / 4,
      (bl.dy + br.dy + tr.dy + tl.dy) / 4,
    );
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(
          color: digitColor,
          fontSize: 34 * s,
          fontWeight: FontWeight.w800,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    canvas.save();
    canvas.translate(centre.dx, centre.dy);
    // Shear with lean + vertical squash as the tile lies flat.
    final squash = math.max(0.18, math.cos(ang));
    canvas.transform(Matrix4(
      1, 0, 0, 0, //
      lean.dx / h * 0.9, squash, 0, 0, //
      0, 0, 1, 0, //
      0, 0, 0, 1,
    ).storage);
    tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
    canvas.restore();

    // Small divider line under digit (domino feel) while mostly upright.
    if (fall < 0.6) {
      final y = centre.dy + 26 * s * math.cos(ang);
      canvas.drawLine(
        Offset(centre.dx - w * 0.28 + lean.dx * 0.35, y),
        Offset(centre.dx + w * 0.28 + lean.dx * 0.35, y),
        Paint()
          ..color = edge.withValues(alpha: 0.8)
          ..strokeWidth = 1.4,
      );
    }
  }

  void _pendulum(Canvas canvas) {
    // Stand: base, pole, pivot arm on the left.
    final metal = Paint()..color = const Color(0xFF8A94A6);
    final darkMetal = Paint()..color = const Color(0xFF5B6577);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(14, 188, 62, 10), const Radius.circular(5)),
        darkMetal);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(38, 42, 7, 150), const Radius.circular(3)),
        metal);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            const Rect.fromLTWH(38, 38, 44, 7), const Radius.circular(3)),
        metal);

    const pivot = Offset(76, 42);
    canvas.drawCircle(pivot, 5, darkMetal);

    // Swing: rests left, swings right to strike tile 0 at t≈0.24,
    // then rebounds and settles. Idle entering: gentle sway.
    double angle;
    if (state == DominoPinState.entering) {
      angle = -0.42;
    } else if (t < 0.24) {
      angle = -0.62 +
          0.78 * Curves.easeInQuad.transform(_local(0, 0.24));
    } else {
      final back = Curves.easeOut.transform(_local(0.24, 0.55));
      final settle = math.sin(_local(0.55, 1) * math.pi * 3) *
          0.06 *
          (1 - _local(0.55, 1));
      angle = 0.16 - 0.5 * back + settle;
    }
    const len = 96.0;
    final ball = pivot + Offset(math.sin(angle) * len, math.cos(angle) * len);
    canvas.drawLine(
        pivot,
        ball,
        Paint()
          ..color = const Color(0xFF5B6577)
          ..strokeWidth = 2);
    // Metal ball with radial highlight.
    final ballPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.4, -0.4),
        colors: const [
          Color(0xFFF8FAFC),
          Color(0xFFB6C0D1),
          Color(0xFF64748B),
        ],
      ).createShader(Rect.fromCircle(center: ball, radius: 15));
    canvas.drawCircle(ball, 15, ballPaint);
    canvas.drawCircle(
        ball,
        15,
        Paint()
          ..color = const Color(0xFF475569)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(_DominoScenePainter old) =>
      old.t != t ||
      old.state != state ||
      old.digits != digits ||
      old.filledCount != filledCount ||
      old.accent != accent ||
      old.ink != ink;
}

/// Round numeric keypad for PIN entry, theme-aware.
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
