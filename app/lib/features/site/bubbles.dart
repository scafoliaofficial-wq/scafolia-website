import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../shared/motion.dart';

/// A few air bubbles drifting up over a tank photo, then gone. Plays once, so
/// it never distracts from reading or keeps the device busy. Decorative:
/// ignored by pointers and screen readers, and off with reduced motion.
class Bubbles extends StatefulWidget {
  const Bubbles({super.key, this.count = 26});
  final int count;

  @override
  State<Bubbles> createState() => _BubblesState();
}

class _BubblesState extends State<Bubbles> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 16),
  );
  late final List<_Bubble> _bubbles = _make(widget.count);

  static List<_Bubble> _make(int n) {
    final r = math.Random(7);
    return [
      for (var i = 0; i < n; i++)
        _Bubble(
          x: r.nextDouble(),
          radius: 1.5 + r.nextDouble() * r.nextDouble() * 7,
          start: r.nextDouble() * 0.55,
          span: 0.3 + r.nextDouble() * 0.15,
          phase: r.nextDouble() * math.pi * 2,
        ),
    ];
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _c.value = 1;
    } else if (!_c.isAnimating && !_c.isCompleted) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _BubblePainter(_c, _bubbles),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}

class _Bubble {
  const _Bubble({
    required this.x,
    required this.radius,
    required this.start,
    required this.span,
    required this.phase,
  });

  /// Position across the width, 0 to 1.
  final double x;
  final double radius;

  /// When it leaves the bottom and how long it rises, as parts of the whole.
  final double start;
  final double span;
  final double phase;
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.time, this.bubbles) : super(repaint: time);
  final Animation<double> time;
  final List<_Bubble> bubbles;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final fill = Paint();
    for (final b in bubbles) {
      final p = (time.value - b.start) / b.span;
      if (p <= 0 || p >= 1) continue;
      final alpha = math.sin(p * math.pi);
      final center = Offset(
        b.x * size.width + math.sin(p * 9 + b.phase) * 8,
        size.height * (1 - p),
      );
      ring.color = Colors.white.withValues(alpha: 0.55 * alpha);
      fill.color = Colors.white.withValues(alpha: 0.10 * alpha);
      canvas
        ..drawCircle(center, b.radius, fill)
        ..drawCircle(center, b.radius, ring);
      // The small highlight that makes a circle read as a bubble.
      fill.color = Colors.white.withValues(alpha: 0.7 * alpha);
      canvas.drawCircle(
        center.translate(-b.radius * 0.35, -b.radius * 0.35),
        b.radius * 0.2,
        fill,
      );
    }
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.bubbles != bubbles;
}
