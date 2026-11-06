import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import '../../../core/vision/vision_kit.dart';
import 'model_pill.dart';

/// Spatial Consensus Synthesis Crown — visually distinct from individual [ModelPill] rows.
/// Uses an elevated iridescent glass header treatment with a radial agreement gauge,
/// `CONSENSUS` micro-caps overline, and synthesis typography. Shows zero placeholder filler text.
class ConsensusRow extends StatelessWidget {
  final String agreementRatio;
  final String summary;
  final bool isGenerating;
  final VoidCallback? onGenerateConsensus;
  final VoidCallback? onTap;

  const ConsensusRow({
    super.key,
    required this.agreementRatio,
    required this.summary,
    this.onGenerateConsensus,
    this.onTap,
    this.isGenerating = false,
  });

  @override
  Widget build(BuildContext context) {
    final cleanSummary = summary.trim();
    if (cleanSummary.isEmpty && !isGenerating) {
      return const SizedBox.shrink();
    }

    final score = agreementRatio.replaceAll('Consensus', '').trim();
    final m = RegExp(r'(\d+)\s*/\s*(\d+)').firstMatch(score);
    final cleanScore = m != null ? '${m.group(1)}/${m.group(2)}' : score;
    final double? agree = m == null || int.parse(m.group(2)!) == 0
        ? null
        : int.parse(m.group(1)!) / int.parse(m.group(2)!);
    final Color ink = agree == null
        ? VColors.accentCyan
        : HSVColor.fromAHSV(1, 145 * agree.clamp(0.0, 1.0), 0.72, 1).toColor();

    return VPress(
      onTap: onTap ?? onGenerateConsensus,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              ink.withValues(alpha: 0.20),
              const Color(0x3D1E293B),
              VColors.accentCyan.withValues(alpha: 0.12),
            ],
            stops: const [0.0, 0.55, 1.0],
          ),
          borderRadius: BorderRadius.circular(ModelPill.radius + 2),
          border: Border.all(
            color: ink.withValues(alpha: 0.52),
            width: 0.9,
          ),
          boxShadow: [
            ...VShadow.emissive(ink, intensity: 0.38, radius: 16),
            const BoxShadow(
              color: Color(0x33000000),
              blurRadius: 12,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SizedBox(
                  width: 15,
                  height: 15,
                  child: CustomPaint(
                    painter: _ConsensusGaugePainter(
                      ratio: agree ?? 0.85,
                      color: ink,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  'CONSENSUS SYNTHESIS',
                  style: VType.caption(
                    color: Colors.white.withValues(alpha: 0.92),
                    weight: FontWeight.w700,
                  ).copyWith(fontSize: 9.2, letterSpacing: 0.85),
                ),
                const Spacer(),
                if (agree != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: ink.withValues(alpha: 0.26),
                      borderRadius: BorderRadius.circular(VRadius.full),
                      border: Border.all(color: ink.withValues(alpha: 0.72), width: 0.6),
                    ),
                    child: Text(
                      '$cleanScore Aligned',
                      style: VType.caption(color: Colors.white, weight: FontWeight.w700).copyWith(fontSize: 9.2),
                    ),
                  ),
                const SizedBox(width: 5),
                Icon(
                  Icons.blur_circular_rounded,
                  size: 13,
                  color: Colors.white.withValues(alpha: 0.72),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(
              cleanSummary.isNotEmpty ? cleanSummary : 'Synthesizing multi-model consensus…',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: VType.summary(
                color: Colors.white,
                weight: FontWeight.w500,
              ).copyWith(fontSize: 11.4, height: 1.32),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConsensusGaugePainter extends CustomPainter {
  final double ratio;
  final Color color;
  const _ConsensusGaugePainter({required this.ratio, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2 - 1.5;
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = Colors.white.withValues(alpha: 0.22);
    canvas.drawCircle(center, r, track);

    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = color;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: r),
      -math.pi / 2,
      2 * math.pi * ratio.clamp(0.12, 1.0),
      false,
      arc,
    );
    canvas.drawCircle(center, 2.1, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(covariant _ConsensusGaugePainter old) =>
      old.ratio != ratio || old.color != color;
}

/// The hairline under the consensus: one line of light across the column, fading out at both ends.
class TickerDivider extends StatelessWidget {
  const TickerDivider({super.key});
  @override
  Widget build(BuildContext context) => Container(
        height: 1,
        margin: const EdgeInsets.symmetric(horizontal: ModelPill.radius / 2, vertical: 5),
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0x00FFFFFF), Color(0x38FFFFFF), Color(0x38FFFFFF), Color(0x00FFFFFF)],
            stops: [0, 0.2, 0.8, 1],
          ),
        ),
      );
}
