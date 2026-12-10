// Convene composer.
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/api/collider_api.dart';
import '../../core/drafts.dart';
import '../../core/thinking/thinking_settings.dart';
import '../../core/ui/failure_bus.dart';
import '../../core/vision/vision_kit.dart';
import '../../core/voice/voice.dart';

class FloatingPrompt extends StatefulWidget {
  static final ValueNotifier<String?> attach = ValueNotifier(null);

  final bool summoned;
  final bool busy;
  final AskMode mode;
  final bool incognito;
  final ValueChanged<AskMode> onMode;
  final ValueChanged<bool> onIncognito;

  /// The reasoning effort the models in play are answering at.
  final ThinkingLevel thinkingLevel;

  /// Sets the reasoning effort for every model in play.
  final ValueChanged<ThinkingLevel>? onThinking;
  final void Function(String prompt, List<String> attachments) onSubmitPrompt;
  final VoidCallback onSummon;
  final VoidCallback onTuck;
  final String? continuingTitle;
  final VoidCallback? onNewConversation;

  final String? voice;
  final ValueChanged<bool>? onVoiceChat;
  final VoidCallback? onMic;

  const FloatingPrompt({
    super.key,
    required this.summoned,
    required this.mode,
    required this.incognito,
    required this.onMode,
    required this.onIncognito,
    this.thinkingLevel = ThinkingLevel.high,
    this.onThinking,
    required this.onSubmitPrompt,
    required this.onSummon,
    required this.onTuck,
    this.busy = false,
    this.continuingTitle,
    this.onNewConversation,
    this.voice,
    this.onVoiceChat,
    this.onMic,
  });

  @override
  State<FloatingPrompt> createState() => _FloatingPromptState();
}

class _FloatingPromptState extends State<FloatingPrompt> {
  final TextEditingController _ctrl = Drafts.text('composer');
  final FocusNode _focus = FocusNode();
  final List<String> _files = Drafts.files('composer');
  final GlobalKey _optionsButton = GlobalKey();
  final GlobalKey _thinkingButton = GlobalKey();
  bool _menuOpen = false;

  @override
  void initState() {
    super.initState();
    FloatingPrompt.attach.addListener(_attached);
  }

  void _attached() {
    final f = FloatingPrompt.attach.value;
    if (f == null) return;
    FloatingPrompt.attach.value = null;
    if (mounted && !_files.contains(f)) setState(() => _files.add(f));
    Drafts.touch();
  }

  @override
  void didUpdateWidget(covariant FloatingPrompt old) {
    super.didUpdateWidget(old);
    if (widget.summoned && !old.summoned) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _focus.requestFocus());
    }
    if (!widget.summoned && old.summoned) _closeMenu();
  }

  @override
  void dispose() {
    FloatingPrompt.attach.removeListener(_attached);
    _focus.dispose();
    super.dispose();
  }

  void _closeMenu() {
    if (!_menuOpen) return;
    _menuOpen = false;
    Navigator.of(context, rootNavigator: true).maybePop();
  }

  void _submit() {
    final text = _ctrl.text.trim();
    if (text.isEmpty || widget.busy) return;
    widget.onSubmitPrompt(text, List.of(_files));
    Drafts.sent('composer');
    _closeMenu();
  }

  Future<void> _attach() async {
    _closeMenu();
    try {
      final r = await FilePicker.platform.pickFiles(allowMultiple: true, withData: true);
      if (r == null) return;
      for (final f in r.files) {
        if (f.bytes == null) continue;
        final saved = await ColliderApi.instance.uploadFile(f.name, f.bytes!);
        if (saved != null && mounted) setState(() => _files.add(saved));
        Drafts.touch();
      }
    } catch (e) {
      // Nothing was attached. The reason is shown and the picker is offered
      // again, rather than the file quietly disappearing.
      FailureBus.instance.report(
        id: 'composer.attach',
        title: 'A file could not be attached',
        detail: shortFailureDetail(e),
        source: 'Composer',
        onRetry: _attach,
      );
    }
  }

  @override
  Widget build(BuildContext context) => _open();

  /// The options list is a real overlay. It never joins the composer's layout,
  /// so opening it cannot resize, push, or bounce anything on the work canvas.
  Future<void> _openOptions() async {
    if (_menuOpen) {
      _closeMenu();
      return;
    }
    final box = _optionsButton.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final at = box.localToGlobal(Offset.zero);
    final cont = widget.continuingTitle?.trim() ?? '';
    final items = <VMenuItem>[
      if (cont.isNotEmpty && widget.onNewConversation != null)
        VMenuItem(Icons.add_comment_outlined, 'New Conversation', () {
          _closeMenu();
          widget.onNewConversation!();
        }),
      VMenuItem(Icons.attach_file_rounded, 'Attach', _attach),
      for (final m in AskMode.values.where((m) => m != AskMode.chat))
        VMenuItem(m.icon, m.label, () => widget.onMode(widget.mode == m ? AskMode.chat : m), checked: widget.mode == m),
      if (widget.onVoiceChat != null && Voice.instance.supported)
        VMenuItem(Icons.mic_rounded, 'Voice Chat', () {
          _closeMenu();
          widget.onVoiceChat!(widget.voice == null);
        }, checked: widget.voice != null),
      VMenuItem(Icons.visibility_off_outlined, 'Private', () => widget.onIncognito(!widget.incognito), checked: widget.incognito),
    ];
    _menuOpen = true;
    await showVMenu(context, at, items, align: VMenuAlign.start);
    _menuOpen = false;
  }

  /// The reasoning level is chosen from a small, bounded list. It is a real
  /// setting on every model, not a one-off for the next question.
  Future<void> _openThinking() async {
    if (widget.onThinking == null) return;
    if (_menuOpen) {
      _closeMenu();
      return;
    }
    final box = _thinkingButton.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final at = box.localToGlobal(Offset.zero);
    final items = <VMenuItem>[
      for (final level in ThinkingLevel.values)
        VMenuItem(
          _levelIcon(level),
          level.label,
          () {
            _closeMenu();
            widget.onThinking!(level);
          },
          checked: widget.thinkingLevel == level,
        ),
    ];
    _menuOpen = true;
    await showVMenu(context, at, items, align: VMenuAlign.start);
    _menuOpen = false;
  }

  /// A step count, so the four levels read as one scale.
  static IconData _levelIcon(ThinkingLevel level) => switch (level) {
        ThinkingLevel.off => Icons.remove_circle_outline_rounded,
        ThinkingLevel.low => Icons.looks_one_rounded,
        ThinkingLevel.medium => Icons.looks_two_rounded,
        ThinkingLevel.high => Icons.looks_3_rounded,
      };

  Widget _open() {
    final chosen = <Widget>[
      if (widget.onThinking != null)
        KeyedSubtree(
          key: _thinkingButton,
          child: VChip(
            label: 'Thinking · ${widget.thinkingLevel.label}',
            selected: true,
            onTap: _openThinking,
          ),
        ),
      if (widget.mode != AskMode.chat) VChip(label: widget.mode.label, selected: true, onTap: () => widget.onMode(AskMode.chat)),
      if (widget.voice != null) VChip(label: 'Voice Chat', selected: true, onTap: () => widget.onVoiceChat?.call(false)),
      if (widget.incognito) VChip(label: 'Private', selected: true, onTap: () => widget.onIncognito(false)),
      for (final f in _files)
        VChip(
            label: () {
              final n = f.split('/').last;
              return n.length > 22 ? '${n.substring(0, 21)}…' : n;
            }(),
            selected: true,
            onTap: () {
              setState(() => _files.remove(f));
              Drafts.touch();
            }),
    ];
    return VGlass(
      key: const ValueKey('open'),
      material: VMaterial.elevated,
      radius: 26,
      padding: const EdgeInsets.fromLTRB(VSpace.xs, 6, VSpace.xs, 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (chosen.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Wrap(spacing: 6, runSpacing: 6, children: chosen),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              VCircleButton(
                key: _optionsButton,
                icon: Icons.add_rounded,
                size: 34,
                selected: true,
                tooltip: 'Options',
                onTap: _openOptions,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: VRecessed(
                  radius: 18,
                  padding: const EdgeInsets.fromLTRB(14, 0, 5, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: TextField(
                            controller: _ctrl,
                            focusNode: _focus,
                            minLines: 1,
                            maxLines: 5,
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
                            onSubmitted: (_) => _submit(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: widget.voice != null && widget.onMic != null
                            ? _MicButton(
                                phase: widget.voice!,
                                busy: widget.busy,
                                onTap: () => _ctrl.text.trim().isEmpty ? widget.onMic!() : _submit(),
                              )
                            : _SendButton(busy: widget.busy, onTap: _submit),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

}

class _MicButton extends StatelessWidget {
  final String phase;
  final bool busy;
  final VoidCallback onTap;
  const _MicButton({required this.phase, required this.busy, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final listening = phase == 'listening';
    return VPress(
      onTap: onTap,
      child: ValueListenableBuilder<double>(
        valueListenable: Voice.instance.level,
        builder: (_, level, __) => SizedBox(
          width: 26,
          height: 26,
          child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
            if (listening)
              AnimatedContainer(
                duration: const Duration(milliseconds: 80),
                width: 26 + 14 * level,
                height: 26 + 14 * level,
                decoration: BoxDecoration(shape: BoxShape.circle, color: VHue.red.withValues(alpha: 0.28)),
              ),
            AnimatedContainer(
              duration: VMotion.base,
              width: 26,
              height: 26,
              decoration: BoxDecoration(color: listening ? VHue.red : VColors.fillActive, shape: BoxShape.circle),
              child: Center(
                child: busy || phase == 'thinking'
                    ? const CupertinoActivityIndicator(radius: 7, color: Colors.white)
                    : Icon(
                        phase == 'speaking' ? Icons.graphic_eq_rounded : Icons.mic_rounded,
                        size: 15,
                        color: phase == 'speaking' ? VHue.red : Colors.white,
                      ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _SendButton extends StatefulWidget {
  final bool busy;
  final VoidCallback onTap;
  const _SendButton({required this.busy, required this.onTap});
  @override
  State<_SendButton> createState() => _SendButtonState();
}

class _SendButtonState extends State<_SendButton> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        widget.onTap();
      },
      child: SizedBox(
        width: 28,
        height: 26,
        child: Center(
          child: AnimatedScale(
            scale: _down ? 0.86 : 1.0,
            duration: const Duration(milliseconds: 120),
            curve: Curves.easeOutBack,
            child: AnimatedContainer(
              duration: VMotion.base,
              width: 26,
              height: 26,
              decoration: const BoxDecoration(color: VColors.fillActive, shape: BoxShape.circle),
              child: Center(
                child: AnimatedSwitcher(
                  duration: VMotion.fast,
                  child: widget.busy
                      ? const CupertinoActivityIndicator(key: ValueKey('b'), radius: 7, color: Colors.white)
                      : const Icon(Icons.arrow_upward_rounded, key: ValueKey('s'), size: 15, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
