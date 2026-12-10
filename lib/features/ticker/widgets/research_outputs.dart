import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/api/collider_api.dart';
import '../../../core/platform/open_url.dart';
import '../../../core/vision/vision_kit.dart';
import '../../../models/ticker_item.dart';

/// The window an answer that drew on the web is opened in.
///
/// The three searching modes do not produce the same thing, so they do not
/// open the same window:
///
/// - **Internet** answers with what the web said right now: a source list
///   first, the answer summarised.
/// - **Research** answers with a brief: the question, the findings, the
///   sources behind them.
/// - **Deep Research** answers with a dossier: the findings broken into
///   sections, with the sources as an appendix.
class ResearchOutputModal extends StatelessWidget {
  final AskMode mode;
  final String question;
  final String modelName;
  final TickerMessage message;
  final List<Map<String, dynamic>> sources;
  final int modelCount;
  final void Function(int index) onOpenSource; // 0-based
  final VoidCallback onClose;

  const ResearchOutputModal({
    super.key,
    required this.mode,
    required this.question,
    required this.modelName,
    required this.message,
    required this.sources,
    required this.onOpenSource,
    required this.onClose,
    this.modelCount = 1,
  });

  static String _host(String url) => Uri.tryParse(url)?.host.replaceFirst('www.', '') ?? url;

  @override
  Widget build(BuildContext context) {
    switch (mode) {
      case AskMode.internet:
        return _InternetResults(
          question: question,
          modelName: modelName,
          message: message,
          sources: sources,
          onOpenSource: onOpenSource,
          onClose: onClose,
        );
      case AskMode.research:
        return _ResearchBrief(
          question: question,
          modelName: modelName,
          message: message,
          sources: sources,
          onOpenSource: onOpenSource,
          onClose: onClose,
        );
      case AskMode.deep:
        return _DeepResearchDossier(
          question: question,
          modelName: modelName,
          message: message,
          sources: sources,
          modelCount: modelCount,
          onOpenSource: onOpenSource,
          onClose: onClose,
        );
      case AskMode.chat:
        return _ResearchBrief(
          question: question,
          modelName: modelName,
          message: message,
          sources: sources,
          onOpenSource: onOpenSource,
          onClose: onClose,
        );
    }
  }
}

/// The window every searching answer is shown in: one bounded sheet over the
/// environment, never a wall of UI.
class _OutputShell extends StatelessWidget {
  final String eyebrow;
  final String title;
  final Color accent;
  final Widget child;
  final VoidCallback onClose;
  final List<Widget> actions;

  const _OutputShell({
    required this.eyebrow,
    required this.title,
    required this.accent,
    required this.child,
    required this.onClose,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = (size.width < 600 ? size.width - 32 : (size.width * 0.6).clamp(0.0, 760.0)).toDouble();
    return Stack(
      fit: StackFit.expand,
      children: [
        VScrim(onTap: onClose),
        SafeArea(
          child: Center(
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 460),
              curve: const Cubic(0.2, 0.9, 0.25, 1),
              builder: (_, t, child) => Opacity(
                opacity: t,
                child: Transform.translate(
                  offset: Offset(0, 24 * (1 - t)),
                  child: Transform.scale(scale: 0.96 + 0.04 * t, child: child),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 84, top: VSpace.lg),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: SizedBox(
                        width: width,
                        child: Material(
                          type: MaterialType.transparency,
                          child: VGlass(
                          radius: VRadius.xl,
                          padding: const EdgeInsets.fromLTRB(VSpace.lg, VSpace.md, VSpace.sm, VSpace.sm),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          eyebrow.toUpperCase(),
                                          style: VType.metaCaption(color: accent),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(title, style: VType.headline(weight: FontWeight.w700)),
                                      ],
                                    ),
                                  ),
                                  VCircleButton(icon: Icons.close_rounded, size: 30, tooltip: 'Close', onTap: onClose),
                                ],
                              ),
                              const Divider(height: VSpace.md, thickness: 0.5, color: VColors.borderLight),
                              Flexible(child: child),
                            ],
                          ),
                        ),
                        ),
                      ),
                    ),
                    const SizedBox(height: VSpace.xs),
                    VOrnament(padding: const EdgeInsets.all(4), child: Row(mainAxisSize: MainAxisSize.min, children: actions)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The shared footer actions: copy, save, share.
List<Widget> _outputActions(
  BuildContext context,
  String text,
  String modelName, {
  String saveName = 'Answer',
}) {
  void toast(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 1),
      behavior: SnackBarBehavior.floating,
      backgroundColor: VColors.glassDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VRadius.full)),
      margin: EdgeInsets.fromLTRB(MediaQuery.sizeOf(context).width * 0.3, 0, MediaQuery.sizeOf(context).width * 0.3, 100),
      elevation: 0,
      content: Text(message, textAlign: TextAlign.center, style: VType.callout()),
    ));
  }

  return [
    VCircleButton(
      icon: Icons.copy_rounded,
      tooltip: 'Copy',
      onTap: () {
        Clipboard.setData(ClipboardData(text: text));
        toast('Copied');
      },
    ),
    const SizedBox(width: 4),
    VCircleButton(
      icon: Icons.bookmark_border_rounded,
      tooltip: 'Save',
      onTap: () async {
        final words = text.replaceAll(RegExp(r'[#*_`>\[\]\n]'), ' ').trim().split(RegExp(r'\s+')).take(6).join(' ');
        final name = await ColliderApi.instance.saveGenerated('$modelName - $words.md', text, model: modelName);
        if (context.mounted) toast(name == null ? 'Not saved' : 'Saved to Files');
      },
    ),
    if (canShareText) ...[
      const SizedBox(width: 4),
      VCircleButton(icon: Icons.ios_share_rounded, tooltip: 'Share', onTap: () => shareText(text)),
    ],
  ];
}

/// INTERNET - Search Results.
///
/// What the web said right now. The sources lead; the answer is the summary
/// of them, not a document.
class _InternetResults extends StatelessWidget {
  final String question;
  final String modelName;
  final TickerMessage message;
  final List<Map<String, dynamic>> sources;
  final void Function(int index) onOpenSource;
  final VoidCallback onClose;

  const _InternetResults({
    required this.question,
    required this.modelName,
    required this.message,
    required this.sources,
    required this.onOpenSource,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final meta = VType.caption(color: VColors.textSecondary);
    final body = VType.body().copyWith(height: 1.5);

    return _OutputShell(
      eyebrow: 'Internet',
      title: 'Search Results',
      accent: VColors.accentTeal,
      onClose: onClose,
      actions: _outputActions(context, message.text, modelName, saveName: 'Search results'),
      child: VFadeScroll(
        fade: 22,
        padding: const EdgeInsets.fromLTRB(0, VSpace.xs, VSpace.sm, VSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(question.trim(), style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w600)),
            const SizedBox(height: VSpace.xs),
            Text(
              sources.isEmpty
                  ? 'No sources were returned for this search.'
                  : '${sources.length} source${sources.length == 1 ? '' : 's'} read from the web.',
              style: meta,
            ),
            const SizedBox(height: VSpace.md),
            if (sources.isNotEmpty) ...[
              Text('Sources', style: VType.headline()),
              const SizedBox(height: VSpace.xs),
              for (var i = 0; i < sources.length; i++)
                VPress(
                  onTap: () => onOpenSource(i),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsets.symmetric(horizontal: VSpace.sm, vertical: VSpace.xs),
                    decoration: BoxDecoration(
                      color: VColors.fillCell,
                      borderRadius: BorderRadius.circular(VRadius.md),
                      border: Border.all(color: VColors.borderLight, width: 0.7),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 22, child: Text('${i + 1}', style: meta)),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${sources[i]['title'] ?? ''}'.trim().isEmpty
                                    ? ResearchOutputModal._host('${sources[i]['url'] ?? ''}')
                                    : '${sources[i]['title']}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: body,
                              ),
                              const SizedBox(height: 2),
                              Text(ResearchOutputModal._host('${sources[i]['url'] ?? ''}'), style: meta),
                            ],
                          ),
                        ),
                        const SizedBox(width: VSpace.xs),
                        const Icon(Icons.open_in_new_rounded, size: 13, color: VColors.textTertiary),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: VSpace.md),
            ],
            Text('What the models made of it', style: VType.headline()),
            const SizedBox(height: VSpace.xs),
            MdText(message.text, style: body),
          ],
        ),
      ),
    );
  }
}

/// RESEARCH - Research Brief.
///
/// A written brief: the question, the findings, and the sources they rest on.
class _ResearchBrief extends StatelessWidget {
  final String question;
  final String modelName;
  final TickerMessage message;
  final List<Map<String, dynamic>> sources;
  final void Function(int index) onOpenSource;
  final VoidCallback onClose;

  const _ResearchBrief({
    required this.question,
    required this.modelName,
    required this.message,
    required this.sources,
    required this.onOpenSource,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final meta = VType.caption(color: VColors.textSecondary);
    final body = VType.body().copyWith(height: 1.55);

    void cite(int n) {
      if (n >= 1 && n <= sources.length) onOpenSource(n - 1);
    }

    return _OutputShell(
      eyebrow: 'Research',
      title: 'Research Brief',
      accent: VColors.accentBlue,
      onClose: onClose,
      actions: _outputActions(context, message.text, modelName, saveName: 'Research brief'),
      child: VFadeScroll(
        fade: 22,
        padding: const EdgeInsets.fromLTRB(0, VSpace.xs, VSpace.sm, VSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _BriefField(label: 'Question', child: Text(question.trim(), style: body)),
            const SizedBox(height: VSpace.md),
            _BriefField(
              label: 'Findings',
              child: MdText(message.text, style: body, onCite: cite),
            ),
            if (sources.isNotEmpty) ...[
              const SizedBox(height: VSpace.md),
              _BriefField(
                label: 'Sources',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < sources.length; i++)
                      VPress(
                        onTap: () => onOpenSource(i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              SizedBox(width: 22, child: Text('${i + 1}', style: meta)),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${sources[i]['title'] ?? ''}'.trim().isEmpty
                                          ? ResearchOutputModal._host('${sources[i]['url'] ?? ''}')
                                          : '${sources[i]['title']}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: body,
                                    ),
                                    Text(ResearchOutputModal._host('${sources[i]['url'] ?? ''}'), style: meta),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One labelled field of a brief.
class _BriefField extends StatelessWidget {
  final String label;
  final Widget child;
  final Color accent;

  const _BriefField({
    required this.label,
    required this.child,
    this.accent = VColors.accentBlue,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(width: 3, height: 11, color: accent.withValues(alpha: 0.7)),
            const SizedBox(width: 6),
            Text(label.toUpperCase(), style: VType.metaCaption(color: VColors.textSecondary)),
          ],
        ),
        const SizedBox(height: VSpace.xs),
        child,
      ],
    );
  }
}

/// DEEP RESEARCH - Dossier.
///
/// The long form: what was asked, how many models worked on it, how many
/// pages were read, the findings in sections, and the sources as an appendix.
class _DeepResearchDossier extends StatelessWidget {
  final String question;
  final String modelName;
  final TickerMessage message;
  final List<Map<String, dynamic>> sources;
  final int modelCount;
  final void Function(int index) onOpenSource;
  final VoidCallback onClose;

  const _DeepResearchDossier({
    required this.question,
    required this.modelName,
    required this.message,
    required this.sources,
    required this.modelCount,
    required this.onOpenSource,
    required this.onClose,
  });

  /// The findings, split at their headings so the dossier reads as sections.
  List<(String, String)> _sections() {
    final raw = message.text.trim();
    if (raw.isEmpty) return const [];
    final parts = raw.split(RegExp(r'\n(?=#{1,3}\s)'));
    if (parts.length <= 1) return [('', raw)];
    return [
      for (final p in parts)
        () {
          final lines = p.split('\n');
          final head = lines.first.trim();
          if (head.startsWith('#')) {
            return (head.replaceFirst(RegExp(r'^#+\s*'), '').trim(), lines.skip(1).join('\n').trim());
          }
          return ('', p.trim());
        }(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final meta = VType.caption(color: VColors.textSecondary);
    final body = VType.body().copyWith(height: 1.55);
    final sections = _sections();

    void cite(int n) {
      if (n >= 1 && n <= sources.length) onOpenSource(n - 1);
    }

    return _OutputShell(
      eyebrow: 'Deep Research',
      title: 'Deep Research Dossier',
      accent: VColors.accentPurple,
      onClose: onClose,
      actions: _outputActions(context, message.text, modelName, saveName: 'Dossier'),
      child: VFadeScroll(
        fade: 22,
        padding: const EdgeInsets.fromLTRB(0, VSpace.xs, VSpace.sm, VSpace.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _DossierMetrics(
              sources: sources.length,
              models: modelCount,
              sections: sections.where((s) => s.$1.isNotEmpty).length,
            ),
            const SizedBox(height: VSpace.md),
            _BriefField(
              label: 'Briefing',
              accent: VColors.accentPurple,
              child: Text(question.trim(), style: body),
            ),
            const SizedBox(height: VSpace.md),
            Text('Findings', style: VType.headline()),
            const SizedBox(height: VSpace.xs),
            if (sections.isEmpty)
              Text('No findings were returned.', style: meta)
            else
              for (final s in sections) ...[
                if (s.$1.isNotEmpty) ...[
                  Text(s.$1, style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w700)),
                  const SizedBox(height: 4),
                ],
                if (s.$2.isNotEmpty) MdText(s.$2, style: body, onCite: cite),
                const SizedBox(height: VSpace.sm),
              ],
            if (sources.isNotEmpty) ...[
              const SizedBox(height: VSpace.sm),
              Text('Appendix — Sources', style: VType.headline()),
              const SizedBox(height: VSpace.xs),
              for (var i = 0; i < sources.length; i++)
                VPress(
                  onTap: () => onOpenSource(i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(width: 24, child: Text('${i + 1}.', style: meta)),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '${sources[i]['title'] ?? ''}'.trim().isEmpty
                                    ? ResearchOutputModal._host('${sources[i]['url'] ?? ''}')
                                    : '${sources[i]['title']}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: body,
                              ),
                              Text(ResearchOutputModal._host('${sources[i]['url'] ?? ''}'), style: meta),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The measured header of a dossier.
class _DossierMetrics extends StatelessWidget {
  final int sources;
  final int models;
  final int sections;

  const _DossierMetrics({required this.sources, required this.models, required this.sections});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: VSpace.md, vertical: VSpace.sm),
      decoration: BoxDecoration(
        color: VColors.fillRecessed,
        borderRadius: BorderRadius.circular(VRadius.md),
        border: Border.all(color: VColors.borderLight, width: 0.7),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _Metric(value: '$sources', label: 'Pages read'),
          _Metric(value: '$models', label: 'Models'),
          _Metric(value: '$sections', label: 'Sections'),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  final String value;
  final String label;

  const _Metric({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(value, style: VType.title2(color: VColors.textPrimary)),
        const SizedBox(height: 1),
        Text(label.toUpperCase(), style: VType.metaCaption(color: VColors.textTertiary)),
      ],
    );
  }
}
