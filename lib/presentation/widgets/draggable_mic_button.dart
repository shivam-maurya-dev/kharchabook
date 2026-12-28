import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../../core/ui_style.dart';
import '../../data/settings_service.dart';

/// Mic button the user can drag smoothly anywhere on the Home screen.
/// Tap opens voice entry; dragging moves it (tap and drag are told
/// apart by the gesture arena). On release it snaps to the nearest
/// left/right edge, stays clear of the glass tab bar at the bottom,
/// and its position is saved so it reappears where it was left.
class DraggableMicButton extends StatefulWidget {
  final VoidCallback onTap;

  /// Space reserved at the bottom (glass tab bar) the button must
  /// never slide behind.
  final double bottomReserve;
  const DraggableMicButton(
      {super.key, required this.onTap, required this.bottomReserve});

  static const double size = 56;
  static const double margin = 8;

  /// Clamp [offset] (top-left of the button) inside [area], keeping
  /// [bottomReserve] free at the bottom.
  static Offset clampOffset(Offset offset, Size area, double bottomReserve) {
    final maxX = (area.width - size - margin).clamp(margin, double.infinity);
    final maxY = (area.height - bottomReserve - size - margin)
        .clamp(margin, double.infinity);
    return Offset(
      offset.dx.clamp(margin, maxX).toDouble(),
      offset.dy.clamp(margin, maxY).toDouble(),
    );
  }

  /// Snap horizontally to whichever edge is nearer; y stays clamped.
  static Offset snapOffset(Offset offset, Size area, double bottomReserve) {
    final clamped = clampOffset(offset, area, bottomReserve);
    final maxX = (area.width - size - margin).clamp(margin, double.infinity);
    final toLeft = clamped.dx - margin <= maxX - clamped.dx;
    return Offset(toLeft ? margin : maxX.toDouble(), clamped.dy);
  }

  @override
  State<DraggableMicButton> createState() => _DraggableMicButtonState();
}

class _DraggableMicButtonState extends State<DraggableMicButton>
    with TickerProviderStateMixin {
  Offset? _offset; // null until first layout / saved position loads
  (double, double)? _savedFraction;
  bool _dragging = false;
  int? _pointer;
  Offset? _downAt;
  Offset? _downOffset;
  bool _moved = false;
  late final AnimationController _snap;
  Animation<Offset>? _snapAnim;

  // Sparkle trail while dragging: capped particle count, throttled
  // spawns, and the ticker stops as soon as the trail has faded.
  static const int _maxSparkles = 24;
  static const int _sparkleLifeMs = 550;
  final List<MicSparkleParticle> _sparkles = [];
  late final AnimationController _trail;
  int _sparkleSeed = 0;
  Offset? _lastSparkleAt;
  int _lastSparkleMs = 0;

  @override
  void initState() {
    super.initState();
    _snap = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 240))
      ..addListener(() {
        if (_snapAnim != null) setState(() => _offset = _snapAnim!.value);
      });
    _trail = AnimationController(
        vsync: this, duration: const Duration(milliseconds: _sparkleLifeMs))
      ..addListener(_pruneSparkles);
    SettingsService.voiceMicPosition().then((pos) {
      if (mounted && pos != null) setState(() => _savedFraction = pos);
    });
  }

  void _pruneSparkles() {
    final now = DateTime.now().millisecondsSinceEpoch;
    _sparkles.removeWhere((p) => now - p.bornAtMs >= _sparkleLifeMs);
    if (_sparkles.isEmpty) {
      _trail.stop();
    }
    if (mounted) setState(() {});
  }

  /// Spawn one sparkle at the button centre, throttled by distance
  /// and time, oldest dropped past the cap.
  void _spawnSparkle(Offset buttonOffset) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final centre = buttonOffset +
        const Offset(DraggableMicButton.size / 2, DraggableMicButton.size / 2);
    final moved = _lastSparkleAt == null
        ? double.infinity
        : (centre - _lastSparkleAt!).distance;
    if (moved < 12 && now - _lastSparkleMs < 32) return;
    _lastSparkleAt = centre;
    _lastSparkleMs = now;
    _sparkleSeed++;
    final jitter = Offset(
      math.sin(_sparkleSeed * 2.4) * 14,
      math.cos(_sparkleSeed * 1.9) * 14,
    );
    _sparkles.add(MicSparkleParticle(
        centre: centre + jitter, bornAtMs: now, seed: _sparkleSeed));
    while (_sparkles.length > _maxSparkles) {
      _sparkles.removeAt(0);
    }
    if (!_trail.isAnimating) _trail.repeat();
  }

  @override
  void dispose() {
    _snap.dispose();
    _trail.dispose();
    super.dispose();
  }

  Offset _resolve(Size area) {
    if (_offset != null) {
      return DraggableMicButton.clampOffset(
          _offset!, area, widget.bottomReserve);
    }
    final maxX = area.width - DraggableMicButton.size - DraggableMicButton.margin;
    final maxY = area.height -
        widget.bottomReserve -
        DraggableMicButton.size -
        DraggableMicButton.margin;
    if (_savedFraction != null) {
      final (fx, fy) = _savedFraction!;
      return DraggableMicButton.clampOffset(
        Offset(DraggableMicButton.margin + fx * (maxX - DraggableMicButton.margin),
            DraggableMicButton.margin + fy * (maxY - DraggableMicButton.margin)),
        area,
        widget.bottomReserve,
      );
    }
    // Default: right edge, just above the Add speed-dial button.
    return DraggableMicButton.clampOffset(
        Offset(maxX, maxY - 68), area, widget.bottomReserve);
  }

  void _save(Offset offset, Size area) {
    final maxX = area.width - DraggableMicButton.size - DraggableMicButton.margin;
    final maxY = area.height -
        widget.bottomReserve -
        DraggableMicButton.size -
        DraggableMicButton.margin;
    final fx = maxX <= DraggableMicButton.margin
        ? 1.0
        : (offset.dx - DraggableMicButton.margin) /
            (maxX - DraggableMicButton.margin);
    final fy = maxY <= DraggableMicButton.margin
        ? 1.0
        : (offset.dy - DraggableMicButton.margin) /
            (maxY - DraggableMicButton.margin);
    _savedFraction = (fx.clamp(0, 1).toDouble(), fy.clamp(0, 1).toDouble());
    SettingsService.setVoiceMicPosition(_savedFraction!.$1, _savedFraction!.$2);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final area = Size(constraints.maxWidth, constraints.maxHeight);
      final offset = _resolve(area);
      final disableAnimations = MediaQuery.disableAnimationsOf(context);
      final scheme = Theme.of(context).colorScheme;
      return Stack(children: [
        if (_sparkles.isNotEmpty && !disableAnimations)
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: MicSparkleTrailPainter(
                  particles: List.of(_sparkles),
                  nowMs: DateTime.now().millisecondsSinceEpoch,
                  lifeMs: _sparkleLifeMs,
                  colors: [scheme.primary, scheme.secondary, scheme.tertiary],
                ),
              ),
            ),
          ),
        Positioned(
          left: offset.dx,
          top: offset.dy,
          // Raw pointer events (not GestureDetector): the Home list
          // below wins the gesture arena for vertical drags, which
          // made the button impossible to drag in v2.14. Listener
          // receives every move, so dragging works in any direction;
          // a press that barely moves counts as a tap.
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: (e) {
              _snap.stop();
              _pointer = e.pointer;
              _downAt = e.position;
              _downOffset = offset;
              _moved = false;
            },
            onPointerMove: (e) {
              if (e.pointer != _pointer || _downAt == null) return;
              final delta = e.position - _downAt!;
              if (!_moved && delta.distance < 8) return;
              _moved = true;
              setState(() {
                _dragging = true;
                _offset = DraggableMicButton.clampOffset(
                    (_downOffset ?? offset) + delta,
                    area,
                    widget.bottomReserve);
                if (!disableAnimations) _spawnSparkle(_offset!);
              });
            },
            onPointerUp: (e) {
              if (e.pointer != _pointer) return;
              _pointer = null;
              if (!_moved) {
                widget.onTap();
                return;
              }
              final target = DraggableMicButton.snapOffset(
                  _offset ?? offset, area, widget.bottomReserve);
              _save(target, area);
              setState(() => _dragging = false);
              if (disableAnimations) {
                setState(() => _offset = target);
              } else {
                _snapAnim = Tween<Offset>(begin: _offset ?? offset, end: target)
                    .animate(CurvedAnimation(
                        parent: _snap, curve: Curves.easeOutCubic));
                _snap.forward(from: 0);
              }
            },
            onPointerCancel: (e) {
              if (e.pointer == _pointer) {
                _pointer = null;
                setState(() => _dragging = false);
              }
            },
            child: Semantics(
              button: true,
              label: 'Voice entry',
              hint: 'Tap to speak an entry, drag to move this button',
              child: AnimatedScale(
                scale: _dragging && !disableAnimations ? 1.12 : 1,
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 150),
                child: Container(
                  decoration: UiStyleTheme.of(context).isOriginal
                      ? BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .primaryContainer,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primary
                                    .withValues(alpha: _dragging ? .5 : .35),
                                blurRadius: _dragging ? 20 : 14,
                                offset: const Offset(0, 6))
                          ],
                        )
                      : UiStyleTheme.of(context).decoration(
                          Theme.of(context).colorScheme,
                          color:
                              Theme.of(context).colorScheme.primaryContainer,
                          radius: UiStyleTheme.of(context).buttonRadius >= 999
                              ? 999
                              : UiStyleTheme.of(context).buttonRadius,
                          strong: _dragging),
                  child: SizedBox(
                    width: DraggableMicButton.size,
                    height: DraggableMicButton.size,
                    child: Icon(Icons.mic,
                        color:
                            Theme.of(context).colorScheme.onPrimaryContainer),
                  ),
                ),
              ),
            ),
          ),
        ),
      ]);
    });
  }
}

/// One sparkle left behind by the mic while it is dragged.
class MicSparkleParticle {
  final Offset centre;
  final int bornAtMs;
  final int seed;
  const MicSparkleParticle({
    required this.centre,
    required this.bornAtMs,
    required this.seed,
  });
}

/// 7. Sparkle trail: four-point stars that shrink, drift up slightly
/// and fade out over their lifetime. Colours come from the scheme.
class MicSparkleTrailPainter extends CustomPainter {
  final List<MicSparkleParticle> particles;
  final int nowMs;
  final int lifeMs;
  final List<Color> colors;

  const MicSparkleTrailPainter({
    required this.particles,
    required this.nowMs,
    required this.lifeMs,
    required this.colors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final age = ((nowMs - p.bornAtMs) / lifeMs).clamp(0.0, 1.0).toDouble();
      if (age >= 1) continue;
      final opacity = (1 - age) * 0.9;
      final radius = 3 + (1 - age) * 7 + (p.seed % 3);
      final centre = p.centre + Offset(0, -age * 12); // gentle rise
      final paint = Paint()
        ..color = colors[p.seed % colors.length]
            .withValues(alpha: opacity.clamp(0.0, 1.0).toDouble());
      // Four-point star (long points, pinched waist), slowly turning.
      final turn = p.seed * 0.7 + age * 1.2;
      final path = Path();
      for (var i = 0; i < 8; i++) {
        final r = i.isEven ? radius : radius * 0.32;
        final theta = turn + i * math.pi / 4;
        final point =
            centre + Offset(math.cos(theta) * r, math.sin(theta) * r);
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      canvas.drawPath(path..close(), paint);
      canvas.drawCircle(centre, radius * 0.22, paint);
    }
  }

  @override
  bool shouldRepaint(MicSparkleTrailPainter old) =>
      old.nowMs != nowMs ||
      old.particles.length != particles.length ||
      old.colors.toString() != colors.toString();
}
