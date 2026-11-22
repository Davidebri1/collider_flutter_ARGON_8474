import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

/// Centralizes flutter_animate chains across Collider Argon 8474 surfaces.
/// Enforces spring realism (Damping 0.75, Stiffness 120, Scale 0.97x) and
/// honors prefers-reduced-motion (MASTER_SPEC Sec 8, R77).
extension SpatialMotionExtensions on Widget {
  /// Window entrance with spring physics (Damping: 0.75, Stiffness: 120, ElasticOutCurve 0.85).
  Widget animateWindowEntrance(BuildContext context, {Duration delay = Duration.zero}) {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced) {
      return animate(delay: delay).fadeIn(duration: 180.ms);
    }
    return animate(delay: delay)
        .fadeIn(duration: 260.ms, curve: Curves.easeOutCubic)
        .scaleXY(
          begin: 0.94,
          end: 1.0,
          duration: 340.ms,
          curve: const ElasticOutCurve(0.85),
        )
        .slideY(
          begin: 0.035,
          end: 0.0,
          duration: 280.ms,
          curve: Curves.easeOutCubic,
        );
  }

  /// Composer dock summon animation (Curves.easeOutBack, scale 0.92 -> 1.0).
  Widget animateComposerSummon(BuildContext context) {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduced) {
      return animate().fadeIn(duration: 150.ms);
    }
    return animate()
        .fadeIn(duration: 220.ms, curve: Curves.easeOut)
        .scaleXY(begin: 0.92, end: 1.0, duration: 280.ms, curve: Curves.easeOutBack)
        .slideY(begin: 0.12, end: 0.0, duration: 260.ms, curve: Curves.easeOutCubic);
  }

  /// Staggered entry for list tiles, app icons, and tabs (28ms delay).
  Widget animateStaggeredItem(BuildContext context, int index) {
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final itemDelay = (index.clamp(0, 12) * 28).ms;
    if (reduced) {
      return animate(delay: itemDelay).fadeIn(duration: 120.ms);
    }
    return animate(delay: itemDelay)
        .fadeIn(duration: 220.ms, curve: Curves.easeOut)
        .slideY(begin: 0.06, end: 0.0, duration: 240.ms, curve: Curves.easeOutCubic);
  }
}

/// Touch press wrapper with 0.97x micro-compression and haptic feedback (ALT-13).
class SpatialPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? tooltip;

  const SpatialPressable({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.tooltip,
  });

  @override
  State<SpatialPressable> createState() => _SpatialPressableState();
}

class _SpatialPressableState extends State<SpatialPressable> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    Widget node = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap?.call();
      },
      onLongPressDown: widget.onLongPress != null
          ? (_) => setState(() => _pressed = true)
          : null,
      onLongPressCancel: widget.onLongPress != null
          ? () => setState(() => _pressed = false)
          : null,
      onLongPressUp: widget.onLongPress != null
          ? () => setState(() => _pressed = false)
          : null,
      onLongPress: widget.onLongPress != null
          ? () {
              HapticFeedback.lightImpact();
              widget.onLongPress?.call();
            }
          : null,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 130),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: _pressed ? 0.90 : 1.0,
          duration: const Duration(milliseconds: 130),
          child: widget.child,
        ),
      ),
    );

    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      node = Tooltip(
        message: widget.tooltip!,
        child: node,
      );
    }
    return node;
  }
}
