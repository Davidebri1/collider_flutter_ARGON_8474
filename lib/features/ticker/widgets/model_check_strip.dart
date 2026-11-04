// Collider — the model selector, inside the ticker.
//
// Which models receive the message is chosen here, not in a side panel. A model
// is switched on by its own checkbox; switched-on models gather at the head of
// the strip, switched-off ones sit after the hairline, dimmed. Selecting never
// opens or closes a conversation — that is the summary's job.
import 'package:material_ui/material_ui.dart';
import '../../../models/model_def.dart';
import '../../../core/vision/vision_kit.dart';

class ModelCheckStrip extends StatelessWidget {
  final List<ModelDef> models;
  final List<String> selectedIds;
  final ValueChanged<String> onToggle;

  const ModelCheckStrip({
    super.key,
    required this.models,
    required this.selectedIds,
    required this.onToggle,
  });

  static const double height = 32;

  @override
  Widget build(BuildContext context) {
    if (models.isEmpty) return const SizedBox.shrink();

    // Switched-on models keep the order they were chosen in, at the front.
    final onModels = [
      for (final id in selectedIds)
        for (final m in models)
          if (m.id == id) m,
    ];
    final offModels = [
      for (final m in models)
        if (!selectedIds.contains(m.id)) m,
    ];
    final all = [...onModels, ...offModels];

    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: all.length,
        separatorBuilder: (_, i) {
          final boundary = onModels.isNotEmpty && offModels.isNotEmpty && i == onModels.length - 1;
          return boundary
              ? Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 7),
                  child: Center(
                    child: Container(width: 0.6, height: 14, color: Colors.white.withValues(alpha: 0.16)),
                  ),
                )
              : const SizedBox(width: 6);
        },
        itemBuilder: (_, i) {
          final m = all[i];
          final on = selectedIds.contains(m.id);
          final c = m.providerColor;
          return VPress(
            onTap: () => onToggle(m.id),
            child: AnimatedOpacity(
              duration: VMotion.base,
              opacity: on ? 1.0 : 0.5,
              child: AnimatedContainer(
                duration: VMotion.base,
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: on ? c.withValues(alpha: 0.16) : const Color(0x14FFFFFF),
                  borderRadius: BorderRadius.circular(VRadius.full),
                  border: Border.all(
                    color: on ? c.withValues(alpha: 0.55) : const Color(0x1AFFFFFF),
                    width: 0.6,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // The toggle itself: a checkbox, filled and ticked when on.
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: on ? c : Colors.transparent,
                        borderRadius: BorderRadius.circular(3.5),
                        border: Border.all(
                          color: on ? c : Colors.white.withValues(alpha: 0.45),
                          width: 1,
                        ),
                      ),
                      child: on
                          ? const Icon(Icons.check_rounded, size: 9, color: Color(0xFF0B0F19))
                          : null,
                    ),
                    const SizedBox(width: 7),
                    Text(
                      m.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: VType.caption(
                        color: on ? VColors.textPrimary : VColors.textSecondary,
                        weight: on ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
