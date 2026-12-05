import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../core/constants/app_colors.dart';
import '../services/l_gesture_recognizer.dart';

/// Interactive canvas that recognizes a drawn capital 'L' gesture.
class LGesturePad extends StatefulWidget {
  const LGesturePad({
    required this.onRecognized,
    this.onNotRecognized,
    this.title = 'Draw "L" to send SOS',
    this.subtitle = 'Slide down then right in one stroke',
    this.height = 175,
    super.key,
  });

  final VoidCallback onRecognized;
  final VoidCallback? onNotRecognized;
  final String title;
  final String subtitle;
  final double height;

  @override
  State<LGesturePad> createState() => _LGesturePadState();
}

class _LGesturePadState extends State<LGesturePad> {
  final List<Offset> _points = [];
  bool _matched = false;

  void _completeStroke() {
    if (_points.length < 4) {
      setState(() => _points.clear());
      return;
    }
    final isL = LGestureRecognizer.isLetterL(_points);
    if (isL) {
      setState(() => _matched = true);
      widget.onRecognized();
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        if (!mounted) return;
        setState(() {
          _matched = false;
          _points.clear();
        });
      });
    } else {
      widget.onNotRecognized?.call();
      Future<void>.delayed(const Duration(milliseconds: 250), () {
        if (!mounted) return;
        setState(() => _points.clear());
      });
    }
  }

  int? _activePointer;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: widget.height,
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _matched ? AppColors.lightBurgundy : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _matched ? AppColors.burgundy : AppColors.inputBorder,
          width: _matched ? 2 : 1.2,
        ),
      ),
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: <Type, GestureRecognizerFactory>{
          EagerGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                EagerGestureRecognizer.new,
                (instance) {},
              ),
        },
        child: Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (event) {
            if (_activePointer != null) return;
            _activePointer = event.pointer;
            setState(() {
              _matched = false;
              _points
                ..clear()
                ..add(event.localPosition);
            });
          },
          onPointerMove: (event) {
            if (event.pointer != _activePointer) return;
            setState(() {
              _points.add(event.localPosition);
            });
          },
          onPointerUp: (event) {
            if (event.pointer != _activePointer) return;
            _activePointer = null;
            _points.add(event.localPosition);
            _completeStroke();
          },
          onPointerCancel: (event) {
            if (event.pointer != _activePointer) return;
            _activePointer = null;
            _completeStroke();
          },
          child: Stack(
            children: [
              Positioned.fill(
                child: CustomPaint(
                  painter: _LPadPainter(
                    points: List.of(_points),
                    matched: _matched,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _matched ? Icons.check_circle : Icons.gesture_rounded,
                          size: 18,
                          color: AppColors.burgundy,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _matched ? 'L gesture recognized' : widget.title,
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontSize: 15,
                              color: AppColors.burgundy,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.subtitle,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LPadPainter extends CustomPainter {
  _LPadPainter({required this.points, required this.matched});

  final List<Offset> points;
  final bool matched;

  @override
  void paint(Canvas canvas, Size size) {
    // Faint watermark 'L' guide in center-right area so users know the shape.
    final guidePaint = Paint()
      ..color = AppColors.border
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final gx = size.width * 0.44;
    final gyTop = size.height * 0.34;
    final gyBottom = size.height * 0.80;
    final gxRight = size.width * 0.62;
    final guide = Path()
      ..moveTo(gx, gyTop)
      ..lineTo(gx, gyBottom)
      ..lineTo(gxRight, gyBottom);
    canvas.drawPath(guide, guidePaint);

    if (points.length < 2) return;
    final strokePaint = Paint()
      ..color = matched ? AppColors.danger : AppColors.burgundy
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      path.lineTo(points[i].dx, points[i].dy);
    }
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _LPadPainter oldDelegate) =>
      oldDelegate.matched != matched || oldDelegate.points.length != points.length;
}

/// Passive raw-pointer wrapper that detects a drawn 'L' without stealing child button taps.
class PassiveLGestureLayer extends StatefulWidget {
  const PassiveLGestureLayer({
    required this.enabled,
    required this.onRecognized,
    required this.child,
    super.key,
  });

  final bool enabled;
  final VoidCallback onRecognized;
  final Widget child;

  @override
  State<PassiveLGestureLayer> createState() => _PassiveLGestureLayerState();
}

class _PassiveLGestureLayerState extends State<PassiveLGestureLayer> {
  final List<Offset> _points = [];
  int? _activePointer;

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) {
        if (_activePointer != null) return;
        _activePointer = event.pointer;
        _points
          ..clear()
          ..add(event.localPosition);
      },
      onPointerMove: (event) {
        if (event.pointer != _activePointer) return;
        _points.add(event.localPosition);
      },
      onPointerUp: (event) {
        if (event.pointer != _activePointer) return;
        _points.add(event.localPosition);
        _activePointer = null;
        if (LGestureRecognizer.isLetterL(_points)) {
          widget.onRecognized();
        }
        _points.clear();
      },
      onPointerCancel: (event) {
        if (event.pointer != _activePointer) return;
        _activePointer = null;
        _points.clear();
      },
      child: widget.child,
    );
  }
}
