// E.D. — Collider — Signed: Gemini 4 Argon (2026-10-27)
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../../../models/ticker_item.dart';
import '../../../core/vision/vision_kit.dart';
import '../../../core/api/collider_api.dart';
import '../../../core/drafts.dart';
import '../../../core/platform/open_url.dart';
import '../../../core/theme/edge_fade.dart';
import '../../../features/prompt/floating_prompt.dart';
import 'chat_bubble.dart';

/// One model's conversation, opened.
class ConversationView extends StatefulWidget {
  final TickerItem item;
  final VoidCallback onClose;
  final void Function(String replyText, List<String> files)? onSendReply;
  final VoidCallback? onOpenBrowser;
  final void Function(TickerMessage message)? onTapMessage;
  final VoidCallback? onOpenLocalHistory;
  final VoidCallback? onSend; // the conversation through the share sheet
  final VoidCallback? onOpen; // the conversation as a document
  final bool attached;
  final bool fill;

  /// The composer in the card is the same composer as the global one, with its
  /// own draft: modes, attachments, voice and Private all work here too.
  final MessageMode mode;
  final bool incognito;
  final ValueChanged<MessageMode>? onMode;
  final ValueChanged<bool>? onIncognito;
  final String? voice;
  final ValueChanged<bool>? onVoiceChat;
  final VoidCallback? onMic;

  const ConversationView({
    super.key,
    required this.item,
    required this.onClose,
    this.onSendReply,
    this.onOpenBrowser,
    this.onTapMessage,
    this.onOpenLocalHistory,
    this.onSend,
    this.onOpen,
    this.attached = false,
    this.fill = false,
    this.mode = MessageMode.standard,
    this.incognito = false,
    this.onMode,
    this.onIncognito,
    this.voice,
    this.onVoiceChat,
    this.onMic,
  });

  @override
  State<ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<ConversationView> {
  late final TextEditingController _search = Drafts.text('conversation.search:${widget.item.modelDef.id}');
  bool _searching = false;
  String _filter = '';
  final ScrollController _scroll = ScrollController();

  /// The card's own draft. The Edit action writes here; the composer reads it.
  String get _draftKey => 'reply:${widget.item.modelDef.id}';
  TextEditingController get _reply => Drafts.text(_draftKey);

  @override
  void initState() {
    super.initState();
    if (widget.item.conversation.length > 1) _revealNewest();
  }

  /// The newest exchange is brought to the top of the view and read downward —
  /// the way a thread is read. Nothing jumps to the bottom of the conversation.
  ///
  /// The list is laid out newest-first, so the newest turn is on screen the
  /// moment the card opens. (Seeking to an off-screen index does not work:
  /// a lazily built item has no context yet, so the scroll silently did
  /// nothing and the card opened on the oldest turn instead.)
  void _revealNewest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      if (_scroll.offset <= 0) {
        _scroll.jumpTo(0);
        return;
      }
      _scroll.animateTo(0, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(ConversationView old) {
    super.didUpdateWidget(old);
    final a = old.item.conversation, b = widget.item.conversation;
    final grew = b.length != a.length || (b.isNotEmpty && a.isNotEmpty && b.last.text.length != a.last.text.length) || widget.item.isStreaming != old.item.isStreaming;
    if (!grew) return;
    _revealNewest();
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 1),
      behavior: SnackBarBehavior.floating,
      backgroundColor: VColors.glassDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VRadius.full)),
      margin: EdgeInsets.fromLTRB(MediaQuery.sizeOf(context).width * 0.24, 0, MediaQuery.sizeOf(context).width * 0.24, 100),
      elevation: 0,
      content: Text(text, textAlign: TextAlign.center, style: VType.callout()),
    ));
  }

  Future<void> _save(TickerMessage m) async {
    final words = m.text.replaceAll(RegExp(r'[#*_`>\[\]\n]'), ' ').trim().split(RegExp(r'\s+')).take(6).join(' ');
    final name = await ColliderApi.instance.saveGenerated('${widget.item.modelDef.label} - $words.md', m.text, model: widget.item.modelDef.label);
    if (mounted) _toast(name == null ? 'Not saved' : 'Saved to Files');
  }

  void _messageMenu(Offset at, TickerMessage m) {
    showVMenu(context, at, [
      VMenuItem(Icons.copy_rounded, 'Copy', () {
        Clipboard.setData(ClipboardData(text: m.text));
        _toast('Copied');
      }),
      VMenuItem(Icons.bookmark_border_rounded, 'Save', () => _save(m)),
      VMenuItem(Icons.edit_rounded, 'Edit', () => setState(() {
            _reply.text = m.text;
            _reply.selection = TextSelection.collapsed(offset: m.text.length);
          })),
      if (canShareText) VMenuItem(Icons.ios_share_rounded, 'Share', () => shareText(m.text)),
    ]);
  }

  void _menu(BuildContext anchor) {
    final box = anchor.findRenderObject() as RenderBox;
    final at = box.localToGlobal(Offset(box.size.width, box.size.height));
    showVMenu(context, at, align: VMenuAlign.end, [
      VMenuItem(Icons.search_rounded, 'Search', () => setState(() {
            _searching = !_searching;
            if (!_searching) _filter = '';
          }), checked: _searching),
      if (widget.onOpenLocalHistory != null) VMenuItem(Icons.history_rounded, 'History', widget.onOpenLocalHistory!),
      if (widget.onOpenBrowser != null) VMenuItem(Icons.language_rounded, 'Browser', widget.onOpenBrowser!),
      if (widget.onSend != null) VMenuItem(Icons.ios_share_rounded, 'Send', widget.onSend!, apart: true),
      if (widget.onOpen != null) VMenuItem(Icons.open_in_new_rounded, 'Open', widget.onOpen!),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final shown = [
      for (final m in item.conversation)
        if (_filter.isEmpty || m.text.toLowerCase().contains(_filter)) m,
    ];
    final drafting = item.isStreaming && (item.conversation.isEmpty || item.conversation.last.sender == 'user');
    // Newest first: the open card always starts on the latest exchange.
    final ordered = shown.reversed.toList();
    return Column(
      mainAxisSize: widget.fill ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 6, 4),
          child: SizedBox(
            height: 28,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    item.modelDef.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: VType.headline(
                            color: VColors.textPrimary, weight: FontWeight.w600)
                        .copyWith(fontSize: 13),
                  ),
                ),
                Builder(
                    builder: (c) => _HeaderGlyph(
                        icon: Icons.more_horiz_rounded,
                        tooltip: 'More',
                        onTap: () => _menu(c))),
                const SizedBox(width: 2),
                _HeaderGlyph(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onTap: widget.onClose),
              ],
            ),
          ),
        ),
        if (_searching) ...[
          VSearchField(controller: _search, hint: 'Search', height: 32, onChanged: (v) => setState(() => _filter = v.toLowerCase())),
          const SizedBox(height: VSpace.xs),
        ],
        Flexible(
          fit: widget.fill ? FlexFit.tight : FlexFit.loose,
          // The newest sits at the top, so older turns recede downward past the
          // card's edge instead of being sliced by it.
          child: EdgeFade(
            focus: FadeFocus.top,
            fadeHeight: 16,
            child: LayoutBuilder(builder: (context, c) {
              final maxUser = c.maxWidth * 0.78;
              final maxModel = c.maxWidth * 0.86;
              return ListView.builder(
                controller: _scroll,
                shrinkWrap: true,
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: ordered.length + (drafting ? 1 : 0),
                itemBuilder: (_, i) {
                  if (drafting && i == 0) {
                    return ChatBubble(
                      isUser: false,
                      providerColor: item.modelDef.providerColor,
                      time: '',
                      modelLabel: item.modelDef.label,
                      maxWidth: maxModel,
                      child: const _Drafting(),
                    );
                  }
                  final j = drafting ? i - 1 : i;
                  final m = ordered[j];
                  final isLast = j == 0 &&
                      widget.item.conversation.isNotEmpty &&
                      widget.item.conversation.last.sender != 'user' &&
                      !widget.item.isStreaming;
                  final isUser = m.sender == 'user';
                  final t = m.timestamp;
                  final time =
                      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                  return GestureDetector(
                    onLongPressStart: (d) => _messageMenu(d.globalPosition, m),
                    onSecondaryTapDown: (d) => _messageMenu(d.globalPosition, m),
                    child: VPress(
                      onTap: () => widget.onTapMessage?.call(m),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Expanded(
                            child: ChatBubble(
                              isUser: isUser,
                              providerColor: item.modelDef.providerColor,
                              time: time,
                              modelLabel:
                                  isUser ? 'You' : item.modelDef.label,
                              maxWidth: isUser ? maxUser : maxModel,
                              child: isUser
                                  ? Text(m.text,
                                      style: VType.body(
                                          color: const Color(0xFF0D1220),
                                          weight: FontWeight.w500))
                                  : MdText(m.text,
                                      style: VType.body(
                                          color: VColors.textPrimary)),
                            ),
                          ),
                          if (isLast && !isUser)
                            Padding(
                              padding:
                                  const EdgeInsets.only(left: 4, bottom: 2),
                              child: VHoverGlyph(
                                icon: Icons.edit_outlined,
                                size: 20,
                                tooltip: 'Edit',
                                onTap: () => setState(() {
                                  _reply.text = m.text;
                                  _reply.selection = TextSelection.collapsed(
                                      offset: m.text.length);
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              );
            }),
          ),
        ),
        if (item.failed && !item.isStreaming)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: Row(
              children: [
                const Icon(Icons.error_outline_rounded, size: 13, color: VHue.orange),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'No response from ${item.modelDef.label}. Try again.',
                    maxLines: 2,
                    style: VType.metaCaption(color: VColors.textTertiary),
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: VSpace.xs),
        FloatingPrompt(
          key: ValueKey('reply-composer-${item.modelDef.id}'),
          draftKey: _draftKey,
          summoned: false,
          busy: item.isStreaming,
          mode: widget.mode,
          incognito: widget.incognito,
          onMode: (m) => widget.onMode?.call(m),
          onIncognito: (v) => widget.onIncognito?.call(v),
          onSubmitPrompt: (text, files) {
            if (text.trim().isEmpty) return;
            widget.onSendReply?.call(text, files);
          },
          onSummon: () {},
          onTuck: () {},
          voice: widget.voice,
          onVoiceChat: widget.onVoiceChat,
          onMic: widget.onMic,
        ),
      ],
    );
  }
}

/// A mark on the glass: no capsule, no circle, only the glyph itself.
class _HeaderGlyph extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  const _HeaderGlyph(
      {required this.icon, required this.tooltip, required this.onTap});

  @override
  State<_HeaderGlyph> createState() => _HeaderGlyphState();
}

class _HeaderGlyphState extends State<_HeaderGlyph> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: Semantics(
        button: true,
        label: widget.tooltip,
        child: VPress(
          onTap: widget.onTap,
          tooltip: widget.tooltip,
          child: SizedBox(
            width: 26,
            height: 26,
            child: Center(
              child: Icon(widget.icon,
                  size: 16,
                  color: _over ? VColors.textPrimary : VColors.textTertiary),
            ),
          ),
        ),
      ),
    );
  }
}

class _Drafting extends StatefulWidget {
  const _Drafting();
  @override
  State<_Drafting> createState() => _DraftingState();
}

class _DraftingState extends State<_Drafting> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 18,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Row(mainAxisSize: MainAxisSize.min, children: [
            for (var i = 0; i < 3; i++)
              Container(
                width: 7,
                height: 7,
                margin: EdgeInsets.only(right: i < 2 ? 5 : 0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.3 + 0.6 * (1 - ((_c.value * 3 - i) % 3).clamp(0.0, 1.0))),
                ),
              ),
          ]),
        ),
      );
}
