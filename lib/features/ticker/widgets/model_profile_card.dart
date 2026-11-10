// A model's profile: who it is, how it has done for you, and everything you have asked it. Made by Claude
// (session 8510, 2026-11-06). David: "remove placeholder model description. create a new model card that has that
// info + ratings system and contains history. kind of like a profile card."
//
// Every line is real: the name, maker, route and description come from the server (the configurator's catalog, or
// the maker's own catalog for the models fal runs); the record is counted from this account's own history; the
// stars are this account's own, kept on the server with the account.
import 'package:flutter/cupertino.dart' as cu;
import 'package:material_ui/material_ui.dart';

import '../../../core/drafts.dart';
import '../../../core/vision/vision_kit.dart';
import '../../../models/model_def.dart';
import '../../../models/ticker_item.dart';
import '../../drawers/history_drawer.dart';

/// How a model has done for this account.
class ModelRecord {
  /// Times it was asked (text) or asked to make something (media).
  final int asked;

  /// Times it answered, or made what was asked.
  final int answered;

  /// Times it gave no answer, or failed to make it.
  final int failed;

  /// Answers that a consensus was taken over, and how many of those stood with the consensus.
  final int judged;
  final int agreed;

  const ModelRecord({this.asked = 0, this.answered = 0, this.failed = 0, this.judged = 0, this.agreed = 0});
}

class ModelProfileCard extends StatefulWidget {
  final ModelDef model;
  final ModelRecord record;

  /// This account's stars for the model, 0 when not rated.
  final int stars;
  final ValueChanged<int> onRate;
  final List<ConversationHistorySession> sessions;
  final ValueChanged<ConversationHistorySession> onSelectSession;
  final VoidCallback onClose;

  const ModelProfileCard({
    super.key,
    required this.model,
    required this.record,
    required this.stars,
    required this.onRate,
    required this.sessions,
    required this.onSelectSession,
    required this.onClose,
  });

  @override
  State<ModelProfileCard> createState() => _ModelProfileCardState();
}

class _ModelProfileCardState extends State<ModelProfileCard> {
  final TextEditingController _search = Drafts.text('profile.search');
  String _q = '';

  static String _category(ModelCategory c) => switch (c) {
        ModelCategory.general => 'General',
        ModelCategory.image => 'Image',
        ModelCategory.video => 'Video',
        ModelCategory.audio => 'Music',
        ModelCategory.coding => 'Coding',
      };

  Widget _header(ModelDef m) {
    final hue = m.providerColor;
    final maker = [if (m.creator.isNotEmpty) m.creator, if (m.via.isNotEmpty && m.via != m.creator) 'via ${m.via}'].join('  ·  ');
    final rawId = m.id.contains(':') ? m.id.substring(m.id.indexOf(':') + 1) : m.id;
    return Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
      Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [hue.withValues(alpha: 0.95), hue.withValues(alpha: 0.35)], center: const Alignment(-0.3, -0.35)),
          boxShadow: [BoxShadow(color: hue.withValues(alpha: 0.45), blurRadius: 22, spreadRadius: 1)],
          border: Border.all(color: Colors.white.withValues(alpha: 0.28), width: 0.8),
        ),
        child: Text(
          m.short.length > 4 ? m.short.substring(0, 4) : m.short,
          style: VType.headline(color: Colors.white, weight: FontWeight.w700).copyWith(fontSize: 14, letterSpacing: 0.4),
        ),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(m.label, maxLines: 2, overflow: TextOverflow.ellipsis, style: VType.title()),
          if (maker.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(maker, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.footnote(color: VColors.textSecondary)),
          ],
          const SizedBox(height: 2),
          SelectableText(rawId, maxLines: 1, style: VType.metaCaption(color: VColors.textTertiary)),
        ]),
      ),
    ]);
  }

  Widget _stars() {
    final n = widget.stars;
    return Row(children: [
      Text('Your Rating', style: VType.callout(color: VColors.textSecondary)),
      const Spacer(),
      for (var i = 1; i <= 5; i++)
        VPress(
          tooltip: i == n ? 'Clear Rating' : '$i Star${i == 1 ? '' : 's'}',
          minHitSize: 36,
          // Tapping the star already given clears the rating.
          onTap: () => widget.onRate(i == n ? 0 : i),
          child: SizedBox(
            width: 32,
            height: 36,
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                transitionBuilder: (c, a) => ScaleTransition(scale: Tween(begin: 0.6, end: 1.0).animate(a), child: c),
                child: Icon(
                  i <= n ? cu.CupertinoIcons.star_fill : cu.CupertinoIcons.star,
                  key: ValueKey(i <= n),
                  size: 21,
                  color: i <= n ? const Color(0xFFFFCC4D) : VColors.textTertiary,
                  shadows: i <= n ? const [Shadow(color: Color(0x99FFB020), blurRadius: 10)] : null,
                ),
              ),
            ),
          ),
        ),
    ]);
  }

  Widget _stat(String value, String label) => Expanded(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(color: VColors.fillCell, borderRadius: BorderRadius.circular(VRadius.md)),
          child: Column(children: [
            Text(value, style: VType.headline(weight: FontWeight.w700).copyWith(fontSize: 17)),
            const SizedBox(height: 2),
            Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.metaCaption(color: VColors.textTertiary)),
          ]),
        ),
      );

  Widget _record(ModelDef m) {
    final r = widget.record;
    final media = m.isMedia;
    final tiles = <Widget>[
      _stat('${r.asked}', 'Asked'),
      _stat('${r.answered}', media ? 'Made' : 'Answered'),
      if (!media && r.judged > 0) _stat('${(100 * r.agreed / r.judged).round()}%', 'With Consensus'),
      _stat('${r.failed}', media ? 'Failed' : 'No Answer'),
    ];
    return Row(children: [
      for (var i = 0; i < tiles.length; i++) ...[if (i > 0) const SizedBox(width: 6), tiles[i]],
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.model;
    final size = MediaQuery.sizeOf(context);
    final q = _q.toLowerCase();
    final sessions = [
      for (final s in widget.sessions)
        if (q.isEmpty || s.title.toLowerCase().contains(q) || s.messages.any((x) => x.text.toLowerCase().contains(q))) s
    ];
    return Stack(fit: StackFit.expand, children: [
      VScrim(onTap: widget.onClose),
      SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(VSpace.md, VSpace.md, VSpace.md, 76),
            child: SizedBox(
              height: size.height * 0.72,
              child: VWindow(
                maxWidth: (size.width * 0.92).clamp(280.0, 420.0),
                maxHeight: size.height * 0.72,
                actions: [VCircleButton(icon: Icons.close_rounded, tooltip: 'Close', onTap: widget.onClose)],
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  _header(m),
                  const SizedBox(height: 12),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final c in m.categories)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: m.providerColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(VRadius.full),
                          border: Border.all(color: m.providerColor.withValues(alpha: 0.35), width: 0.6),
                        ),
                        child: Text(_category(c), style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w600)),
                      ),
                  ]),
                  if (m.desc.trim().isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(m.desc.trim(), maxLines: 4, overflow: TextOverflow.ellipsis, style: VType.summary(color: VColors.textSecondary)),
                  ],
                  const SizedBox(height: 14),
                  _stars(),
                  const SizedBox(height: 10),
                  _record(m),
                  const SizedBox(height: 16),
                  Text('History', style: VType.headline()),
                  const SizedBox(height: 6),
                  Expanded(
                    child: widget.sessions.isEmpty
                        ? Align(
                            alignment: Alignment.topLeft,
                            child: Text('Nothing asked yet.', style: VType.footnote(color: VColors.textTertiary)),
                          )
                        : HistorySessionList(
                      sessions: sessions,
                      searchController: _search,
                      onQuery: (v) => setState(() => _q = v.trim()),
                      onSelect: widget.onSelectSession,
                      emptyText: _q.isEmpty ? 'Nothing Asked Yet' : 'No Matches',
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}
