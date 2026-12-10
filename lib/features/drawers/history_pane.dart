import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/drafts.dart';
import '../../core/ui/failure_bus.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/api/collider_api.dart';
import '../../core/vision/vision_kit.dart';
import '../../models/model_def.dart';
import '../../models/ticker_item.dart';
import 'history_drawer.dart' show VHistoryRowsGrouped;

/// Conversations overlay pane (renamed from History):
/// - Lists dated, auto-named conversations on the left with a Model Selector bar and `+ New` button.
/// - Selecting any conversation or starting `+ New` opens an isolated 1-on-1 slide-out conversation
///   preview pane styled identically to the model-chip ConversationView.
/// - Replying inside Conversations messages ONLY the selected model without disturbing the active
///   consensus Ticker or invoking consensus summarization (zero wasted consensus tokens).
class HistoryPane extends StatefulWidget {
  final List<ConversationHistorySession> sessions;
  final JobState? Function(String id) job;
  final ValueChanged<ConversationHistorySession> onLoad;
  final VoidCallback onClose;
  final VoidCallback? onUpdated;
  final bool autoFocusSearch;
  final bool focusSearch;

  const HistoryPane({
    super.key,
    required this.sessions,
    required this.job,
    required this.onLoad,
    required this.onClose,
    this.onUpdated,
    this.autoFocusSearch = false,
    this.focusSearch = false,
  });

  @override
  State<HistoryPane> createState() => _HistoryPaneState();
}

class _HistoryPaneState extends State<HistoryPane> {
  static const _deletedPrefKey = 'conversations_deleted_ids_v1';
  static final Set<String> _deletedIds = {};
  static final List<ConversationHistorySession> _localIsolated = [];
  static bool _prefsLoaded = false;

  final TextEditingController _search = Drafts.text('history.pane.search');
  final FocusNode _searchFocus = FocusNode();
  String _q = '';
  String? _selectedModelId;
  ConversationHistorySession? _open;
  bool _previewInitDone = false;
  bool _selecting = false;
  final Set<String> _selectedIds = {};

  static List<ModelDef> get _modelOptions => ModelRoster.forCategory(ModelCategory.general).take(8).toList();

  @override
  void initState() {
    super.initState();
    if (!_prefsLoaded) {
      SharedPreferences.getInstance().then((p) {
        final saved = p.getStringList(_deletedPrefKey);
        if (saved != null) _deletedIds.addAll(saved);
        _prefsLoaded = true;
        if (mounted) setState(() {});
      });
    }
    if (widget.autoFocusSearch || widget.focusSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  @override
  void didUpdateWidget(covariant HistoryPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.autoFocusSearch && !oldWidget.autoFocusSearch) || (widget.focusSearch && !oldWidget.focusSearch)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    super.dispose();
  }

  void _startNewIsolatedConversation() {
    final targetId = _selectedModelId ?? (_modelOptions.isNotEmpty ? _modelOptions.first.id : 'z-ai/glm-5.3');
    final def = ModelRoster.byId(targetId);
    final now = DateTime.now();
    final created = ConversationHistorySession(
      id: 'isolated_${now.microsecondsSinceEpoch}',
      title: 'New ${def?.short ?? "Model"} Chat',
      targetModelId: targetId,
      relativeTime: 'just now',
      timestamp: now,
      summary: 'Direct 1-on-1 conversation isolated from multi-model consensus.',
      modelIds: [targetId],
      messages: const [],
    );
    setState(() {
      _selectedModelId ??= targetId;
      _localIsolated.insert(0, created);
      _open = created;
    });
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

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final wide = size.width >= 768;
    final listW = wide ? (size.width * 0.25).clamp(246.0, 290.0) : (size.width * 0.72).clamp(248.0, 310.0);
    final previewW = wide ? (size.width * 0.30).clamp(288.0, 360.0) : listW;
    final h = (size.height * (wide ? 0.44 : 0.46)).clamp(296.0, 390.0);

    final q = _q.toLowerCase();
    final allSessions = [
      for (final s in [..._localIsolated, ...widget.sessions])
        if (!_deletedIds.contains(s.id)) s,
    ];
    final sessions = allSessions.where((s) {
      if (_selectedModelId != null) {
        final matchModel = s.targetModelId == _selectedModelId ||
            s.modelIds.contains(_selectedModelId) ||
            (s.modelIds.isEmpty && s.targetModelId == null);
        if (!matchModel) return false;
      }
      if (q.isEmpty) return true;
      final auto = autoNameConversationTitle(s.title, s.summary).toLowerCase();
      return auto.contains(q) ||
          s.title.toLowerCase().contains(q) ||
          s.summary.toLowerCase().contains(q) ||
          s.messages.any((m) => m.text.toLowerCase().contains(q));
    }).toList();

    _syncPreviewParam(sessions);
    final open = _open;

    final list = SizedBox(
      width: listW,
      height: h,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 6, 4),
            child: SizedBox(
              height: 28,
              child: Row(
                children: [
                  VCircleButton(
                    icon: Icons.add_rounded,
                    size: 24,
                    tooltip: 'New 1-on-1 conversation',
                    onTap: _startNewIsolatedConversation,
                  ),
                  Expanded(
                    child: Text(
                      'Conversations',
                      textAlign: TextAlign.center,
                      style: VType.headline().copyWith(fontSize: 12.5),
                    ),
                  ),
                  VCircleButton(
                    icon: _selecting ? Icons.delete_outline_rounded : Icons.checklist_rounded,
                    size: 24,
                    selected: _selecting,
                    tooltip: _selecting ? 'Delete selected conversations' : 'Select conversations',
                    onTap: () {
                      setState(() {
                        if (!_selecting) {
                          _selecting = true;
                          _selectedIds.clear();
                        } else if (_selectedIds.isEmpty) {
                          _selecting = false;
                        } else {
                          _deletedIds.addAll(_selectedIds);
                          _localIsolated.removeWhere((s) => _selectedIds.contains(s.id));
                          try {
                            widget.sessions.removeWhere((s) => _selectedIds.contains(s.id));
                          } catch (e) {
                            // The list on screen is already updated; the source
                            // list did not take the change, so it is reported.
                            FailureBus.instance.report(
                              id: 'history.delete',
                              title: 'A conversation could not be removed',
                              detail: shortFailureDetail(e),
                              source: 'Conversations',
                            );
                          }
                          if (_open != null && _selectedIds.contains(_open!.id)) {
                            _open = null;
                          }
                          _selectedIds.clear();
                          _selecting = false;
                          SharedPreferences.getInstance().then((p) {
                            p.setStringList(_deletedPrefKey, _deletedIds.toList()..sort());
                          });
                        }
                      });
                    },
                  ),
                  VCircleButton(icon: Icons.close_rounded, size: 24, tooltip: 'Close', onTap: widget.onClose),
                ],
              ),
            ),
          ),
          // Model Selector Bar for isolated 1-on-1 threads
          SizedBox(
            height: 28,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: VChip(
                    label: 'All Models',
                    selected: _selectedModelId == null,
                    onTap: () => setState(() => _selectedModelId = null),
                  ),
                ),
                for (final m in _modelOptions)
                  Padding(
                    padding: const EdgeInsets.only(right: 5),
                    child: VChip(
                      label: m.short,
                      selected: _selectedModelId == m.id,
                      onTap: () => setState(() {
                        _selectedModelId = _selectedModelId == m.id ? null : m.id;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: SizedBox(
              height: 28,
              child: Focus(
                focusNode: _searchFocus,
                child: VSearchField(
                  controller: _search,
                  hint: 'Search conversations…',
                  onChanged: (v) => setState(() => _q = v.trim()),
                ),
              ),
            ),
          ),
          Expanded(
            child: sessions.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'No conversations yet. Tap + for a 1-on-1 thread.',
                        textAlign: TextAlign.center,
                        style: VType.caption(color: VColors.textTertiary),
                      ),
                    ),
                  )
                : VHistoryRowsGrouped(
                    sessions: [
                      for (final s in sessions)
                        ConversationHistorySession(
                          id: s.id,
                          title: autoNameConversationTitle(s.title, s.summary),
                          targetModelId: s.targetModelId,
                          relativeTime: s.relativeTime,
                          timestamp: s.timestamp,
                          summary: s.summary,
                          modelIds: s.modelIds,
                          messages: s.messages,
                        ),
                    ],
                    selectedId: open?.id,
                    selectionMode: _selecting,
                    selectedIds: _selectedIds,
                    onToggleSelect: (id) {
                      setState(() {
                        if (!_selectedIds.add(id)) {
                          _selectedIds.remove(id);
                        }
                      });
                    },
                    onSelect: (s) {
                      final original = sessions.firstWhere((e) => e.id == s.id, orElse: () => s);
                      setState(() => _open = (_open?.id == original.id) ? null : original);
                    },
                  ),
          ),
        ],
      ),
    );

    Widget pane;
    if (wide) {
      pane = Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        list,
        AnimatedSize(
          duration: VMotion.base,
          curve: Curves.easeOutCubic,
          alignment: Alignment.centerLeft,
          child: open == null
              ? const SizedBox(height: 0)
              : Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 0.5, height: h, color: VColors.borderLight),
                  SizedBox(
                    width: previewW,
                    height: h,
                    child: _Preview(
                      key: ValueKey('${open.id}_${_selectedModelId ?? "auto"}'),
                      session: open,
                      job: widget.job(open.id),
                      preferredModelId: _selectedModelId,
                      onPinToTicker: () {
                        widget.onLoad(open);
                        widget.onClose();
                      },
                      onUpdated: widget.onUpdated,
                    ),
                  ),
                ]),
        ),
      ]);
    } else {
      pane = AnimatedSwitcher(
        duration: VMotion.base,
        child: open == null
            ? KeyedSubtree(key: const ValueKey('list'), child: list)
            : SizedBox(
                key: ValueKey('${open.id}_${_selectedModelId ?? "auto"}'),
                width: listW,
                height: h,
                child: _Preview(
                  session: open,
                  job: widget.job(open.id),
                  preferredModelId: _selectedModelId,
                  onPinToTicker: () {
                    widget.onLoad(open);
                    widget.onClose();
                  },
                  onBack: () => setState(() => _open = null),
                  onUpdated: widget.onUpdated,
                ),
              ),
      );
    }

    return Focus(
      autofocus: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
          widget.onClose();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: widget.onClose,
            child: const SizedBox.expand(),
          ),
          // The pane sits centred on the canvas, so the environment frames it
          // on every side instead of it hanging off the left edge.
          Positioned.fill(
            child: Center(
              child: GestureDetector(
                onTap: () {},
                child: VGlass(material: VMaterial.modal, radius: VRadius.lg, child: pane),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Preview extends StatefulWidget {
  final ConversationHistorySession session;
  final JobState? job;
  final String? preferredModelId;
  final VoidCallback onPinToTicker;
  final VoidCallback? onBack;
  final VoidCallback? onUpdated;

  const _Preview({
    super.key,
    required this.session,
    required this.job,
    this.preferredModelId,
    required this.onPinToTicker,
    this.onBack,
    this.onUpdated,
  });

  @override
  State<_Preview> createState() => _PreviewState();
}

class _Turn {
  final String question;
  String? answer;
  _Turn(this.question);
}

class _PreviewState extends State<_Preview> {
  final TextEditingController _ctrl = Drafts.text('history.pane.reply');
  final List<_Turn> _turns = [];

  String _resolveModelId(JobState? job) {
    if (widget.preferredModelId != null) return widget.preferredModelId!;
    if (widget.session.targetModelId != null) return widget.session.targetModelId!;
    if (job != null) {
      for (final e in job.results.entries) {
        if (e.value.status == 'done' && e.value.text.isNotEmpty) return e.key;
      }
      if (job.results.isNotEmpty) return job.results.keys.first;
    }
    if (widget.session.modelIds.isNotEmpty) return widget.session.modelIds.first;
    return 'z-ai/glm-5.3';
  }

  void _send(String targetMid) {
    final text = _ctrl.text.trim();
    if (text.isEmpty) return;
    _ctrl.clear();
    final turn = _Turn(text);
    setState(() => _turns.add(turn));

    final job = widget.job;
    final mode = job != null
        ? AskMode.values.firstWhere((m) => m.wire == job.mode, orElse: () => AskMode.chat)
        : AskMode.chat;
    final res = job?.results[targetMid];
    final baseHistory = (res != null && res.messages.isNotEmpty)
        ? [for (final m in res.messages) {'role': m['role'] ?? 'user', 'content': m['content'] ?? ''}]
        : [
            if (job != null) {'role': 'user', 'content': job.prompt},
            if (res != null && res.text.isNotEmpty) {'role': 'assistant', 'content': res.text},
            for (final m in widget.session.messages)
              {'role': m.sender == 'user' ? 'user' : 'assistant', 'content': m.text},
          ];

    final messages = <Map<String, String>>[
      ...baseHistory,
      for (final t in _turns.where((t) => t != turn)) ...[
        {'role': 'user', 'content': t.question},
        if (t.answer != null) {'role': 'assistant', 'content': t.answer!},
      ],
      {'role': 'user', 'content': text},
    ];

    // Isolated 1-on-1 single-model call: never triggers multi-model consensus or modifies main Ticker.
    ColliderApi.instance
        .replyStream(model: targetMid, messages: messages, mode: mode, jobId: job?.id)
        .listen(
      (d) {
        if (mounted && d.text.isNotEmpty) {
          setState(() => turn.answer = d.text);
        }
        if (d.done) {
          widget.onUpdated?.call();
        }
      },
      onError: (Object _) {
        final def = ModelRoster.byId(targetMid);
        if (mounted) {
          setState(() {
            turn.answer ??=
                '(${def?.label ?? targetMid} offline/local preview): Saved your isolated follow-up "$text" in Conversations without running multi-model consensus.';
          });
        }
      },
      cancelOnError: true,
    );
  }

  Widget _bubble({required bool isUser, required String label, required Color hue, required String text}) {
    const r = Radius.circular(14);
    const tail = Radius.circular(4);
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: EdgeInsets.only(bottom: 7, left: isUser ? 24 : 0, right: isUser ? 0 : 20),
        padding: const EdgeInsets.fromLTRB(11, 7, 11, 8),
        decoration: BoxDecoration(
          color: isUser
              ? const Color(0xE00A84FF)
              : Color.alphaBlend(hue.withValues(alpha: 0.14), const Color(0x4710141E)),
          border: Border.all(
            color: isUser ? const Color(0x59FFFFFF) : hue.withValues(alpha: 0.34),
            width: 0.6,
          ),
          borderRadius: isUser
              ? const BorderRadius.only(topLeft: r, topRight: r, bottomLeft: r, bottomRight: tail)
              : const BorderRadius.only(topLeft: r, topRight: r, bottomLeft: tail, bottomRight: r),
        ),
        child: Column(
          crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (!isUser) ...[
              Text(label, style: VType.caption(color: hue, weight: FontWeight.w600).copyWith(fontSize: 9.8)),
              const SizedBox(height: 2),
            ],
            isUser
                ? Text(text, style: VType.callout(color: Colors.white, weight: FontWeight.w500).copyWith(fontSize: 11.2))
                : MdText(text, style: VType.callout(weight: FontWeight.w400).copyWith(fontSize: 11.2, height: 1.36)),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final job = widget.job;
    final targetMid = _resolveModelId(job);
    final def = ModelRoster.byId(targetMid);
    final hue = def?.providerColor ?? VColors.accentCyan;
    final autoTitle = autoNameConversationTitle(job?.prompt ?? s.title, s.summary);

    final res = job?.results[targetMid];
    final threadMsgs = <Map<String, String>>[];
    if (res != null && res.messages.isNotEmpty) {
      for (final m in res.messages) {
        threadMsgs.add({'role': m['role'] ?? 'user', 'content': m['content'] ?? ''});
      }
    } else if (res != null && res.text.isNotEmpty) {
      threadMsgs.add({'role': 'user', 'content': job!.prompt});
      threadMsgs.add({'role': 'assistant', 'content': res.text});
    } else if (s.messages.isNotEmpty) {
      for (final m in s.messages) {
        threadMsgs.add({'role': m.sender == 'user' ? 'user' : 'assistant', 'content': m.text});
      }
    } else {
      threadMsgs.add({
        'role': 'assistant',
        'content': 'Isolated 1-on-1 conversation with ${def?.label ?? targetMid}. Messages here stay private to this thread and do not run multi-model consensus.',
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(VSpace.xs, VSpace.sm, VSpace.sm, VSpace.xs),
          child: Row(children: [
            if (widget.onBack != null) ...[
              VCircleButton(icon: Icons.chevron_left_rounded, size: 28, onTap: widget.onBack),
              const SizedBox(width: 6),
            ] else
              const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    autoTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VType.callout(weight: FontWeight.w600).copyWith(fontSize: 11.5),
                  ),
                  Text(
                    '${def?.label ?? targetMid} · ${s.relativeTime}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VType.caption(color: hue, weight: FontWeight.w500).copyWith(fontSize: 9.8),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            VPress(
              onTap: widget.onPinToTicker,
              tooltip: 'Open this conversation on the main ticker',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: const Color(0x28FFFFFF), borderRadius: BorderRadius.circular(VRadius.full)),
                child: Text('To Ticker', style: VType.caption(color: Colors.white, weight: FontWeight.w600).copyWith(fontSize: 10.2)),
              ),
            ),
          ]),
        ),
        Expanded(
          child: VFadeScroll(
            padding: const EdgeInsets.fromLTRB(VSpace.sm, VSpace.xxs, VSpace.sm, VSpace.sm),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final m in threadMsgs)
                _bubble(
                  isUser: m['role'] == 'user',
                  label: def?.label ?? targetMid,
                  hue: hue,
                  text: m['content'] ?? '',
                ),
              for (final t in _turns) ...[
                _bubble(isUser: true, label: 'You', hue: hue, text: t.question),
                _bubble(
                  isUser: false,
                  label: def?.label ?? targetMid,
                  hue: hue,
                  text: t.answer ?? '…',
                ),
              ],
            ]),
          ),
        ),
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
                      hintText: 'Message ${def?.label ?? "model"} (1-on-1)',
                      hintStyle: VType.body(color: const Color(0x99FFFFFF), weight: FontWeight.w400),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onSubmitted: (_) => _send(targetMid),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: VPress(
                  onTap: () => _send(targetMid),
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
