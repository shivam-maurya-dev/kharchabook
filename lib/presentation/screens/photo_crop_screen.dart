import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Crop a picked photo to a square (shown as a circle on Home).
///
/// Drag to move, pinch to zoom. The part inside the circle frame is
/// rendered to a 512x512 PNG with dart:ui — no extra native
/// dependency. Pops with the PNG bytes, or null on Cancel.
class PhotoCropScreen extends StatefulWidget {
  final String imagePath;
  const PhotoCropScreen({super.key, required this.imagePath});

  @override
  State<PhotoCropScreen> createState() => _PhotoCropScreenState();
}

class _PhotoCropScreenState extends State<PhotoCropScreen> {
  ui.Image? _image;
  double _scale = 1.0; // user zoom on top of the cover-fit scale
  Offset _offset = Offset.zero; // pan, in screen pixels
  double _startScale = 1.0;
  Offset _startOffset = Offset.zero;
  Offset _startFocal = Offset.zero;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final bytes = await File(widget.imagePath).readAsBytes();
      final image = await decodeImageFromList(bytes);
      if (mounted) setState(() => _image = image);
    } catch (_) {
      if (mounted) Navigator.pop(context);
    }
  }

  /// Clamp pan so the image always covers the square frame.
  Offset _clampOffset(Offset offset, double frame, double baseScale) {
    final img = _image!;
    final w = img.width * baseScale * _scale;
    final h = img.height * baseScale * _scale;
    final maxX = math.max(0.0, (w - frame) / 2);
    final maxY = math.max(0.0, (h - frame) / 2);
    return Offset(
      offset.dx.clamp(-maxX, maxX).toDouble(),
      offset.dy.clamp(-maxY, maxY).toDouble(),
    );
  }

  Future<void> _done(double frame, double baseScale) async {
    final img = _image;
    if (img == null || _saving) return;
    setState(() => _saving = true);
    try {
      final totalScale = baseScale * _scale;
      // Frame top-left relative to the image top-left, in image px.
      final srcLeft =
          (img.width * totalScale - frame) / 2 / totalScale - _offset.dx / totalScale;
      final srcTop =
          (img.height * totalScale - frame) / 2 / totalScale - _offset.dy / totalScale;
      final srcSize = frame / totalScale;
      final src = Rect.fromLTWH(
        srcLeft.clamp(0, img.width - srcSize).toDouble(),
        srcTop.clamp(0, img.height - srcSize).toDouble(),
        srcSize,
        srcSize,
      );
      const out = 512.0;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawImageRect(
        img,
        src,
        const Rect.fromLTWH(0, 0, out, out),
        Paint()..filterQuality = FilterQuality.high,
      );
      final cropped = await recorder.endRecording().toImage(512, 512);
      final data = await cropped.toByteData(format: ui.ImageByteFormat.png);
      if (!mounted) return;
      Navigator.pop<Uint8List>(context, data?.buffer.asUint8List());
    } catch (_) {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final img = _image;
    return Scaffold(
      appBar: AppBar(title: const Text('Crop photo')),
      body: img == null
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(builder: (context, constraints) {
              final frame =
                  math.min(constraints.maxWidth, constraints.maxHeight - 140) - 48;
              final baseScale = frame / math.min(img.width, img.height);
              final displayW = img.width * baseScale * _scale;
              final displayH = img.height * baseScale * _scale;
              return Column(children: [
                const Padding(
                  padding: EdgeInsets.fromLTRB(24, 16, 24, 8),
                  child: Text(
                    'Drag to move, pinch to zoom. '
                    'The part inside the circle will be your photo.',
                    textAlign: TextAlign.center,
                  ),
                ),
                Expanded(
                  child: Center(
                    child: GestureDetector(
                      onScaleStart: (d) {
                        _startScale = _scale;
                        _startOffset = _offset;
                        _startFocal = d.focalPoint;
                      },
                      onScaleUpdate: (d) {
                        setState(() {
                          _scale = (_startScale * d.scale).clamp(1.0, 4.0);
                          _offset = _clampOffset(
                            _startOffset + (d.focalPoint - _startFocal),
                            frame,
                            baseScale,
                          );
                        });
                      },
                      child: SizedBox(
                        width: frame,
                        height: frame,
                        child: Stack(children: [
                          ClipRect(
                            child: OverflowBox(
                              maxWidth: double.infinity,
                              maxHeight: double.infinity,
                              child: Transform.translate(
                                offset: _offset,
                                child: RawImage(
                                  image: img,
                                  width: displayW,
                                  height: displayH,
                                  fit: BoxFit.fill,
                                ),
                              ),
                            ),
                          ),
                          // Dim outside the circle + circle guide.
                          IgnorePointer(
                            child: CustomPaint(
                              size: Size(frame, frame),
                              painter: _CircleGuidePainter(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    child: Row(children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed:
                              _saving ? null : () => Navigator.pop(context),
                          child: const Text('Cancel'),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: FilledButton(
                          onPressed:
                              _saving ? null : () => _done(frame, baseScale),
                          child: Text(_saving ? 'Saving…' : 'Done'),
                        ),
                      ),
                    ]),
                  ),
                ),
              ]);
            }),
    );
  }
}

class _CircleGuidePainter extends CustomPainter {
  final Color color;
  const _CircleGuidePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final circle = Path()
      ..addOval(rect.deflate(1));
    final outside = Path.combine(
      PathOperation.difference,
      Path()..addRect(rect),
      circle,
    );
    canvas.drawPath(
        outside, Paint()..color = Colors.black.withValues(alpha: 0.45));
    canvas.drawCircle(
      size.center(Offset.zero),
      size.width / 2 - 1,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_CircleGuidePainter old) => old.color != color;
}
