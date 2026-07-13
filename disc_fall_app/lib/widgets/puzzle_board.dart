import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/puzzle_engine.dart';

class PuzzleBoard extends StatefulWidget {
  const PuzzleBoard({
    super.key,
    required this.engine,
    required this.onRotated,
  });

  final PuzzleEngine engine;
  final VoidCallback onRotated;

  @override
  State<PuzzleBoard> createState() => _PuzzleBoardState();
}

class _PuzzleBoardState extends State<PuzzleBoard>
    with TickerProviderStateMixin {
  int? _activeRing;
  double _dragAngle = 0.0;
  double _startAngle = 0.0;
  Offset? _center;
  double? _size;

  // Per-ring smooth rotation offset in radians (visual only, snapping happens on release).
  late List<double> _visualOffsets;

  AnimationController? _snapController;
  double _snapFrom = 0;
  double _snapTo = 0;

  @override
  void initState() {
    super.initState();
    _resetVisual();
  }

  @override
  void didUpdateWidget(covariant PuzzleBoard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.engine != oldWidget.engine ||
        widget.engine.ringCount != _visualOffsets.length) {
      _resetVisual();
    }
  }

  void _resetVisual() {
    _visualOffsets =
        List<double>.filled(widget.engine.ringCount, 0.0, growable: false);
    _activeRing = null;
  }

  @override
  void dispose() {
    _snapController?.dispose();
    super.dispose();
  }

  int _pickRing(Offset local) {
    if (_center == null || _size == null) return 0;
    final double dx = local.dx - _center!.dx;
    final double dy = local.dy - _center!.dy;
    final double dist = math.sqrt(dx * dx + dy * dy);
    return _ringForRadius(dist);
  }

  int _ringForRadius(double dist) {
    final int rings = widget.engine.ringCount;
    final double outer = _outerRadius();
    final double inner = _innerRadius();
    if (dist < inner) {
      return rings - 1;
    }
    if (dist > outer) {
      return 0;
    }
    final double ringStep = (outer - inner) / rings;
    final int idx = ((outer - dist) / ringStep).floor();
    return idx.clamp(0, rings - 1);
  }

  double _outerRadius() => (_size ?? 300) * 0.48;
  double _innerRadius() => (_size ?? 300) * 0.14;

  double _angleFromCenter(Offset local) {
    final double dx = local.dx - _center!.dx;
    final double dy = local.dy - _center!.dy;
    return math.atan2(dy, dx);
  }

  void _onPanStart(DragStartDetails details) {
    if (_snapController?.isAnimating ?? false) return;
    _center = Offset((_size ?? 300) / 2, (_size ?? 300) / 2);
    final Offset local = details.localPosition;
    _activeRing = _pickRing(local);
    _startAngle = _angleFromCenter(local);
    _dragAngle = 0.0;
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (_activeRing == null) return;
    final double a = _angleFromCenter(details.localPosition);
    double delta = a - _startAngle;
    while (delta > math.pi) delta -= math.pi * 2;
    while (delta < -math.pi) delta += math.pi * 2;
    _dragAngle = delta;
    setState(() {
      _visualOffsets[_activeRing!] = delta;
    });
  }

  void _onPanEnd(DragEndDetails details) {
    final int? ring = _activeRing;
    _activeRing = null;
    if (ring == null) return;

    final double slotAngle = (2 * math.pi) / widget.engine.slotsPerRing;
    final double raw = _dragAngle;
    final int steps = (raw / slotAngle).round();

    // Snap animation from current visual to the final snapped angle.
    _snapController?.dispose();
    _snapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
    );
    _snapFrom = raw;
    _snapTo = steps * slotAngle;

    _snapController!.addListener(() {
      final double t = Curves.easeOutCubic.transform(_snapController!.value);
      if (!mounted) return;
      setState(() {
        _visualOffsets[ring] = _snapFrom + (_snapTo - _snapFrom) * t;
      });
    });

    _snapController!.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed) {
        if (!mounted) return;
        setState(() {
          _visualOffsets[ring] = 0.0;
        });
        if (steps != 0) {
          widget.engine.rotateRing(ring, steps);
          widget.onRotated();
        }
      }
    });

    _snapController!.forward();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext ctx, BoxConstraints c) {
        _size = math.min(c.maxWidth, c.maxHeight);
        _center = Offset(_size! / 2, _size! / 2);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: _onPanStart,
          onPanUpdate: _onPanUpdate,
          onPanEnd: _onPanEnd,
          child: Stack(
            fit: StackFit.expand,
            children: <Widget>[
              // Empty puzzle base image as a subtle backdrop.
              Padding(
                padding: EdgeInsets.all(_size! * 0.02),
                child: Opacity(
                  opacity: 0.35,
                  child: Image.asset(
                    'assets/empty_circular_puzzle_asset.webp',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
              CustomPaint(
                painter: _BoardPainter(
                  engine: widget.engine,
                  visualOffsets: _visualOffsets,
                  activeRing: _activeRing,
                ),
              ),
              // Center hub decoration.
              Center(
                child: SizedBox(
                  width: _innerRadius() * 1.9,
                  height: _innerRadius() * 1.9,
                  child: Image.asset(
                    'assets/circular_hub_asset.webp',
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter({
    required this.engine,
    required this.visualOffsets,
    required this.activeRing,
  });

  final PuzzleEngine engine;
  final List<double> visualOffsets;
  final int? activeRing;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double outer = size.width * 0.48;
    final double inner = size.width * 0.14;
    final int rings = engine.ringCount;
    final double ringStep = (outer - inner) / rings;

    // Draw target column indicator (top vertical band).
    final Paint targetBandPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[
          Color(0x66FF3D9A),
          Color(0x22FF3D9A),
          Color(0x00FF3D9A),
        ],
      ).createShader(
        Rect.fromLTWH(
          center.dx - size.width * 0.08,
          center.dy - outer - 12,
          size.width * 0.16,
          outer + 12,
        ),
      );

    final Path targetPath = Path()
      ..moveTo(center.dx - size.width * 0.055, center.dy - outer - 8)
      ..lineTo(center.dx + size.width * 0.055, center.dy - outer - 8)
      ..lineTo(center.dx + size.width * 0.02, center.dy - inner)
      ..lineTo(center.dx - size.width * 0.02, center.dy - inner)
      ..close();
    canvas.drawPath(targetPath, targetBandPaint);

    // Ring track backgrounds.
    for (int r = 0; r < rings; r++) {
      final double ringRadius = outer - ringStep * (r + 0.5);
      final double thickness = ringStep * 0.86;

      final Paint trackPaint = Paint()
        ..color = const Color(0x66000A20)
        ..style = PaintingStyle.stroke
        ..strokeWidth = thickness;
      canvas.drawCircle(center, ringRadius, trackPaint);

      final Paint outlinePaint = Paint()
        ..color = (activeRing == r)
            ? const Color(0xFFFF3D9A).withOpacity(0.9)
            : const Color(0xFF7B1FA2).withOpacity(0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6;
      canvas.drawCircle(center, ringRadius + thickness / 2, outlinePaint);
      canvas.drawCircle(center, ringRadius - thickness / 2, outlinePaint);
    }

    // Balls.
    final double slotAngle = 2 * math.pi / engine.slotsPerRing;
    final double ballRadius = ringStep * 0.34;

    for (int r = 0; r < rings; r++) {
      final double ringRadius = outer - ringStep * (r + 0.5);
      final double offset = (r < visualOffsets.length) ? visualOffsets[r] : 0.0;

      for (int s = 0; s < engine.slotsPerRing; s++) {
        // Slot 0 is at the top (angle -pi/2). Increase clockwise.
        final double angle = -math.pi / 2 + s * slotAngle + offset;
        final Offset pos = Offset(
          center.dx + ringRadius * math.cos(angle),
          center.dy + ringRadius * math.sin(angle),
        );
        final Color color = engine.slotColor(r, s);
        _drawBall(canvas, pos, ballRadius, color);
      }
    }

    // Top target arrow.
    final Paint markerFill = Paint()..color = const Color(0xFFFF3D9A);
    final Path arrow = Path()
      ..moveTo(center.dx, center.dy - outer - 14)
      ..lineTo(center.dx - 10, center.dy - outer - 28)
      ..lineTo(center.dx + 10, center.dy - outer - 28)
      ..close();
    canvas.drawPath(arrow, markerFill);
  }

  void _drawBall(Canvas canvas, Offset c, double r, Color color) {
    final Paint shadowPaint = Paint()
      ..color = Colors.black.withOpacity(0.55)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawCircle(c.translate(0, 2), r * 0.95, shadowPaint);

    final Paint glowPaint = Paint()
      ..color = color.withOpacity(0.55)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8);
    canvas.drawCircle(c, r * 1.1, glowPaint);

    final Paint ballPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.3, -0.3),
        radius: 0.95,
        colors: <Color>[
          Color.lerp(Colors.white, color, 0.15)!,
          color,
          Color.lerp(color, Colors.black, 0.55)!,
        ],
        stops: const <double>[0.0, 0.55, 1.0],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    canvas.drawCircle(c, r, ballPaint);

    final Paint highlightPaint = Paint()
      ..color = Colors.white.withOpacity(0.55);
    canvas.drawCircle(
      c.translate(-r * 0.3, -r * 0.35),
      r * 0.25,
      highlightPaint,
    );

    final Paint outlinePaint = Paint()
      ..color = Colors.black.withOpacity(0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    canvas.drawCircle(c, r, outlinePaint);
  }

  @override
  bool shouldRepaint(covariant _BoardPainter oldDelegate) {
    return oldDelegate.engine != engine ||
        oldDelegate.visualOffsets != visualOffsets ||
        oldDelegate.activeRing != activeRing;
  }
}
