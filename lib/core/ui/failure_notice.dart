import 'package:flutter/material.dart';

import '../vision/vision_kit.dart';
import 'failure_bus.dart';

export 'failure_bus.dart' show FailureReport, FailureBus;

/// One failure, shown in place.
///
/// The notice is bounded and hugs its content: it is never a full-width panel
/// and never a blank sheet. It states what broke, why, and offers the retry
/// when there is one.
class FailureNotice extends StatelessWidget {
  final FailureReport report;

  /// Aims the retry at the surface that owns the failure.
  final VoidCallback? onRetry;

  /// When false the notice drops its retry button.
  final bool showRetry;

  /// Takes the notice off the surface it was shown on.
  final VoidCallback? onDismiss;

  const FailureNotice({
    super.key,
    required this.report,
    this.onRetry,
    this.showRetry = true,
    this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final retry = onRetry ?? report.onRetry;
    final degraded = report.severity == FailureSeverity.warning;
    final accent = degraded ? VColors.accentOrange : VColors.accentRed;
    return Container(
      padding: const EdgeInsets.fromLTRB(VSpace.sm, VSpace.xs, VSpace.xs, VSpace.xs),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(VRadius.md),
        border: Border.all(color: accent.withValues(alpha: 0.55), width: 0.9),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            degraded ? Icons.info_outline_rounded : Icons.error_outline_rounded,
            size: 15,
            color: accent,
          ),
          const SizedBox(width: VSpace.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  report.title,
                  style: VType.callout(color: VColors.textPrimary),
                ),
                const SizedBox(height: 2),
                Text(
                  report.detail,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: VType.footnote(color: VColors.textSecondary),
                ),
              ],
            ),
          ),
          if (showRetry && retry != null) ...[
            const SizedBox(width: VSpace.xs),
            VPress(
              onTap: retry,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: VColors.fillActive,
                  borderRadius: BorderRadius.circular(VRadius.full),
                  border: Border.all(color: VColors.borderLight, width: 0.7),
                ),
                child: Text('Retry', style: VType.caption(color: VColors.textPrimary)),
              ),
            ),
          ],
          const SizedBox(width: VSpace.xxs),
          VCircleButton(
            icon: Icons.close_rounded,
            tooltip: 'Dismiss failure',
            size: 24,
            onTap: onDismiss ?? () => FailureBus.instance.dismiss(report.id),
          ),
        ],
      ),
    );
  }
}

/// The app-wide failure strip.
///
/// It sits over the resting plane, hugs its content and holds the newest
/// failures only. It is the last line of defence for failures raised away from
/// any widget - an API call, a store, a background read.
class FailureStrip extends StatelessWidget {
  final int maxVisible;

  const FailureStrip({super.key, this.maxVisible = 3});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: FailureBus.instance,
      builder: (context, _) {
        final reports = FailureBus.instance.reports;
        if (reports.isEmpty) return const SizedBox.shrink();
        final shown = reports.take(maxVisible).toList();
        return VGlass(
          material: VMaterial.elevated,
          radius: VRadius.md,
          padding: const EdgeInsets.all(VSpace.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final r in shown) ...[
                FailureNotice(report: r),
                if (r != shown.last) const SizedBox(height: VSpace.xxs),
              ],
            ],
          ),
        );
      },
    );
  }
}
