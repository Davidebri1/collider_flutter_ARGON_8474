import 'package:flutter/material.dart';

import '../vision/vision_kit.dart';

/// A temporary overlay is brought in and taken out with motion - it never
/// teleports. The child stays mounted through the exit so the panel can
/// finish its animation before it is dropped, and the panel itself is never
/// rebuilt when the state behind it changes.
class OverlayReveal extends StatefulWidget {
  final bool visible;
  final Widget child;
  final VoidCallback? onExited;
  final Alignment origin;

  const OverlayReveal({
    super.key,
    required this.visible,
    required this.child,
    this.onExited,
    this.origin = Alignment.center,
  });

  @override
  State<OverlayReveal> createState() => _OverlayRevealState();
}

class _OverlayRevealState extends State<OverlayReveal> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: VMotion.base,
    value: widget.visible ? 1 : 0,
  );

  late final Animation<double> _t = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );

  @override
  void initState() {
    super.initState();
    if (widget.visible) {
      // Enter with motion rather than appearing fully formed.
      _c.value = 0;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _c.forward();
      });
    }
  }

  @override
  void didUpdateWidget(covariant OverlayReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible == oldWidget.visible) return;
    if (widget.visible) {
      _c.forward();
    } else {
      _c.reverse().whenCompleteOrCancel(() {
        if (mounted && !widget.visible) widget.onExited?.call();
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _t,
      builder: (_, child) => Opacity(
        opacity: _t.value,
        child: Transform.translate(
          offset: Offset(0, (1 - _t.value) * 12),
          child: Transform.scale(
            scale: 0.97 + (0.03 * _t.value),
            alignment: widget.origin,
            child: child,
          ),
        ),
      ),
      child: widget.child,
    );
  }
}
