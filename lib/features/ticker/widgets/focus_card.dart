// E.D. — Collider — Signed: Gemini 4 Argon (2026-10-27)
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';
import '../../../core/vision/vision_kit.dart';

/// The focused conversation card.
///
/// The card is the focused view of the ticker: the chat as it is, with no header at
/// all — the sender rides in the metadata under each bubble instead. It opens and
/// closes on a spring, rising out of the tab tape below it and sinking back into it,
/// so nothing is ever a separate screen.
class FocusCard extends StatefulWidget {
  final Widget child;
  final Widget? footer;
  final bool open;
  final double width;
  final double maxHeight;
  final EdgeInsetsGeometry padding;
  final Color? fill;

  const FocusCard({
    super.key,
    required this.child,
    required this.open,
    required this.width,
    required this.maxHeight,
    this.footer,
    this.padding = const EdgeInsets.fromLTRB(6, 8, 6, 8),
    this.fill,
  });

  @override
  State<FocusCard> createState() => _FocusCardState();
}

class _FocusCardState extends State<FocusCard> with SingleTickerProviderStateMixin {
  /// Spring: mass 1, stiffness 260, damping 30 — opens with a hair of overshoot.
  static const _open = SpringDescription(mass: 1, stiffness: 260, damping: 30);

  /// Closing is quicker and does not wobble.
  static const _close = SpringDescription(mass: 1, stiffness: 340, damping: 34);

  late final AnimationController _c = AnimationController.unbounded(vsync: this, value: widget.open ? 1 : 0);

  @override
  void didUpdateWidget(FocusCard old) {
    super.didUpdateWidget(old);
    if (widget.open == old.open) return;
    _c.animateWith(
      widget.open
          ? SpringSimulation(_open, 0, 1, 0)
          : SpringSimulation(_close, _c.value.clamp(0.0, 1.0), 0, 0),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final v = _c.value;
        final f = v.clamp(0.0, 1.0);
        if (f <= 0.003) return const SizedBox.shrink();
        final card = SizedBox(
          width: widget.width,
          height: widget.maxHeight,
          child: VGlass(
            radius: VRadius.card,
            material: VMaterial.resting,
            fill: widget.fill ?? const Color(0x33121415),
            padding: widget.padding,
            child: Column(
              mainAxisSize: MainAxisSize.max,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: widget.child),
                if (widget.footer != null) widget.footer!,
              ],
            ),
          ),
        );
        return SizedBox(
          height: widget.maxHeight * f,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.bottomCenter,
              minHeight: 0,
              maxHeight: widget.maxHeight,
              child: Opacity(
                opacity: f,
                child: Transform.translate(
                  offset: Offset(0, 24 * (1 - f)),
                  child: Transform.scale(
                    scale: 0.94 + 0.06 * f,
                    alignment: Alignment.bottomCenter,
                    child: card,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
