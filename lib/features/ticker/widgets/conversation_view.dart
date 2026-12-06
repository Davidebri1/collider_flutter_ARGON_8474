import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';
import '../../../models/ticker_item.dart';
import '../../../core/vision/vision_kit.dart';
import '../../../core/api/collider_api.dart';
import '../../../core/drafts.dart';
import '../../../core/platform/open_url.dart';

/// One model's conversation, opened, with centered auto-named conversation header.
class ConversationView extends StatefulWidget {
  final TickerItem item;
  final String? conversationTitle;
  final VoidCallback onClose;
  final void Function(String replyText, List<String> files)? onSendReply;
  final VoidCallback? onOpenBrowser;
  final void Function(TickerMessage message)? onTapMessage;
  final VoidCallback? onOpenLocalHistory;
  final VoidCallback? onSend; // the conversation through the share sheet
  final VoidCallback? onOpen; // the conversation as a document
  final bool attached;
  final bool fill;

  const ConversationView({
    super.key,
    required this.item,
    this.conversationTitle,
    required this.onClose,
    this.onSendReply,
    this.onOpenBrowser,
    this.onTapMessage,
    this.onOpenLocalHistory,
    this.onSend,
    this.onOpen,
    this.attached = false,
    this.fill = false,
  });

  @override
  State<ConversationView> createState() => _ConversationViewState();
}

class _ConversationViewState extends State<ConversationView> {
  late final TextEditingController _reply = Drafts.text('reply:${widget.item.modelDef.id}');
  late final TextEditingController _search = Drafts.text('conversation.search:${widget.item.modelDef.id}');
  bool _searching = false;
  String _filter = '';
  late final List<String> _files = Drafts.files('reply:${widget.item.modelDef.id}');
  final ScrollController _scroll = ScrollController();
  final GlobalKey _latestAnchorKey = GlobalKey();

  /// R11: A new reply anchors to the top of that reply (not the bottom of the thread).
  void _anchorToLatestReply({bool animate = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _latestAnchorKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          alignment: 0.0,
          duration: animate ? const Duration(milliseconds: 200) : Duration.zero,
          curve: Curves.easeOutCubic,
        );
      } else if (_scroll.hasClients) {
        _scroll.jumpTo(0.0);
      }
    });
  }

  @override
  void initState() {
    super.initState();
    if (widget.item.conversation.length > 2) {
      _anchorToLatestReply();
    }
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
    if (b.length > a.length && _scroll.hasClients) {
      _anchorToLatestReply(animate: true);
    }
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

  void _submit() {
    final text = _reply.text.trim();
    if (text.isEmpty && _files.isEmpty) return;
    widget.onSendReply?.call(text, List.of(_files));
    Drafts.sent('reply:${widget.item.modelDef.id}');
    setState(() {});
  }

  Future<void> _attach() async {
    try {
      final res = await FilePicker.platform.pickFiles(allowMultiple: true, withData: true);
      if (res == null) return;
      for (final f in res.files) {
        if (f.bytes == null) continue;
        final saved = await ColliderApi.instance.uploadFile(f.name, f.bytes!);
        if (saved != null && mounted) setState(() => _files.add(saved));
        Drafts.touch();
      }
    } catch (e) { debugPrint('<swallowed error> ' + e.toString()); }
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
      VMenuItem(Icons.attach_file_rounded, 'Attach', _attach),
      if (widget.onOpenLocalHistory != null) VMenuItem(Icons.forum_outlined, 'Conversations', widget.onOpenLocalHistory!),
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
    final headerTitle = (widget.conversationTitle != null && widget.conversationTitle!.trim().isNotEmpty)
        ? widget.conversationTitle!
        : item.modelDef.label;
    return Column(
      mainAxisSize: widget.fill ? MainAxisSize.max : MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.attached)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 0, 4),
            child: SizedBox(
              height: 28,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    left: 56,
                    right: 56,
                    child: Center(
                      child: Text(
                        headerTitle,
                        maxLines: 1,
                        softWrap: false,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: VType.callout(weight: FontWeight.w600),
                      ),
                    ),
                  ),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Builder(builder: (c) => VCircleButton(icon: Icons.more_horiz_rounded, size: 26, tooltip: 'More', onTap: () => _menu(c))),
                        const SizedBox(width: 2),
                        VCircleButton(icon: Icons.keyboard_arrow_up_rounded, size: 26, tooltip: 'Fold', onTap: widget.onClose),
                      ],
                    ),
                  ),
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
          child: EdgeFade(
            axis: Axis.vertical,
            fadeHeight: 22,
            focus: FadeFocus.bottom,
            child: ListView.builder(
              controller: _scroll,
              shrinkWrap: true,
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 6),
              itemCount: shown.length + (drafting ? 1 : 0),
              itemBuilder: (_, i) {
                if (i == shown.length) {
                  return Align(
                    key: _latestAnchorKey,
                    alignment: Alignment.centerLeft,
                    child: _Bubble(
                      isUser: false,
                      providerColor: item.modelDef.providerColor,
                      child: const _Drafting(),
                    ),
                  );
                }
                final m = shown[i];
                final isUser = m.sender == 'user';
                final t = m.timestamp;
                final time = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
                final isLatestReply = !drafting &&
                    ((!isUser && i == shown.length - 1) ||
                        (i == shown.length - 1 && shown.length > 1 && shown.last.sender != 'user'));
                return Align(
                  key: isLatestReply ? _latestAnchorKey : null,
                  alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: GestureDetector(
                    onLongPressStart: (d) => _messageMenu(d.globalPosition, m),
                    onSecondaryTapDown: (d) => _messageMenu(d.globalPosition, m),
                    child: VPress(
                      onTap: () => widget.onTapMessage?.call(m),
                      child: _Bubble(
                        isUser: isUser,
                        providerColor: item.modelDef.providerColor,
                        child: Column(
                          crossAxisAlignment: isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                            isUser
                                ? Text(m.text, style: VType.body(color: Colors.white, weight: FontWeight.w500))
                                : MdText(m.text),
                            const SizedBox(height: 3),
                            Text(
                              time,
                              style: VType.caption(
                                color: isUser ? const Color(0xCCFFFFFF) : VColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        if (_files.isNotEmpty) ...[
          const SizedBox(height: VSpace.xs),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final f in _files)
                VChip(
                  label: f.length > 22 ? '${f.substring(0, 21)}…' : f,
                  selected: true,
                  onTap: () {
                    setState(() => _files.remove(f));
                    Drafts.touch();
                  },
                ),
            ],
          ),
        ],
        const SizedBox(height: VSpace.xs),
        VRecessed(
          radius: 20,
          padding: EdgeInsets.fromLTRB(widget.attached ? 4 : 14, 0, 4, 0),
          child: SizedBox(
            height: 40,
            child: Row(
              children: [
                if (widget.attached) ...[
                  Builder(builder: (c) => VCircleButton(icon: Icons.more_horiz_rounded, size: 32, tooltip: 'More', onTap: () => _menu(c))),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: TextField(
                    controller: _reply,
                    cursorColor: VColors.textPrimary,
                    style: VType.body(weight: FontWeight.w500),
                    decoration: InputDecoration(
                      hintText: 'Reply to ${item.modelDef.label}',
                      hintStyle: VType.body(color: VColors.textTertiary, weight: FontWeight.w400),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onSubmitted: (_) => _submit(),
                  ),
                ),
                VCircleButton(icon: Icons.arrow_upward_rounded, size: 32, selected: true, tooltip: 'Send', onTap: _submit),
              ],
            ),
          ),
        ),
      ],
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

class _Bubble extends StatelessWidget {
  final bool isUser;
  final Color? providerColor;
  final Widget child;
  const _Bubble({required this.isUser, this.providerColor, required this.child});

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(16);
    const tail = Radius.circular(4);
    final hue = providerColor ?? VColors.accentBlue;
    return Container(
      margin: EdgeInsets.only(
        top: 4,
        bottom: 4,
        left: isUser ? 36 : 0,
        right: isUser ? 0 : 24,
      ),
      constraints: const BoxConstraints(maxWidth: 310),
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 7),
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
      child: child,
    );
  }
}
