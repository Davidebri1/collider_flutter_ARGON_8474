import '../../core/drafts.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/collider_api.dart';
import '../../core/vision/vision_kit.dart';
import '../../models/model_def.dart';
import '../../models/ticker_item.dart';
import 'history_drawer.dart' show VHistoryRowsGrouped;

/// History overlay pane with Windows 11-style side-by-side preview pane.
///
/// One list, one preview, and a focus selector over both: every conversation,
/// one model's conversations, or the consensus history. The consensus tab is a
/// view-only record of what went into each agreement map at that moment, so it
/// never offers to reload anything.
class HistoryPane extends StatefulWidget {
  final List<ConversationHistorySession> sessions;

  /// Per-model conversations, keyed by model id.
  final Map<String, List<ConversationHistorySession>> localSessions;

  /// Every job the app knows about, so the consensus tab can list its snapshots.
  final List<JobState> jobs;

  final JobState? Function(String id) job;
  final ValueChanged<ConversationHistorySession> onLoad;
  final VoidCallback onClose;
  final VoidCallback? onUpdated;

  /// 'all', 'consensus', or 'm:<modelId>'.
  final String initialFocus;

  /// Opens the agreement map for a snapshot, view-only.
  final ValueChanged<JobState>? onOpenConsensusJob;

  const HistoryPane({
    super.key,
    required this.sessions,
    this.localSessions = const {},
    this.jobs = const [],
    required this.job,
    required this.onLoad,
    required this.onClose,
    this.onUpdated,
    this.initialFocus = 'all',
    this.onOpenConsensusJob,
  });

  @override
  State<HistoryPane> createState() => _HistoryPaneState();
}

class _HistoryPaneState extends State<HistoryPane> {
  /// Consensus rows are sessions too, so the same list and the same grouping
  /// serve them; this prefix is how a row is recognised as one.
  static const _consPrefix = 'cjob:';

  final TextEditingController _search = Drafts.text('history.pane.search');
  final GlobalKey _modelsKey = GlobalKey();
  String _q = '';
  String _focus = 'all';
  ConversationHistorySession? _open;
  JobState? _openConsensus;
  bool _previewInitDone = false;

  @override
  void initState() {
    super.initState();
    _focus = widget.initialFocus;
  }

  @override
  void dispose() {
    super.dispose();
  }

  void _syncPreviewParam(List<ConversationHistorySession> sessions) {
    if (_previewInitDone || sessions.isEmpty) return;
    final p = Uri.base.queryParameters['preview'];
    if (p != null) {
      _previewInitDone = true;
      final idx = int.tryParse(p) ?? 0;
      _open = sessions[idx.clamp(0, sessions.length - 1)];
    }
  }

  String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    if (d.inDays == 1) return 'Yesterday';
    return '${d.inDays}d ago';
  }

  /// Past runs that actually produced an agreement, newest first.
  List<JobState> get _consensusJobs {
    final out = <JobState>[
      for (final j in widget.jobs)
        if (j.consensus.hasConsensus && !_isTrivial(j.prompt)) j,
    ];
    out.sort((a, b) => b.created.compareTo(a.created));
    return out;
  }

  static bool _isTrivial(String p) {
    final t = p.trim().toLowerCase();
    return t.isEmpty ||
        t == 'ok then' ||
        t == 'hi' ||
        t == 'hello' ||
        t == 'test' ||
        t.contains('what model are you') ||
        t.contains('2+2');
  }

  /// Models that have at least one finished answer in history.
  List<String> get _modelIds {
    final ids = <String>{};
    widget.localSessions.forEach((k, v) {
      if (v.isNotEmpty) ids.add(k);
    });
    for (final j in widget.jobs) {
      j.results.forEach((mid, r) {
        if (r.status == 'done') ids.add(mid);
      });
    }
    String label(String id) => ModelRoster.byId(id)?.label ?? id;
    final out = ids.toList()..sort((a, b) => label(a).compareTo(label(b)));
    return out;
  }

  String get _focusLabel {
    if (_focus.startsWith('m:')) {
      final id = _focus.substring(2);
      return ModelRoster.byId(id)?.label ?? id;
    }
    return 'Models';
  }

  List<ConversationHistorySession> _visible() {
    final q = _q.toLowerCase().trim();
    bool match(ConversationHistorySession s) =>
        q.isEmpty ||
        s.title.toLowerCase().contains(q) ||
        s.summary.toLowerCase().contains(q) ||
        s.messages.any((m) => m.text.toLowerCase().contains(q));

    if (_focus == 'consensus') {
      return <ConversationHistorySession>[
        for (final j in _consensusJobs)
          ConversationHistorySession(
            id: '$_consPrefix${j.id}',
            title: j.prompt,
            relativeTime: _ago(j.created),
            timestamp: j.created,
            summary: j.consensus.line.isNotEmpty
                ? j.consensus.line
                : j.consensus.summary,
            modelIds: j.results.keys.toList(),
            messages: const [],
          ),
      ].where(match).toList();
    }
    if (_focus.startsWith('m:')) {
      final list = widget.localSessions[_focus.substring(2)] ??
          const <ConversationHistorySession>[];
      return list.where(match).toList();
    }
    return widget.sessions.where(match).toList();
  }

  void _selectModel(String? id) {
    setState(() {
      _focus = id == null ? 'all' : 'm:$id';
      _open = null;
      _openConsensus = null;
    });
  }

  void _openModelMenu() {
    final box = _modelsKey.currentContext?.findRenderObject() as RenderBox?;
    final origin = box == null
        ? const Offset(80, 120)
        : box.localToGlobal(Offset.zero) + Offset(0, box.size.height);
    showVMenu(context, origin, [
      VMenuItem(
        Icons.clear_all_rounded,
        'All models',
        () => _selectModel(null),
        checked: !_focus.startsWith('m:'),
      ),
      for (final id in _modelIds)
        VMenuItem(
          Icons.circle,
          ModelRoster.byId(id)?.label ?? id,
          () => _selectModel(id),
          checked: _focus == 'm:$id',
        ),
    ], align: VMenuAlign.start, maxWidth: 220);
  }

  Widget _focusChip(String label, String value) {
    final on = _focus == value;
    return VPress(
      onTap: () => setState(() {
        _focus = value;
        _open = null;
        _openConsensus = null;
      }),
      child: AnimatedContainer(
        duration: VMotion.fast,
        height: 26,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? const Color(0x29FFFFFF) : Colors.transparent,
          borderRadius: BorderRadius.circular(VRadius.full),
        ),
        child: Text(
          label,
          style: VType.callout(
            weight: FontWeight.w600,
            color: on ? VColors.textPrimary : VColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _focusBar() {
    final onModel = _focus.startsWith('m:');
    return Padding(
      padding: const EdgeInsets.fromLTRB(VSpace.sm, 0, VSpace.sm, VSpace.xs),
      child: Row(
        children: [
          _focusChip('All', 'all'),
          const SizedBox(width: 4),
          _focusChip('Consensus', 'consensus'),
          const Spacer(),
          VPress(
            key: _modelsKey,
            onTap: _openModelMenu,
            child: AnimatedContainer(
              duration: VMotion.fast,
              height: 26,
              padding: const EdgeInsets.fromLTRB(9, 0, 7, 0),
              decoration: BoxDecoration(
                color: onModel ? const Color(0x29FFFFFF) : Colors.transparent,
                borderRadius: BorderRadius.circular(VRadius.full),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 104),
                    child: Text(
                      _focusLabel,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.fade,
                      style: VType.callout(
                        weight: FontWeight.w600,
                        color: onModel
                            ? VColors.textPrimary
                            : VColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.expand_more_rounded,
                      size: 16,
                      color: onModel
                          ? VColors.textPrimary
                          : VColors.textTertiary),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 768;
    // Floating popup window (25%–33% of screen width and height, no scrim)
    final listW = wide ? (size.width * 0.28).clamp(260.0, 340.0) : (size.width - 88).clamp(240.0, 300.0);
    final previewW = wide ? (size.width * 0.30).clamp(280.0, 380.0) : listW;
    final h = (size.height * (wide ? 0.38 : 0.44)).clamp(250.0, 390.0);
    final sessions = _visible();
    _syncPreviewParam(sessions);
    final open = _open;
    final consensusOpen = _openConsensus;

    final list = SizedBox(
      width: listW,
      height: h,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(VSpace.md, VSpace.sm, VSpace.xs, VSpace.xs),
            child: Row(children: [
              Expanded(child: Text('History', style: VType.headline())),
              VCircleButton(icon: Icons.close_rounded, size: 30, tooltip: 'Close', onTap: widget.onClose),
            ]),
          ),
          _focusBar(),
          Padding(
            padding: const EdgeInsets.fromLTRB(VSpace.sm, 0, VSpace.sm, VSpace.xs),
            child: VSearchField(controller: _search, hint: 'Search', onChanged: (v) => setState(() => _q = v.trim())),
          ),
          Expanded(
            child: sessions.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(VSpace.md),
                      child: Text(
                        _focus == 'consensus'
                            ? 'No agreements yet.'
                            : (_focus.startsWith('m:')
                                ? 'No conversations with this model yet.'
                                : 'No conversations yet.'),
                        textAlign: TextAlign.center,
                        style: VType.callout(color: VColors.textSecondary),
                      ),
                    ),
                  )
                : VHistoryRowsGrouped(
                    sessions: sessions,
                    selectedId: open?.id ??
                        (consensusOpen == null ? null : '$_consPrefix${consensusOpen.id}'),
                    onSelect: (s) {
                      if (s.id.startsWith(_consPrefix)) {
                        final j = widget.job(s.id.substring(_consPrefix.length));
                        if (j != null) {
                          setState(() {
                            _openConsensus = j;
                            _open = null;
                          });
                        }
                        return;
                      }
                      setState(() {
                        _openConsensus = null;
                        _open = identical(_open, s) && wide ? null : s;
                      });
                    },
                  ),
          ),
        ],
      ),
    );

    final Widget? preview = consensusOpen != null
        ? _ConsensusPreview(
            key: ValueKey('c-${consensusOpen.id}'),
            job: consensusOpen,
            compact: !wide,
            onBack: () => setState(() => _openConsensus = null),
            onOpenMap: widget.onOpenConsensusJob == null
                ? null
                : () => widget.onOpenConsensusJob!(consensusOpen),
          )
        : (open == null
            ? null
            : _Preview(
                key: ValueKey(open.id),
                session: open,
                job: widget.job(open.id),
                onLoad: () => widget.onLoad(open),
                onBack: wide ? null : () => setState(() => _open = null),
                onUpdated: widget.onUpdated,
              ));

    Widget pane;
    if (wide) {
      pane = Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        list,
        AnimatedSize(
          duration: VMotion.base,
          curve: Curves.easeOutCubic,
          alignment: Alignment.centerLeft,
          child: preview == null
              ? const SizedBox(height: 0)
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 0.5, height: h, color: VColors.borderLight),
                  SizedBox(width: previewW, height: h, child: preview),
                ]),
        ),
      ]);
    } else {
      pane = AnimatedSwitcher(
        duration: VMotion.base,
        child: preview == null
            ? KeyedSubtree(key: const ValueKey('list'), child: list)
            : SizedBox(
                key: ValueKey(preview.key),
                width: listW,
                height: h,
                child: preview,
              ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        // No scrim — transparent click-away listener so History acts as a lightweight floating popup window.
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: widget.onClose,
          child: const SizedBox.expand(),
        ),
        Positioned(
          left: wide ? 92 : 68,
          bottom: wide ? 88 : 92,
          child: GestureDetector(
            onTap: () {},
            child: VGlass(material: VMaterial.modal, radius: VRadius.card, child: pane),
          ),
        ),
      ],
    );
  }
}

/// A read-only record of one agreement: the inputs that fed the map at the
/// time, and the result it produced. Nothing here can be reloaded.
class _ConsensusPreview extends StatelessWidget {
  final JobState job;
  final bool compact;
  final VoidCallback onBack;
  final VoidCallback? onOpenMap;

  const _ConsensusPreview({
    super.key,
    required this.job,
    required this.onBack,
    this.onOpenMap,
    this.compact = false,
  });

  Widget _question(String q) => Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8, left: 32),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: VColors.fillActive,
            borderRadius: BorderRadius.circular(VRadius.row),
          ),
          child: Text(q, style: VType.body(weight: FontWeight.w500)),
        ),
      );

  Widget _inputCard(String mid, ModelResult r) {
    final def = ModelRoster.byId(mid);
    final c = def?.providerColor ?? VColors.textSecondary;
    final body = r.essence.isNotEmpty ? r.essence : r.text;
    final links = job.consensus.chains[mid] ?? 0;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          Color.alphaBlend(c.withValues(alpha: 0.18), VColors.fillRow),
          Color.alphaBlend(c.withValues(alpha: 0.06), VColors.fillRow),
        ]),
        borderRadius: BorderRadius.circular(VRadius.row),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(
              def?.label ?? mid,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.fade,
              style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w500),
            ),
          ),
          if (links > 0)
            Text('$links links',
                style: VType.caption(color: VColors.textTertiary, weight: FontWeight.w500)),
        ]),
        const SizedBox(height: 4),
        Text(
          body,
          maxLines: 6,
          overflow: TextOverflow.ellipsis,
          style: VType.callout(weight: FontWeight.w400).copyWith(fontSize: 11, height: 1.4),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = job.consensus;
    final inputs = [
      for (final e in job.results.entries)
        if (e.value.status == 'done' &&
            (e.value.essence.isNotEmpty || e.value.text.isNotEmpty))
          e,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(VSpace.xs, VSpace.sm, VSpace.sm, VSpace.xs),
          child: Row(children: [
            if (compact)
              VCircleButton(icon: Icons.chevron_left_rounded, size: 30, onTap: onBack)
            else
              const SizedBox(width: 8),
            Expanded(
              child: Text(
                job.prompt,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.fade,
                style: VType.callout(weight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0x1FFFFFFF),
                borderRadius: BorderRadius.circular(VRadius.full),
              ),
              child: Text('Snapshot',
                  style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w600)),
            ),
          ]),
        ),
        Expanded(
          child: VFadeScroll(
            padding: const EdgeInsets.fromLTRB(VSpace.sm, VSpace.xxs, VSpace.sm, VSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _question(job.prompt),
              if (c.summary.isNotEmpty || c.score.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: VColors.fillRow,
                    borderRadius: BorderRadius.circular(VRadius.row),
                    border: Border.all(color: VColors.borderLight, width: 0.5),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    if (c.score.isNotEmpty) ...[
                      Text(c.score,
                          style: VType.caption(
                              color: VColors.textSecondary, weight: FontWeight.w700)),
                      const SizedBox(height: 4),
                    ],
                    if (c.summary.isNotEmpty)
                      MdText(c.summary, style: VType.body(weight: FontWeight.w500)),
                  ]),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 4, 2, 6),
                child: Text('Inputs at the time',
                    style: VType.caption(color: VColors.textTertiary, weight: FontWeight.w600)),
              ),
              for (final e in inputs) _inputCard(e.key, e.value),
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 2, 2, 2),
                child: Text(
                  'View only. This records the field and its inputs as they were; it cannot be reloaded.',
                  style: VType.caption(color: VColors.textTertiary),
                ),
              ),
            ]),
          ),
        ),
        if (onOpenMap != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(VSpace.sm, 0, VSpace.sm, VSpace.sm),
            child: VPress(
              onTap: onOpenMap,
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: VColors.fillActive,
                  borderRadius: BorderRadius.circular(VRadius.full),
                ),
                child: Text('View agreement map',
                    style: VType.caption(color: Colors.white, weight: FontWeight.w600)),
              ),
            ),
          ),
      ],
    );
  }
}

class _Preview extends StatefulWidget {
  final ConversationHistorySession session;
  final JobState? job;
  final VoidCallback onLoad;
  final VoidCallback? onBack;
  final VoidCallback? onUpdated;
  const _Preview({super.key, required this.session, required this.job, required this.onLoad, this.onBack, this.onUpdated});

  @override
  State<_Preview> createState() => _PreviewState();
}

class _Turn {
  final String question;
  final Map<String, String?> answers = {};
  _Turn(this.question);
}

class _PreviewState extends State<_Preview> {
  final TextEditingController _ctrl = Drafts.text('history.pane.reply');
  final List<_Turn> _turns = [];

  @override
  void dispose() {
    super.dispose();
  }

  void _send() {
    final text = _ctrl.text.trim();
    final job = widget.job;
    if (text.isEmpty || job == null) return;
    _ctrl.clear();
    final turn = _Turn(text);
    setState(() => _turns.add(turn));
    final mode = AskMode.values.firstWhere((m) => m.wire == job.mode, orElse: () => AskMode.chat);
    for (final e in job.results.entries) {
      if (e.value.status != 'done') continue;
      final mid = e.key;
      turn.answers[mid] = null;
      final baseHistory = e.value.messages.isNotEmpty
          ? [for (final m in e.value.messages) {'role': m['role'] ?? 'user', 'content': m['content'] ?? ''}]
          : <Map<String, String>>[
              {'role': 'user', 'content': job.prompt},
              {'role': 'assistant', 'content': e.value.text},
            ];
      final messages = <Map<String, String>>[
        ...baseHistory,
        for (final t in _turns.where((t) => t != turn)) ...[
          {'role': 'user', 'content': t.question},
          if (t.answers[mid] != null) {'role': 'assistant', 'content': t.answers[mid]!},
        ],
        {'role': 'user', 'content': text},
      ];
      ColliderApi.instance.replyStream(model: mid, messages: messages, mode: mode, jobId: job.id).listen((d) {
        if (mounted && d.text.isNotEmpty) setState(() => turn.answers[mid] = d.text);
        if (d.done) {
          ColliderApi.instance.cachedHistory = null;
          widget.onUpdated?.call();
        }
      }, onError: (Object _) {
        if (mounted) setState(() => turn.answers.remove(mid));
      }, cancelOnError: true);
    }
  }

  Widget _answer(String mid, String? text) {
    final def = ModelRoster.byId(mid);
    final c = def?.providerColor ?? VColors.textSecondary;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [
          Color.alphaBlend(c.withValues(alpha: 0.18), VColors.fillRow),
          Color.alphaBlend(c.withValues(alpha: 0.06), VColors.fillRow),
        ]),
        borderRadius: BorderRadius.circular(VRadius.row),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(def?.label ?? mid, style: VType.caption(color: VColors.textSecondary, weight: FontWeight.w500)),
        const SizedBox(height: 4),
        text == null
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: CupertinoActivityIndicator(radius: 7, color: VColors.textSecondary),
              )
            : MdText(text, style: VType.callout(weight: FontWeight.w400).copyWith(fontSize: 11, height: 1.4)),
      ]),
    );
  }

  Widget _question(String q) => Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8, left: 32),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(color: VColors.fillActive, borderRadius: BorderRadius.circular(VRadius.row)),
          child: Text(q, style: VType.body(weight: FontWeight.w500)),
        ),
      );

  List<_Turn> _persistedFollowUps(JobState? job) {
    if (job == null) return const [];
    final out = <_Turn>[];
    for (final e in job.results.entries) {
      final msgs = e.value.messages;
      if (msgs.length <= 2) continue;
      var turnIdx = 0;
      for (var i = 2; i < msgs.length; i++) {
        final role = msgs[i]['role'] ?? 'user';
        final content = msgs[i]['content'] ?? '';
        if (role == 'user') {
          if (turnIdx >= out.length) out.add(_Turn(content));
          turnIdx++;
        } else if (role == 'assistant' && turnIdx > 0 && turnIdx <= out.length) {
          out[turnIdx - 1].answers[e.key] = content;
        }
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    final s = widget.session;
    final consensus = job?.consensus.summary ?? '';
    final persistedTurns = _persistedFollowUps(job);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(VSpace.xs, VSpace.sm, VSpace.sm, VSpace.xs),
          child: Row(children: [
            if (widget.onBack != null) ...[
              VCircleButton(icon: Icons.chevron_left_rounded, size: 30, onTap: widget.onBack),
              const SizedBox(width: 6),
            ] else
              const SizedBox(width: 8),
            Expanded(child: Text(s.title, maxLines: 1, softWrap: false, overflow: TextOverflow.fade, style: VType.callout(weight: FontWeight.w600))),
            const SizedBox(width: 8),
            VPress(
              onTap: widget.onLoad,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(color: VColors.accentBlue, borderRadius: BorderRadius.circular(VRadius.full)),
                child: Text('Load Conversation', style: VType.caption(color: Colors.white, weight: FontWeight.w600)),
              ),
            ),
          ]),
        ),
        Expanded(
          child: VFadeScroll(
            padding: const EdgeInsets.fromLTRB(VSpace.sm, VSpace.xxs, VSpace.sm, VSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              _question(job?.prompt ?? s.title),
              if (consensus.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                  decoration: BoxDecoration(
                    color: VColors.fillRow,
                    borderRadius: BorderRadius.circular(VRadius.row),
                    border: Border.all(color: VColors.borderLight, width: 0.5),
                  ),
                  child: MdText(consensus, style: VType.body(weight: FontWeight.w500)),
                ),
              if (job != null)
                for (final e in job.results.entries)
                  if (e.value.status == 'done' && e.value.text.isNotEmpty)
                    _answer(
                      e.key,
                      e.value.messages.length >= 2 && (e.value.messages[1]['role'] == 'assistant')
                          ? e.value.messages[1]['content']
                          : e.value.text,
                    ),
              for (final t in persistedTurns) ...[
                _question(t.question),
                for (final e in t.answers.entries) _answer(e.key, e.value),
              ],
              for (final t in _turns) ...[
                _question(t.question),
                for (final e in t.answers.entries) _answer(e.key, e.value),
              ],
            ]),
          ),
        ),
        if (job != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(VSpace.sm, 0, VSpace.sm, VSpace.sm),
            child: VRecessed(
              radius: 17,
              padding: const EdgeInsets.fromLTRB(14, 0, 4, 0),
              child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8.5),
                    child: TextField(
                      controller: _ctrl,
                      minLines: 1,
                      maxLines: 4,
                      cursorColor: VColors.textPrimary,
                      textInputAction: TextInputAction.send,
                      style: VType.body(weight: FontWeight.w500),
                      decoration: InputDecoration(
                        hintText: 'Enter message',
                        hintStyle: VType.body(color: const Color(0x99FFFFFF), weight: FontWeight.w400),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: VPress(
                    onTap: _send,
                    child: Container(
                      width: 26,
                      height: 26,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: VColors.fillActive),
                      child: const Icon(Icons.arrow_upward_rounded, size: 15, color: Colors.white),
                    ),
                  ),
                ),
              ]),
            ),
          ),
      ],
    );
  }
}
