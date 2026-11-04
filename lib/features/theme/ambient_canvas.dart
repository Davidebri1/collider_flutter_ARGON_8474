import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// The canvas the app opens on when no wallpaper has been chosen.
///
/// It is not a picture and it is not a theme in the store — it is the app's own
/// light: a neutral graphite field with a few slow, coloured sources drifting
/// behind the glass. Nothing here was picked on the user's behalf, and no fill
/// paints one blue over the whole surface (D80).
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

    // The base field: graphite, top to bottom. Deliberately without a hue.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF191A1E), Color(0xFF101114), Color(0xFF0A0A0C)],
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
    light(
      Offset(w * (0.26 + 0.07 * math.sin(p)), h * (0.28 + 0.05 * math.cos(p * 0.8))),
      w * 0.95,
      const Color(0xFF3E7BFF),
      0.26,
    );
    light(
      Offset(w * (0.82 + 0.06 * math.cos(p * 0.7)), h * (0.60 + 0.06 * math.sin(p))),
      w * 0.78,
      const Color(0xFF2FC7A8),
      0.17,
    );
    light(
      Offset(w * (0.42 + 0.08 * math.sin(p * 1.3 + 2)), h * (0.88 + 0.04 * math.cos(p * 1.1))),
      w * 0.82,
      const Color(0xFFE0A45C),
      0.13,
    );

    // A cool sheen from the top left, so the glass has something to catch.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0x16FFFFFF), Color(0x00FFFFFF)],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _AmbientPainter old) => old.t != t;
}
