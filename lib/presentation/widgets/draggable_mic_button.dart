import 'package:flutter/material.dart';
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
    with SingleTickerProviderStateMixin {
  Offset? _offset; // null until first layout / saved position loads
  (double, double)? _savedFraction;
  bool _dragging = false;
  late final AnimationController _snap;
  Animation<Offset>? _snapAnim;

  @override
  void initState() {
    super.initState();
    _snap = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 240))
      ..addListener(() {
        if (_snapAnim != null) setState(() => _offset = _snapAnim!.value);
      });
    SettingsService.voiceMicPosition().then((pos) {
      if (mounted && pos != null) setState(() => _savedFraction = pos);
    });
  }

  @override
  void dispose() {
    _snap.dispose();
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
      return Stack(children: [
        Positioned(
          left: offset.dx,
          top: offset.dy,
          child: GestureDetector(
            onTap: widget.onTap,
            onPanStart: (_) {
              _snap.stop();
              setState(() {
                _offset = offset;
                _dragging = true;
              });
            },
            onPanUpdate: (d) => setState(() {
              _offset = DraggableMicButton.clampOffset(
                  (_offset ?? offset) + d.delta, area, widget.bottomReserve);
            }),
            onPanEnd: (_) {
              final target = DraggableMicButton.snapOffset(
                  _offset ?? offset, area, widget.bottomReserve);
              _save(target, area);
              setState(() => _dragging = false);
              if (MediaQuery.disableAnimationsOf(context)) {
                setState(() => _offset = target);
              } else {
                _snapAnim = Tween<Offset>(begin: _offset ?? offset, end: target)
                    .animate(CurvedAnimation(
                        parent: _snap, curve: Curves.easeOutCubic));
                _snap.forward(from: 0);
              }
            },
            child: Semantics(
              button: true,
              label: 'Voice entry',
              hint: 'Tap to speak an entry, drag to move this button',
              child: AnimatedScale(
                scale: _dragging ? 1.12 : 1,
                duration: const Duration(milliseconds: 150),
                child: Material(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  shape: const CircleBorder(),
                  elevation: _dragging ? 10 : 6,
                  shadowColor: Colors.black45,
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
