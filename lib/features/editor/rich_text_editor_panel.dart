// The rich text editor for the workspace area.
//
// AppFlowy draws the page. The app draws everything around it: the type comes
// from the vision tokens, cyan is the only accent, and the panel brings no
// surface of its own, so it can sit inside a glass card without a second pane
// of glass on top of the first.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show SemanticsHitTestBehavior;

import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/vision/vision_kit.dart';

/// A bounded rich text editor with no background of its own.
///
/// The caller wraps this in a VGlass card: the panel draws the page and the
/// formatting row, and nothing else.
class RichTextEditorPanel extends StatefulWidget {
  /// The document to edit. When null the panel starts with an empty page and
  /// closes it again when it goes away.
  final EditorState? editorState;

  /// Whether the page can be typed into.
  final bool editable;

  /// Focus for the page, so the caller can put the caret in it.
  final FocusNode? focusNode;

  /// Whether the page takes the caret when it opens.
  final bool autoFocus;

  const RichTextEditorPanel({
    super.key,
    this.editorState,
    this.editable = true,
    this.focusNode,
    this.autoFocus = false,
  });

  @override
  State<RichTextEditorPanel> createState() => _RichTextEditorPanelState();
}

/// Turn on the editor package's own log when the build asks for it.
/// flutter build web --profile --dart-define=APPFLOWY_LOG=true
const bool _appFlowyLogEnabled =
    bool.fromEnvironment('APPFLOWY_LOG', defaultValue: false);

class _RichTextEditorPanelState extends State<RichTextEditorPanel> {
  /// The document on screen. The caller can hand a different document in (the
  /// notebook turns pages), so it is not fixed for the life of the panel.
  late EditorState _editorState;
  late bool _ownsEditorState;

  /// The scroll controller the editor uses to resolve a tap to a node.
  ///
  /// The editor resolves a tap through the visible range of its scroll
  /// controller. With the default list layout that range is only filled in
  /// once the list reports item positions, and in this panel it never does,
  /// so every tap resolved to no node, no selection was made and the page
  /// never became the engine's active text input client - which is why
  /// typing into the page did nothing. The shrink wrap layout fills the
  /// range from the document itself, so a tap always finds its node.
  EditorScrollController? _scrollController;
  final ScrollController _pageScrollController = ScrollController();

  /// The focus node the editor's keyboard service uses.
  FocusNode? _internalFocusNode;
  FocusNode get _focusNode => widget.focusNode ?? _internalFocusNode!;

  StreamSubscription<EditorTransactionValue>? _transactionSub;

  @override
  void initState() {
    super.initState();
    _ownsEditorState = widget.editorState == null;
    _editorState = widget.editorState ?? EditorState.blank(withInitialText: true);
    _internalFocusNode =
        widget.focusNode == null ? FocusNode(debugLabel: 'rich-text-editor') : null;
    _focusNode.addListener(_onFocusChanged);
    _scrollController = _createScrollController();
    _transactionSub =
        _editorState.transactionStream.listen((_) => _onDocumentChanged());
    if (_appFlowyLogEnabled) {
      final config = AppFlowyLogConfiguration();
      config.level = AppFlowyEditorLogLevel.all;
      config.handler = (message) => debugPrint('[appflowy] $message');
    }
  }

  @override
  void didUpdateWidget(covariant RichTextEditorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (widget.focusNode != oldWidget.focusNode) {
      oldWidget.focusNode?.removeListener(_onFocusChanged);
      _focusNode.removeListener(_onFocusChanged);
      _internalFocusNode?.dispose();
      _internalFocusNode = widget.focusNode == null
          ? FocusNode(debugLabel: 'rich-text-editor')
          : null;
      _focusNode.addListener(_onFocusChanged);
    }

    final incoming = widget.editorState;
    if (incoming != null && incoming != _editorState) {
      final previous = _editorState;
      final owned = _ownsEditorState;
      _editorState = incoming;
      _ownsEditorState = false;
      _transactionSub?.cancel();
      _transactionSub =
          _editorState.transactionStream.listen((_) => _onDocumentChanged());
      final retired = _scrollController;
      _scrollController = _createScrollController();
      if (retired != null) {
        // The old editor tree is still mounted for this frame, so the old
        // controller is released once the frame is done.
        WidgetsBinding.instance.addPostFrameCallback((_) => retired.dispose());
      }
      if (owned) previous.dispose();
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChanged);
    _internalFocusNode?.dispose();
    _transactionSub?.cancel();
    _scrollController?.dispose();
    _pageScrollController.dispose();
    if (_ownsEditorState) {
      _editorState.dispose();
    }
    super.dispose();
  }

  EditorScrollController _createScrollController() {
    return EditorScrollController(
      editorState: _editorState,
      shrinkWrap: true,
      scrollController: _pageScrollController,
    );
  }

  /// Rebuilds when the caret enters or leaves the page, so the page can be
  /// published as a text field the browser can type into.
  void _onFocusChanged() {
    if (!mounted) return;
    if (_appFlowyLogEnabled) {
      debugPrint(
        '[convene] editor: focus=${_focusNode.hasFocus} '
        'selection=${_editorState.selection != null}',
      );
    }
    setState(() {});
  }

  /// Rebuilds when the document changes, so the published value stays the
  /// text the page holds.
  void _onDocumentChanged() {
    if (!mounted) return;
    if (_appFlowyLogEnabled) {
      final text = _documentText();
      debugPrint(
        '[convene] editor: document changed, ${text.length} chars, '
        'tail=${text.substring(text.length > 40 ? text.length - 40 : 0)}',
      );
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FormattingRow(editorState: _editorState),
        Expanded(child: _page()),
      ],
    );
  }

  /// The page is published as a text field: the browser builds its editing
  /// element for a text field node, and the text it sends back is applied to
  /// the document here. The editor keeps its own caret and selection, so the
  /// published value and the document never drift apart.
  Widget _page() {
    return Semantics(
      container: true,
      textField: true,
      multiline: true,
      enabled: true,
      focusable: true,
      focused: _focusNode.hasFocus,
      value: _documentText(),
      onSetText: _onEngineText,
      onSetSelection: _onEngineSelection,
      hitTestBehavior: SemanticsHitTestBehavior.transparent,
      child: AppFlowyEditor(
        key: ValueKey(_editorState),
        editorState: _editorState,
        editorScrollController: _scrollController,
        shrinkWrap: true,
        editorStyle: _pageStyle(),
        editable: widget.editable,
        autoFocus: widget.autoFocus,
        focusNode: _focusNode,
        blockComponentBuilders: _blockBuilders,
      ),
    );
  }

  /// The text the page holds, one paragraph per line.
  String _documentText() {
    return _editorState.document.root.children
        .map((n) => n.delta?.toPlainText() ?? '')
        .join('\n');
  }

  /// The browser sent the whole text of the field. The difference against the
  /// document is applied to the document, so a keystroke, a selection and a
  /// paste all land in the page.
  void _onEngineText(String text) {
    final state = _editorState;
    final current = _documentText();
    if (text == current) return;
    if (_appFlowyLogEnabled) {
      debugPrint('[convene] editor: engine text ${text.length} chars');
    }

    var prefix = 0;
    final limit = math.min(current.length, text.length);
    while (prefix < limit &&
        current.codeUnitAt(prefix) == text.codeUnitAt(prefix)) {
      prefix++;
    }
    var suffix = 0;
    while (suffix < limit - prefix &&
        current.codeUnitAt(current.length - 1 - suffix) ==
            text.codeUnitAt(text.length - 1 - suffix)) {
      suffix++;
    }

    final removed = current.substring(prefix, current.length - suffix);
    final added = text.substring(prefix, text.length - suffix);
    _applyTextChange(state, prefix, removed, added);
  }

  /// The browser moved the caret. The offset is mapped onto the document.
  void _onEngineSelection(TextSelection selection) {
    final state = _editorState;
    final base = _locate(state, selection.baseOffset);
    final extent = _locate(state, selection.extentOffset);
    if (base == null || extent == null) return;
    state.updateSelectionWithReason(
      Selection(
        start: Position(path: base.node.path, offset: base.index),
        end: Position(path: extent.node.path, offset: extent.index),
      ),
      reason: SelectionUpdateReason.uiEvent,
    );
  }

  /// Applies the change to the document.
  void _applyTextChange(
    EditorState state,
    int offset,
    String removed,
    String added,
  ) {
    final located = _locate(state, offset);
    if (located == null) return;
    final node = located.node;
    final index = located.index;
    final nodeLength = node.delta?.length ?? 0;

    var removeLength = removed.length;
    if (index + removeLength > nodeLength) {
      // The change runs over a paragraph break, so only the part inside this
      // node is removed here.
      removeLength = nodeLength - index;
    }

    final tx = state.transaction;
    if (removeLength > 0) {
      tx.deleteText(node, index, removeLength);
    }
    if (added.isNotEmpty) {
      tx.insertText(node, index, added);
    }
    state.apply(tx);
    state.updateSelectionWithReason(
      Selection.collapsed(Position(path: node.path, offset: index + added.length)),
      reason: SelectionUpdateReason.uiEvent,
    );
  }

  /// Maps an offset in the page text onto the node that holds it.
  ({Node node, int index})? _locate(EditorState state, int offset) {
    if (offset < 0) return null;
    var remaining = offset;
    final children = state.document.root.children;
    for (var i = 0; i < children.length; i++) {
      final node = children[i];
      final length = node.delta?.length ?? 0;
      if (remaining <= length) {
        return (node: node, index: remaining);
      }
      remaining -= length;
      if (i < children.length - 1) {
        // The paragraphs are joined by a line break.
        if (remaining == 0) {
          return (node: node, index: length);
        }
        remaining -= 1;
      }
    }
    return null;
  }

  /// The page type comes from the vision tokens; cyan is the only accent.
  EditorStyle _pageStyle() {
    final body = VType.body();
    return EditorStyle.desktop(
      padding: const EdgeInsets.fromLTRB(VSpace.lg, VSpace.xs, VSpace.lg, VSpace.xl),
      cursorColor: VColors.accentCyan,
      selectionColor: VColors.accentCyan.withValues(alpha: 0.26),
      textStyleConfiguration: TextStyleConfiguration(
        text: body,
        bold: body.copyWith(fontWeight: FontWeight.w700),
        italic: body.copyWith(fontStyle: FontStyle.italic),
        underline: body.copyWith(decoration: TextDecoration.underline),
        strikethrough: body.copyWith(decoration: TextDecoration.lineThrough),
        href: body.copyWith(color: VColors.accentCyan, decoration: TextDecoration.underline),
        code: body.copyWith(color: VColors.textPrimary, backgroundColor: VColors.fillCell),
        autoComplete: VType.footnote(),
        lineHeight: VType.relaxed,
      ),
    );
  }

  /// Headings take their type from the tokens as well, not from the editor's
  /// own heading sizes.
  static final Map<String, BlockComponentBuilder> _blockBuilders = {
    ...standardBlockComponentBuilderMap,
    HeadingBlockKeys.type: HeadingBlockComponentBuilder(
      configuration: standardBlockComponentConfiguration.copyWith(
        placeholderText: (node) => 'Heading ${node.attributes[HeadingBlockKeys.level]}',
      ),
      textStyleBuilder: (level) => switch (level) {
        1 => VType.title(),
        2 => VType.title2(),
        _ => VType.headline(),
      },
    ),
  };
}

/// The formatting row: a few plain controls for the shape of the text.
class _FormattingRow extends StatelessWidget {
  final EditorState editorState;

  const _FormattingRow({required this.editorState});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([editorState.selectionNotifier, editorState.toggledStyleNotifier]),
      builder: (context, _) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(VSpace.lg, VSpace.sm, VSpace.lg, VSpace.xs),
          child: Wrap(
            spacing: VSpace.xxs,
            runSpacing: VSpace.xxs,
            children: [
              _FormatButton(
                icon: Icons.title_rounded,
                tooltip: 'Heading',
                active: _isHeading(editorState),
                onTap: () => _toggleHeading(editorState),
              ),
              _FormatButton(
                icon: Icons.format_list_bulleted_rounded,
                tooltip: 'Bulleted list',
                active: _isBlock(editorState, BulletedListBlockKeys.type),
                onTap: () => _toggleBlock(editorState, BulletedListBlockKeys.type),
              ),
              _FormatButton(
                icon: Icons.format_quote_rounded,
                tooltip: 'Quote',
                active: _isBlock(editorState, QuoteBlockKeys.type),
                onTap: () => _toggleBlock(editorState, QuoteBlockKeys.type),
              ),
              _FormatButton(
                icon: Icons.format_bold_rounded,
                tooltip: 'Bold',
                active: _isAttribute(editorState, 'bold'),
                onTap: () => editorState.toggleAttribute('bold'),
              ),
              _FormatButton(
                icon: Icons.format_italic_rounded,
                tooltip: 'Italic',
                active: _isAttribute(editorState, 'italic'),
                onTap: () => editorState.toggleAttribute('italic'),
              ),
              _FormatButton(
                icon: Icons.format_underlined_rounded,
                tooltip: 'Underline',
                active: _isAttribute(editorState, 'underline'),
                onTap: () => editorState.toggleAttribute('underline'),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The node the caret is in, when there is one.
Node? _nodeAt(EditorState editorState) {
  final selection = editorState.selection;
  if (selection == null) return null;
  return editorState.getNodeAtPath(selection.start.path);
}

bool _isHeading(EditorState editorState) {
  final node = _nodeAt(editorState);
  if (node == null) return false;
  return node.type == HeadingBlockKeys.type && node.attributes[HeadingBlockKeys.level] == 1;
}

bool _isBlock(EditorState editorState, String type) {
  final node = _nodeAt(editorState);
  return node != null && node.type == type;
}

/// Whether the text under the caret carries the mark.
bool _isAttribute(EditorState editorState, String key) {
  final selection = editorState.selection;
  if (selection == null) return false;
  final nodes = editorState.getNodesInSelection(selection);
  if (nodes.isEmpty) return false;
  if (selection.isCollapsed) {
    if (editorState.toggledStyle.containsKey(key)) {
      return editorState.toggledStyle[key] == true;
    }
    final before = selection.copyWith(
      start: selection.start.copyWith(offset: math.max(selection.startIndex - 1, 0)),
    );
    return nodes.allSatisfyInSelection(
      before,
      (delta) => delta.everyAttributes((attributes) => attributes[key] == true),
    );
  }
  return nodes.allSatisfyInSelection(
    selection,
    (delta) => delta.isNotEmpty && delta.everyAttributes((attributes) => attributes[key] == true),
  );
}

Future<void> _toggleHeading(EditorState editorState) async {
  final selection = editorState.selection;
  if (selection == null) return;
  final node = _nodeAt(editorState);
  if (node == null) return;
  final on = node.type == HeadingBlockKeys.type && node.attributes[HeadingBlockKeys.level] == 1;
  final delta = (node.delta ?? Delta()).toJson();
  await editorState.formatNode(
    selection,
    (node) => node.copyWith(
      type: on ? ParagraphBlockKeys.type : HeadingBlockKeys.type,
      attributes: {
        HeadingBlockKeys.level: 1,
        blockComponentBackgroundColor: node.attributes[blockComponentBackgroundColor],
        blockComponentTextDirection: node.attributes[blockComponentTextDirection],
        blockComponentDelta: delta,
      },
    ),
  );
}

Future<void> _toggleBlock(EditorState editorState, String type) async {
  final selection = editorState.selection;
  if (selection == null) return;
  final node = _nodeAt(editorState);
  if (node == null) return;
  final on = node.type == type;
  await editorState.formatNode(
    selection,
    (node) => node.copyWith(type: on ? ParagraphBlockKeys.type : type),
  );
}

/// One control in the formatting row.
class _FormatButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool active;
  final VoidCallback onTap;

  const _FormatButton({
    required this.icon,
    required this.tooltip,
    required this.active,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return VPress(
      tooltip: tooltip,
      onTap: onTap,
      child: AnimatedContainer(
        duration: VMotion.fast,
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          color: active ? VColors.accentCyan.withValues(alpha: 0.18) : VColors.fillCell,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(
          icon,
          size: 17,
          color: active ? VColors.accentCyan : VColors.textPrimary,
        ),
      ),
    );
  }
}