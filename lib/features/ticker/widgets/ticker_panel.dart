// E.D. — Collider — Signed: Gemini 4 Argon (2026-10-27)
import 'package:material_ui/material_ui.dart';
import '../../../models/model_def.dart';
import '../../../models/ticker_item.dart';
import '../../../core/vision/vision_kit.dart';
import 'model_conveyor.dart';

/// One glass panel, two halves.
///
/// Closed, it is the tape: the model conveyor, full width. Opened, the conveyor
/// keeps its left edge and gives up half its width, and a model's whole
/// conversation draws out beside it under the same glass — one material, split
/// by a hairline, not a second card stacked on the first.
///
/// Nothing here takes part in the workspace's layout. The panel is drawn over
/// the resting plane, anchored to a bottom-left corner the workspace measures,
/// so the composer under it and the wallpaper behind it never move.
class TickerPanel extends StatefulWidget {
  /// The category name and its swipe target, above the conveyor.
  final Widget header;

  final List<TickerItem> items;
  final List<ModelDef> available;
  final String? focusedId;

  /// The model whose conversation is open, or null when the panel is closed.
  final TickerItem? openItem;

  /// Closed geometry: exactly the slot the workspace reserves for the tape.
  final double restingWidth;
  final double restingPanelHeight;
  final double restingLeft;

  /// Open geometry: the conveyor's new width, and the panel's whole width.
  final double openRailWidth;
  final double openWidth;
  final double openHeight;
  final double openLeft;

  final Widget Function(TickerItem item) conversation;

  final ValueChanged<TickerItem> onOpen;
  final ValueChanged<ModelDef> onAdd;
  final ValueChanged<String> onRemove;
  final ValueChanged<String>? onHistory;

  const TickerPanel({
    super.key,
    required this.header,
    required this.items,
    required this.available,
    required this.openItem,
    required this.restingWidth,
    required this.restingPanelHeight,
    required this.restingLeft,
    required this.openRailWidth,
    required this.openWidth,
    required this.openHeight,
    required this.openLeft,
    required this.conversation,
    required this.onOpen,
    required this.onAdd,
    required this.onRemove,
    this.focusedId,
    this.onHistory,
  });

  /// The height of the category line inside the panel.
  static const double headHeight = 24;

  /// The panel's exact height when closed, so the workspace can reserve it.
  static double restingHeightOf(
          {required int selected, required int available}) =>
      headHeight +
      ModelConveyor.restingHeight(selected: selected, available: available);

  @override
  State<TickerPanel> createState() => _TickerPanelState();
}

class _TickerPanelState extends State<TickerPanel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 460),
    reverseDuration: const Duration(milliseconds: 360),
  );
  late final Animation<double> _ease = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutExpo,
    reverseCurve: Curves.easeOutCubic,
  );

  /// The conversation stays mounted while the panel closes, so the close is the
  /// open played backwards rather than a hole that fills with nothing.
  TickerItem? _shown;

  @override
  void initState() {
    super.initState();
    _shown = widget.openItem;
    if (widget.openItem != null) _c.value = 1;
  }

  @override
  void didUpdateWidget(TickerPanel old) {
    super.didUpdateWidget(old);
    final now = widget.openItem;
    if (now != null) {
      _shown = now;
      if (old.openItem == null && _c.value < 1) _c.forward();
    } else if (old.openItem != null) {
      _c.reverse();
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
      animation: _ease,
      builder: (context, _) {
        final t = _ease.value.clamp(0.0, 1.0);
        final railWidth = widget.restingWidth +
            (widget.openRailWidth - widget.restingWidth) * t;
        final convWidth = (widget.openWidth - widget.openRailWidth - 1) * t;
        final width = railWidth + (convWidth > 0 ? 1 + convWidth : 0);
        final height = widget.restingPanelHeight +
            (widget.openHeight - widget.restingPanelHeight) * t;
        final shown = _shown;

        final left =
            widget.restingLeft + (widget.openLeft - widget.restingLeft) * t;
        return Padding(
          padding: EdgeInsets.only(left: left),
          child: SizedBox(
            width: width,
            height: height,
            child: VGlass(
              material: VMaterial.resting,
              radius: VRadius.card,
              padding: EdgeInsets.zero,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: railWidth,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        widget.header,
                        Expanded(
                          child: ModelConveyor(
                            items: widget.items,
                            available: widget.available,
                            focusedId: widget.focusedId,
                            onOpen: widget.onOpen,
                            onAdd: widget.onAdd,
                            onRemove: widget.onRemove,
                            onHistory: widget.onHistory,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (convWidth > 0 && shown != null) ...[
                    SizedBox(
                      width: 1,
                      child: Opacity(opacity: t, child: const _PanelRule()),
                    ),
                    SizedBox(
                      width: convWidth,
                      child: ClipRect(
                        // The conversation is laid out once, at the width it will
                        // hold when fully open, and only its window widens. Text
                        // never reflows on the way out, so nothing jitters.
                        child: OverflowBox(
                          alignment: Alignment.centerLeft,
                          minWidth: widget.openWidth - widget.openRailWidth - 1,
                          maxWidth: widget.openWidth - widget.openRailWidth - 1,
                          child: Opacity(
                            opacity: t,
                            child: Transform.translate(
                              offset: Offset(18 * (1 - t), 0),
                              child: widget.conversation(shown),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The one hairline between the conveyor and the conversation.
class _PanelRule extends StatelessWidget {
  const _PanelRule();

  @override
  Widget build(BuildContext context) => const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0x00FFFFFF),
              Color(0x26FFFFFF),
              Color(0x26FFFFFF),
              Color(0x0DFFFFFF),
            ],
            stops: [0, 0.12, 0.86, 1],
          ),
        ),
      );
}
