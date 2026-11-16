// E.D. — Collider — Signed: Gemini 4 Argon (2026-10-27)
import 'package:material_ui/material_ui.dart';
import '../../../core/vision/vision_kit.dart';

/// The consensus, first line of the ticker.
/// The score is the only colour; the container is the same word-material glass
/// the tape and the bubbles speak, so nothing is its own decorated island.
class ConsensusRow extends StatelessWidget {
  final String agreementRatio;
  final String summary;
  final bool isGenerating;
  final String? exclusionNote;
  final VoidCallback? onGenerateConsensus;
  final VoidCallback? onTap;

  const ConsensusRow({
    super.key,
    required this.agreementRatio,
    required this.summary,
    this.onGenerateConsensus,
    this.onTap,
    this.isGenerating = false,
    this.exclusionNote,
  });

  @override
  Widget build(BuildContext context) {
    final score = agreementRatio.replaceAll('Consensus', '').trim();
    final m = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(score);
    final double? agree = m == null || int.parse(m.group(2)!) == 0
        ? null
        : int.parse(m.group(1)!) / int.parse(m.group(2)!);
    final Color ink = agree == null
        ? VColors.accentBlue
        : HSVColor.fromAHSV(1, 130 * agree.clamp(0.0, 1.0), 0.72, 1).toColor();
    final note = exclusionNote?.trim() ?? '';
    final showNote = note.isNotEmpty;
    return VPress(
      onTap: onTap ?? onGenerateConsensus,
      child: VAmbientPulse(
        active: isGenerating,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: VColors.fillWords,
            borderRadius: BorderRadius.circular(VRadius.card),
            border: Border.all(color: VColors.rimWords, width: 0.6),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1, right: 10),
                child: Text(
                  agree == null ? '–/–' : score,
                  style: VType.caption(color: ink, weight: FontWeight.w700),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      summary.isNotEmpty
                          ? summary
                          : (isGenerating
                              ? 'Synthesizing multi-model consensus…'
                              : 'Tap to inspect 3D Consensus Galaxy'),
                      maxLines: showNote ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: VType.summary(
                          color: VColors.textPrimary, weight: FontWeight.w500),
                    ),
                    if (showNote) ...[
                      const SizedBox(height: 2),
                      Text(
                        note,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: VType.metaCaption(
                            color: VColors.textSecondary, weight: FontWeight.w500),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The hairline under the consensus: one line of light across the column, fading out at both ends.
class TickerDivider extends StatelessWidget {
  const TickerDivider({super.key});
  @override
  Widget build(BuildContext context) => Container(
        height: 1,
        margin: const EdgeInsets.symmetric(
            horizontal: VRadius.card / 2, vertical: 4),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
              colors: [
                Color(0x00FFFFFF),
                Color(0x24FFFFFF),
                Color(0x24FFFFFF),
                Color(0x00FFFFFF)
              ],
              stops: [0, 0.2, 0.8, 1]),
        ),
      );
}
