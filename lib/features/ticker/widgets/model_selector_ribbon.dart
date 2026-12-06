import 'package:material_ui/material_ui.dart';

import '../../../core/vision/vision_kit.dart';
import '../../../models/model_def.dart';
import 'unique_summary_ticker.dart';

/// Collapsible model selector ribbon, sitting directly above the composer.
///
/// The ribbon carries the models that will receive the next message. A model
/// excluded by its viewpoint group animates out of the ribbon rather than
/// greying in place, so the active set is always visible at a glance. The
/// ribbon can be opened to show the full roster for the current category, where
/// any model can be toggled directly.
class ModelSelectorRibbon extends StatefulWidget {
  final List<ModelDef> roster;
  final Set<String> selectedIds;
  final Set<String> hiddenIds;
  final Set<String> mutedIds;
  final ValueChanged<String> onToggleModel;

  const ModelSelectorRibbon({
    super.key,
    required this.roster,
    required this.selectedIds,
    this.hiddenIds = const {},
    this.mutedIds = const {},
    required this.onToggleModel,
  });

  @override
  State<ModelSelectorRibbon> createState() => _ModelSelectorRibbonState();
}

class _ModelSelectorRibbonState extends State<ModelSelectorRibbon> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    if (widget.roster.isEmpty) return const SizedBox.shrink();
    final strip = [
      for (final m in widget.roster)
        if (widget.selectedIds.contains(m.id)) m,
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _RibbonChevron(
                open: _open,
                onTap: () => setState(() => _open = !_open),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: SizedBox(
                  height: 22,
                  child: AnimatedSwitcher(
                    duration: VMotion.fast,
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        ...previous,
                        if (current != null) current,
                      ],
                    ),
                    transitionBuilder: (child, animation) => FadeTransition(
                      opacity: animation,
                      child: child,
                    ),
                    child: strip.isEmpty
                        ? Align(
                            key: const ValueKey('no-models'),
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'No models selected',
                              style: VType.geist(
                                9.5,
                                weight: FontWeight.w500,
                                color: VColors.textSecondary,
                                height: 1.1,
                              ),
                            ),
                          )
                        : EdgeFade(
                            key: const ValueKey('model-strip'),
                            axis: Axis.horizontal,
                            fadeHeight: 14,
                            child: SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              physics: const BouncingScrollPhysics(),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  for (final m in widget.roster)
                                    _RibbonBadge(
                                      def: m,
                                      active: !widget.mutedIds.contains(m.id),
                                      hidden: !widget.selectedIds.contains(m.id) ||
                                          widget.hiddenIds.contains(m.id),
                                      onTap: () => widget.onToggleModel(m.id),
                                    ),
                                ],
                              ),
                            ),
                          ),
                  ),
                ),
              ),
            ],
          ),
          AnimatedSwitcher(
            duration: VMotion.fast,
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            layoutBuilder: (current, previous) => Stack(
              alignment: Alignment.topCenter,
              children: [
                ...previous,
                if (current != null) current,
              ],
            ),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, -0.12),
                  end: Offset.zero,
                ).animate(animation),
                child: SizeTransition(
                  sizeFactor: animation,
                  alignment: Alignment.topCenter,
                  child: child,
                ),
              ),
            ),
            child: _open
                ? Padding(
                    key: const ValueKey('roster-open'),
                    padding: const EdgeInsets.only(top: 6),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 104),
                      child: ClipRect(
                        child: Align(
                          alignment: Alignment.topCenter,
                          heightFactor: 1,
                          child: SingleChildScrollView(
                            physics: const BouncingScrollPhysics(),
                            child: Wrap(
                              spacing: 4,
                              runSpacing: 4,
                              children: [
                                for (final m in widget.roster)
                                  _RibbonBadge(
                                    def: m,
                                    active: widget.selectedIds.contains(m.id) &&
                                        !widget.hiddenIds.contains(m.id) &&
                                        !widget.mutedIds.contains(m.id),
                                    hidden: false,
                                    onTap: () => widget.onToggleModel(m.id),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : const SizedBox.shrink(key: ValueKey('roster-closed')),
          ),
        ],
      ),
    );
  }
}

class _RibbonChevron extends StatelessWidget {
  final bool open;
  final VoidCallback onTap;

  const _RibbonChevron({required this.open, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return VPress(
      onTap: onTap,
      tooltip: open ? 'Hide models' : 'Show models',
      child: AnimatedContainer(
        duration: VMotion.fast,
        curve: Curves.easeOutCubic,
        width: 20,
        height: 20,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: open ? const Color(0x26FFFFFF) : const Color(0x14FFFFFF),
          border: Border.all(color: const Color(0x2EFFFFFF), width: 0.6),
        ),
        child: AnimatedRotation(
          duration: VMotion.fast,
          curve: Curves.easeOutCubic,
          turns: open ? 0.5 : 0,
          child: const Icon(Icons.keyboard_arrow_up_rounded, size: 13, color: Colors.white),
        ),
      ),
    );
  }
}

/// A miniature colored model badge. The badge shrinks and fades out when the
/// model is excluded by its group, so removal reads as an action rather than a
/// state change.
class _RibbonBadge extends StatelessWidget {
  final ModelDef def;
  final bool active;
  final bool hidden;
  final VoidCallback onTap;

  const _RibbonBadge({
    required this.def,
    required this.active,
    required this.hidden,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hue = def.providerColor;
    final name = modelShortBadge(def);
    final badge = VPress(
      onTap: hidden ? null : onTap,
      tooltip: def.label,
      child: AnimatedContainer(
        duration: VMotion.fast,
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        margin: const EdgeInsets.only(right: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(VRadius.full),
          color: Color.alphaBlend(hue.withValues(alpha: active ? 0.30 : 0.12), const Color(0x2E121622)),
          border: Border.all(
            color: hue.withValues(alpha: active ? 0.85 : 0.28),
            width: active ? 0.85 : 0.55,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 4.5,
              height: 4.5,
              margin: const EdgeInsets.only(right: 3.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: hue.withValues(alpha: active ? 1.0 : 0.5),
              ),
            ),
            AnimatedDefaultTextStyle(
              duration: VMotion.fast,
              curve: Curves.easeOutCubic,
              style: VType.geist(
                9.2,
                weight: active ? FontWeight.w700 : FontWeight.w500,
                color: active ? Colors.white : VColors.textSecondary,
                height: 1.1,
              ),
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );

    return AnimatedSize(
      duration: VMotion.fast,
      curve: Curves.easeOutCubic,
      alignment: Alignment.centerLeft,
      child: SizedBox(
        width: hidden ? 0 : null,
        height: hidden ? 0 : null,
        child: AnimatedOpacity(
          duration: VMotion.fast,
          curve: Curves.easeOutCubic,
          opacity: hidden ? 0.0 : (active ? 1.0 : 0.42),
          child: badge,
        ),
      ),
    );
  }
}
