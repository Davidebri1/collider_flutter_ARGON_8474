// E.D. — Collider — Signed: Gemini 4 Argon (2026-10-27)
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import '../../../models/model_def.dart';
import '../../../models/ticker_item.dart';
import '../../../core/vision/vision_kit.dart';

/// The model conveyor.
///
/// One vertical run of rows, read top to bottom: the models a message goes to
/// first, then — under a hairline and one quiet caption — the ones it could go
/// to. Nothing is a checkbox, nothing sits in a capsule: a row is a dot, a name,
/// one line of what that model last said, and at the far end a bare glyph that
/// switches the model on or off. Tapping the row itself opens the conversation
/// beside the conveyor.
///
/// The same run serves two widths. Wide (at rest) it reads as a list; narrow
/// (beside an open conversation) it becomes a rail of names that switches which
/// conversation is shown, with the open model's name lit and its dot alive.
class ModelConveyor extends StatelessWidget {
  final List<TickerItem> items;
  final List<ModelDef> available;
  final String? focusedId;
  final ValueChanged<TickerItem> onOpen;
  final ValueChanged<ModelDef> onAdd;
  final ValueChanged<String> onRemove;
  final ValueChanged<String>? onHistory;

  const ModelConveyor({
    super.key,
    required this.items,
    required this.available,
    required this.onOpen,
    required this.onAdd,
    required this.onRemove,
    this.focusedId,
    this.onHistory,
  });

  /// A selected model: name, last line, and the control that removes it.
  static const double rowHeight = 46;

  /// A model that could be added: its name alone, so the run stays short.
  static const double addRowHeight = 40;

  /// The hairline and the "Add model" caption above the unselected run.
  static const double addHeaderHeight = 22;

  /// A row in the narrow rail beside an open conversation.
  static const double railRowHeight = 38;

  /// The glass inset beside the whole run.
  static const double pad = 6;

  /// The run's own inset from the panel's top and bottom edges.
  static const double topPad = 2;
  static const double bottomPad = 6;

  /// How many rows the resting tape shows before it scrolls.
  static const int restingRows = 4;

  /// The resting tape's exact height, so the workspace can reserve its slot
  /// without the panel ever taking part in layout.
  static double restingHeight({required int selected, required int available}) {
    final add = available > 0 ? addHeaderHeight + available * addRowHeight : 0.0;
    final content = selected * rowHeight + add;
    final cap = restingRows * rowHeight;
    return topPad + bottomPad + content.clamp(rowHeight, cap);
  }

  /// Below this width the run is a rail: names only, no summaries, no toggles.
  static const double railBreakpoint = 188;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      final rail = cons.maxWidth < railBreakpoint;
      if (rail) return _rail(context);
      return _list(context, cons.maxWidth);
    });
  }

  Widget _list(BuildContext context, double width) {
    if (items.isEmpty) {
      return EdgeFade(
        axis: Axis.vertical,
        focus: FadeFocus.top,
        fadeHeight: 12,
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(pad, topPad, pad, bottomPad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: VColors.fillWords,
                  borderRadius: BorderRadius.circular(VRadius.card),
                  border: Border.all(color: VColors.rimWords, width: 0.6),
                ),
                child: Text(
                  'Select models to begin',
                  textAlign: TextAlign.center,
                  style: VType.callout(
                      color: VColors.textPrimary, weight: FontWeight.w600),
                ),
              ),
              if (available.isNotEmpty) ...[
                const _AddHeader(),
                for (final m in available)
                  _AvailableRow(
                    key: ValueKey('available-${m.id}'),
                    model: m,
                    onAdd: () => onAdd(m),
                  ),
              ],
            ],
          ),
        ),
      );
    }
    final scale = MediaQuery.textScalerOf(context);
    final bodyWidth = math.max(60.0, width - pad * 2 - _Row.trailing);
    return EdgeFade(
      axis: Axis.vertical,
      focus: FadeFocus.top,
      fadeHeight: 12,
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(pad, topPad, pad, bottomPad),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final item in items)
              _Row(
                key: ValueKey('conveyor-${item.modelDef.id}'),
                item: item,
                width: bodyWidth,
                scale: scale,
                focused: item.modelDef.id == focusedId,
                onOpen: () => onOpen(item),
                onToggle: () => onRemove(item.modelDef.id),
                onHistory:
                    onHistory == null ? null : () => onHistory!(item.modelDef.id),
              ),
            if (available.isNotEmpty) ...[
              const _AddHeader(),
              for (final m in available)
                _AvailableRow(
                  key: ValueKey('available-${m.id}'),
                  model: m,
                  onAdd: () => onAdd(m),
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _rail(BuildContext context) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: pad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final item in items)
            _RailRow(
              key: ValueKey('rail-${item.modelDef.id}'),
              item: item,
              focused: item.modelDef.id == focusedId,
              onOpen: () => onOpen(item),
              onHistory:
                  onHistory == null ? null : () => onHistory!(item.modelDef.id),
            ),
        ],
      ),
    );
  }
}

/// The one selected model: dot, name and time, its latest line, and the glyph
/// that takes it out of the run.
class _Row extends StatefulWidget {
  final TickerItem item;
  final double width;
  final TextScaler scale;
  final bool focused;
  final VoidCallback onOpen;
  final VoidCallback onToggle;
  final VoidCallback? onHistory;

  /// Room the trailing glyph keeps for itself, on every row, so names and
  /// summaries end on the same vertical line.
  static const double trailing = 26;

  const _Row({
    super.key,
    required this.item,
    required this.width,
    required this.scale,
    required this.focused,
    required this.onOpen,
    required this.onToggle,
    this.onHistory,
  });

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> with SingleTickerProviderStateMixin {
  bool _over = false;
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_Row old) {
    super.didUpdateWidget(old);
    if (old.item.isStreaming != widget.item.isStreaming) _sync();
  }

  void _sync() {
    if (widget.item.isStreaming) {
      _breath.repeat();
    } else {
      _breath.stop();
      _breath.value = 0;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  String get _live {
    final conv = widget.item.conversation;
    for (var i = conv.length - 1; i >= 0; i--) {
      if (conv[i].sender != 'user') {
        return conv[i].text.replaceAll(RegExp(r'\s+'), ' ').trim();
      }
    }
    return '';
  }

  String get _rawSummary {
    final item = widget.item;
    if (item.summary.trim().isNotEmpty) return item.summary.trim();
    final live = _live;
    if (live.isNotEmpty && !item.isStreaming) return live;
    if (item.failed) return 'No response';
    if (item.isStreaming) return 'Writing';
    return item.modelDef.desc;
  }

  static double _widthOf(String text, TextStyle style, TextScaler scale) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scale,
      maxLines: 1,
    )..layout();
    final w = tp.width;
    tp.dispose();
    return w;
  }

  /// Keeps the whole line whole at the largest type size that fits; only when
  /// even the smallest size overruns is the sentence cut, and then at a word.
  static ({String text, TextStyle style}) _fit(
      String raw, TextStyle base, double avail, TextScaler scale) {
    for (final size in const [11.5, 10.8, 10.2]) {
      final style = base.copyWith(fontSize: size);
      if (_widthOf(raw, style, scale) <= avail) return (text: raw, style: style);
    }
    final style = base.copyWith(fontSize: 10.2);
    var low = 1, high = raw.length;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (_widthOf('${raw.substring(0, mid).trimRight()}…', style, scale) <= avail) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    var cut = raw.substring(0, low);
    final space = cut.lastIndexOf(' ');
    if (space > cut.length * 0.6) cut = cut.substring(0, space);
    return (text: '${cut.trimRight()}…', style: style);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final hue = item.modelDef.providerColor;
    final busy = item.isStreaming;
    final failed = item.failed && !busy;
    final fit = _fit(
      _rawSummary,
      VType.summary(color: VColors.textSecondary),
      widget.width,
      widget.scale,
    );

    return Semantics(
      button: true,
      label: '${item.modelDef.label}. ${busy ? 'Writing a response' : failed ? 'No response' : fit.text}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: widget.onHistory,
        child: MouseRegion(
          onEnter: (_) => setState(() => _over = true),
          onExit: (_) => setState(() => _over = false),
          child: VPress(
            onTap: widget.onOpen,
            child: SizedBox(
              height: ModelConveyor.rowHeight,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 16,
                    child: AnimatedBuilder(
                      animation: _breath,
                      builder: (_, __) {
                        final pulse = busy
                            ? 0.5 + 0.5 * math.sin(_breath.value * math.pi * 2)
                            : 0.0;
                        return Center(
                          child: Container(
                            width: 6 + 1.2 * pulse,
                            height: 6 + 1.2 * pulse,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: failed ? VColors.textTertiary : hue,
                              boxShadow: widget.focused || busy
                                  ? VShadow.emissive(hue, intensity: 0.35 + 0.4 * pulse)
                                  : null,
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          height: 17,
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.modelDef.label,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis,
                                  style: VType.headline(
                                    color: widget.focused
                                        ? VColors.textPrimary
                                        : VColors.textSecondary,
                                    weight: FontWeight.w600,
                                  ).copyWith(fontSize: 12.5, height: 1.1),
                                ),
                              ),
                              if (item.relativeTime.isNotEmpty && !busy) ...[
                                const SizedBox(width: 8),
                                Text(item.relativeTime,
                                    style: VType.metaCaption(color: VColors.textTertiary)
                                        .copyWith(fontSize: 9.5)),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 2),
                        SizedBox(
                          height: 16,
                          child: busy
                              ? _Writing(animation: _breath)
                              : Text(
                                  fit.text,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.clip,
                                  style: failed
                                      ? fit.style.copyWith(color: VColors.textTertiary)
                                      : widget.focused
                                          ? fit.style.copyWith(color: VColors.textPrimary)
                                          : fit.style,
                                ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  _BareGlyph(
                    icon: Icons.close_rounded,
                    tooltip: 'Stop sending to ${item.modelDef.label}',
                    visible: _over || widget.focused,
                    size: _Row.trailing - 4,
                    onTap: widget.onToggle,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// One model that is not selected yet. Tapping anywhere on the row adds it.
class _AvailableRow extends StatefulWidget {
  final ModelDef model;
  final VoidCallback onAdd;
  const _AvailableRow({super.key, required this.model, required this.onAdd});

  @override
  State<_AvailableRow> createState() => _AvailableRowState();
}

class _AvailableRowState extends State<_AvailableRow> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    final hue = widget.model.providerColor;
    return MouseRegion(
      onEnter: (_) => setState(() => _over = true),
      onExit: (_) => setState(() => _over = false),
      child: VPress(
        onTap: widget.onAdd,
        child: SizedBox(
          height: ModelConveyor.addRowHeight,
          child: Row(
            children: [
              SizedBox(
                width: 16,
                child: Center(
                  child: Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: hue.withValues(alpha: _over ? 0.9 : 0.45),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.model.label,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: VType.headline(
                    color: _over ? VColors.textPrimary : VColors.textTertiary,
                    weight: FontWeight.w500,
                  ).copyWith(fontSize: 12.5, height: 1.1),
                ),
              ),
              const SizedBox(width: 4),
              _BareGlyph(
                icon: Icons.add_rounded,
                tooltip: 'Send to ${widget.model.label}',
                visible: _over,
                size: _Row.trailing - 4,
                onTap: widget.onAdd,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddHeader extends StatelessWidget {
  const _AddHeader();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: ModelConveyor.addHeaderHeight,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Container(
            height: 1,
            margin: const EdgeInsets.only(bottom: 6),
            decoration: const BoxDecoration(
              gradient: LinearGradient(colors: [
                Color(0x00FFFFFF),
                Color(0x1FFFFFFF),
                Color(0x1FFFFFFF),
                Color(0x00FFFFFF),
              ], stops: [0, 0.14, 0.86, 1]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 26, bottom: 2),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Add model',
                style: VType.metaCaption(color: VColors.textTertiary)
                    .copyWith(fontSize: 9, letterSpacing: 0.5, height: 1.0),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A name in the narrow rail.
class _RailRow extends StatefulWidget {
  final TickerItem item;
  final bool focused;
  final VoidCallback onOpen;
  final VoidCallback? onHistory;
  const _RailRow({
    super.key,
    required this.item,
    required this.focused,
    required this.onOpen,
    this.onHistory,
  });

  @override
  State<_RailRow> createState() => _RailRowState();
}

class _RailRowState extends State<_RailRow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_RailRow old) {
    super.didUpdateWidget(old);
    if (old.item.isStreaming != widget.item.isStreaming) _sync();
  }

  void _sync() {
    if (widget.item.isStreaming) {
      _breath.repeat();
    } else {
      _breath.stop();
      _breath.value = 0;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final hue = item.modelDef.providerColor;
    final focused = widget.focused;
    final busy = item.isStreaming;
    return Semantics(
      button: true,
      selected: focused,
      label: item.modelDef.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: widget.onHistory,
        child: VPress(
          onTap: widget.onOpen,
          child: SizedBox(
            height: ModelConveyor.railRowHeight,
            child: Row(
              children: [
                AnimatedContainer(
                  duration: VMotion.base,
                  curve: Curves.easeOutCubic,
                  width: 2,
                  height: focused ? 18 : 0,
                  margin: const EdgeInsets.only(right: 6),
                  decoration: BoxDecoration(
                    color: hue,
                    borderRadius: BorderRadius.circular(1),
                    boxShadow: VShadow.emissive(hue, intensity: focused ? 0.8 : 0),
                  ),
                ),
                SizedBox(
                  width: 12,
                  child: AnimatedBuilder(
                    animation: _breath,
                    builder: (_, __) {
                      final pulse =
                          busy ? 0.5 + 0.5 * math.sin(_breath.value * math.pi * 2) : 0.0;
                      return Center(
                        child: Container(
                          width: 6 + 1.2 * pulse,
                          height: 6 + 1.2 * pulse,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: item.failed && !busy
                                ? VColors.textTertiary
                                : hue,
                            boxShadow: focused || busy
                                ? VShadow.emissive(hue, intensity: 0.35 + 0.4 * pulse)
                                : null,
                          ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.modelDef.label,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: VType.headline(
                      color: focused ? VColors.textPrimary : VColors.textTertiary,
                      weight: focused ? FontWeight.w600 : FontWeight.w500,
                    ).copyWith(fontSize: 12, height: 1.1),
                  ),
                ),
                const SizedBox(width: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A glyph with no container at all: it is a mark on the glass, not a button
/// inside a shape. It appears where a pointer is, and stays where it matters.
class _BareGlyph extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final bool visible;
  final double size;
  final VoidCallback onTap;

  const _BareGlyph({
    required this.icon,
    required this.tooltip,
    required this.visible,
    required this.size,
    required this.onTap,
  });

  @override
  State<_BareGlyph> createState() => _BareGlyphState();
}

class _BareGlyphState extends State<_BareGlyph> {
  bool _over = false;

  @override
  Widget build(BuildContext context) {
    final lit = widget.visible || _over;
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
            width: widget.size,
            height: ModelConveyor.rowHeight,
            child: Center(
              child: AnimatedOpacity(
                opacity: lit ? 1 : 0.0,
                duration: VMotion.fast,
                child: Icon(
                  widget.icon,
                  size: 13,
                  color: _over ? VColors.textPrimary : VColors.textTertiary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The processing state: three dots breathing in sequence, in the summary's own
/// line and type size so nothing about the row moves while a model writes.
class _Writing extends StatelessWidget {
  final Animation<double> animation;
  const _Writing({required this.animation});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (_, __) {
        final t = animation.value;
        return Align(
          alignment: Alignment.centerLeft,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Writing',
                  style: VType.summary(color: VColors.textTertiary)
                      .copyWith(fontSize: 11)),
              const SizedBox(width: 1),
              for (var i = 0; i < 3; i++) ...[
                Builder(builder: (_) {
                  final phase = (t + i * 0.16) % 1.0;
                  final lift = math.sin(phase * math.pi).clamp(0.0, 1.0);
                  return Container(
                    width: 3,
                    height: 3,
                    margin: const EdgeInsets.only(left: 3, bottom: 1),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: VColors.textSecondary
                          .withValues(alpha: 0.25 + 0.65 * lift),
                    ),
                  );
                }),
              ],
            ],
          ),
        );
      },
    );
  }
}
