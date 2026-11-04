// Collider — the model selector, inside the ticker.
//
// Which models receive the message is chosen here, not in a side panel. The row
// carries only what is switched on — three names at most — plus one opener for
// the full list. It is deliberately narrow: a floating surface states its
// selection and stops, rather than laying a scrolling strip across the card.
// Selecting never opens a conversation; that is the tape summary's job.
import 'package:material_ui/material_ui.dart';
import '../../../models/model_def.dart';
import '../../../core/vision/vision_kit.dart';

class ModelCheckStrip extends StatelessWidget {
  final List<ModelDef> models;
  final List<String> selectedIds;
  final ValueChanged<String> onToggle;

  /// Opens the full model list to switch more on.
  final VoidCallback? onOpenList;

  const ModelCheckStrip({
    super.key,
    required this.models,
    required this.selectedIds,
    required this.onToggle,
    this.onOpenList,
  });

  static const double height = 26;

  @override
  Widget build(BuildContext context) {
    if (models.isEmpty) return const SizedBox.shrink();

    final chosen = [
      for (final id in selectedIds)
        for (final m in models)
          if (m.id == id) m,
    ];
    if (chosen.isEmpty) return const SizedBox.shrink();

    final shown = chosen.take(3).toList();
    final hidden = chosen.length - shown.length;

    return SizedBox(
      height: height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final m in shown) ...[
            _Chip(
              label: m.label,
              color: m.providerColor,
              on: true,
              onTap: () => onToggle(m.id),
            ),
            const SizedBox(width: 5),
          ],
          _Chip(
            label: hidden > 0 ? '+$hidden' : '+',
            color: VColors.textSecondary,
            on: false,
            onTap: onOpenList,
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color color;
  final bool on;
  final VoidCallback? onTap;

  const _Chip({
    required this.label,
    required this.color,
    required this.on,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return VPress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: on ? color.withValues(alpha: 0.14) : const Color(0x0DFFFFFF),
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(
            color: on ? color.withValues(alpha: 0.5) : const Color(0x1FFFFFFF),
            width: 0.6,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The toggle itself: a checkbox, filled and ticked when on.
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: on ? color : Colors.transparent,
                borderRadius: BorderRadius.circular(3),
                border: Border.all(
                  color: on ? color : Colors.white.withValues(alpha: 0.4),
                  width: 1,
                ),
              ),
              child: on
                  ? const Icon(Icons.check_rounded, size: 8, color: Color(0xFF0B0F19))
                  : null,
            ),
            const SizedBox(width: 6),
            Text(
              label,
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
    );
  }
}
