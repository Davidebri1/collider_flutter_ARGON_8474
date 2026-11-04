import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The canvas the app opens on when no wallpaper has been chosen.
///
/// It is not a picture and it is not a theme in the store — it is the app's own
/// light: a neutral graphite field with a few slow, warm and cool sources
/// drifting behind the glass. Nothing here was picked on the user's behalf, and
/// no single hue is allowed to paint the whole field (D80).
class AmbientCanvas extends StatefulWidget {
  const AmbientCanvas({super.key});

  @override
  State<AmbientCanvas> createState() => _AmbientCanvasState();
}

class _AmbientCanvasState extends State<AmbientCanvas> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 90))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, __) => CustomPaint(
          painter: _AmbientPainter(_c.value),
          size: Size.infinite,
          isComplex: true,
        ),
      ),
    );
  }
}

class _AmbientPainter extends CustomPainter {
  final double t;
  _AmbientPainter(this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final w = size.width;
    final h = size.height;

    // The base field: graphite, top to bottom. Deliberately without a hue, and
    // warm enough that nothing on screen reads as a blue wash.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1B1B1D), Color(0xFF121213), Color(0xFF0B0B0C)],
          stops: [0.0, 0.55, 1.0],
        ).createShader(rect),
    );

    void light(Offset centre, double radius, Color colour, double alpha) {
      canvas.drawCircle(
        centre,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [colour.withValues(alpha: alpha), colour.withValues(alpha: 0)],
          ).createShader(Rect.fromCircle(center: centre, radius: radius)),
      );
    }

    final p = t * 2 * math.pi;

    // Warm light first and largest: the field's own warmth.
    light(
      Offset(w * (0.72 + 0.07 * math.cos(p * 0.8)), h * (0.24 + 0.05 * math.sin(p))),
      w * 0.62,
      const Color(0xFFE8A24E),
      0.11,
    );
    light(
      Offset(w * (0.30 + 0.08 * math.sin(p * 1.2 + 1)), h * (0.86 + 0.04 * math.cos(p * 0.9))),
      w * 0.58,
      const Color(0xFFC97A3C),
      0.09,
    );

    // Cool light, smaller and dimmer, so the field never turns blue.
    light(
      Offset(w * (0.18 + 0.06 * math.sin(p * 0.7 + 2)), h * (0.46 + 0.05 * math.cos(p * 1.1))),
      w * 0.40,
      const Color(0xFF3E7BFF),
      0.07,
    );
    light(
      Offset(w * (0.86 + 0.05 * math.cos(p * 1.3)), h * (0.72 + 0.05 * math.sin(p * 0.6))),
      w * 0.34,
      const Color(0xFF2FC7A8),
      0.06,
    );

    // A soft sheen from the top left, so the glass has something to catch.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x12FFFFFF), Color(0x00FFFFFF)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter old) => old.t != t;
}
