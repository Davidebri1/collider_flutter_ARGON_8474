// E.D. — Collider — Signed: Gemini 4 Argon (2026-10-27)
import 'package:material_ui/material_ui.dart';
import '../../../models/ticker_item.dart';
import '../../../core/vision/vision_kit.dart';

/// The ticker's response tape.
///
/// One tab per chosen model. Each tab carries that model's *complete* one-line
/// summary — scaled down to fit the line rather than truncated, per the Summary
/// Invariant (Master Spec §4.2). Tapping a tab focuses that model; the focused
/// conversation opens in the card above the tape.
class TickerTabs extends StatefulWidget {
  final List<TickerItem> items;
  final String? focusedId;
  final ValueChanged<TickerItem> onSelect;

  /// The model's name is its own target: it opens that model's history.
  final ValueChanged<String>? onOpenModel;

  /// The widest a single tab may become before its summary starts to shrink.
  final double maxTabWidth;

  const TickerTabs({
    super.key,
    required this.items,
    required this.onSelect,
    this.focusedId,
    this.onOpenModel,
    this.maxTabWidth = 361,
  });

  @override
  State<TickerTabs> createState() => _TickerTabsState();
}

class _TickerTabsState extends State<TickerTabs> {
  final Map<String, GlobalKey> _keys = {};

  @override
  void didUpdateWidget(TickerTabs old) {
    super.didUpdateWidget(old);
    if (widget.focusedId == old.focusedId || widget.focusedId == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(widget.focusedId!));
  }

  /// Brings the focused tab into view so the reader knows which response is open.
  void _reveal(String id) {
    final c = _keys[id]?.currentContext;
    if (c == null) return;
    Scrollable.ensureVisible(
      c,
      duration: const Duration(milliseconds: 340),
      curve: Curves.easeOutCubic,
      alignment: 0.15,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) {
      return SizedBox(
        height: 50,
        child: Center(
          child: Text('Send a message to see the responses', style: VType.caption(color: VColors.textTertiary)),
        ),
      );
    }
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: widget.items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final item = widget.items[i];
          final key = _keys.putIfAbsent(item.modelDef.id, () => GlobalKey());
          return _SummaryTab(
            key: key,
            item: item,
            focused: item.modelDef.id == widget.focusedId,
            maxWidth: widget.maxTabWidth,
            onTap: () => widget.onSelect(item),
            onOpenModel: widget.onOpenModel,
          );
        },
      ),
    );
  }
}

/// One tab: the model's name and time above, its complete one-line summary below.
class _SummaryTab extends StatefulWidget {
  final TickerItem item;
  final bool focused;
  final double maxWidth;
  final VoidCallback onTap;
  final ValueChanged<String>? onOpenModel;

  const _SummaryTab({
    super.key,
    required this.item,
    required this.focused,
    required this.maxWidth,
    required this.onTap,
    this.onOpenModel,
  });

  @override
  State<_SummaryTab> createState() => _SummaryTabState();
}

class _SummaryTabState extends State<_SummaryTab> {
  /// Horizontal padding inside a tab.
  static const double _pad = 12.0;

  /// The summary never shrinks below this fraction of its type size, so it stays
  /// readable on a phone. Past that, the sentence is cut with an ellipsis instead.
  static const List<double> _sizes = [11.5, 10.5, 10.0];

  String _summaryText = '';
  TextStyle _summaryStyle = const TextStyle();
  double _summaryWidth = 0;
  double _headWidth = 0;

  static double _widthOf(String text, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = tp.width;
    tp.dispose();
    return w;
  }

  /// The model's own words, while the summary has not settled yet.
  String get _liveText {
    final conv = widget.item.conversation;
    for (var i = conv.length - 1; i >= 0; i--) {
      if (conv[i].sender != 'user') return conv[i].text.replaceAll(RegExp(r'\s+'), ' ').trim();
    }
    return '';
  }

  String get _rawSummary {
    final item = widget.item;
    if (item.summary.trim().isNotEmpty) return item.summary.trim();
    // Streaming or settled: the model's last own words are the honest summary.
    // Never fall back to marketing copy while a real response exists.
    final live = _liveText;
    if (live.isNotEmpty) return live;
    if (item.isStreaming) return 'Receiving…';
    return item.modelDef.desc;
  }

  /// Fits the summary onto one line without making it unreadable.
  ///
  /// A tab can never be wider than the glass it sits in, so the line has a hard
  /// budget. The summary keeps the largest standard type size that still fits
  /// whole; only if even the smallest does not fit is the sentence cut.
  static String _fitTo(String text, TextStyle style, double available) {
    if (_widthOf(text, style) <= available) return text;

    final sentence = RegExp(r'^.*?[.!?](?=\s|$)').firstMatch(text);
    if (sentence != null) {
      final first = sentence.group(0)!.trim();
      if (first.isNotEmpty && _widthOf(first, style) <= available) return first;
      text = first.isNotEmpty ? first : text;
    }

    if (_widthOf(text, style) <= available) return text;

    var low = 1;
    var high = text.length;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (_widthOf('${text.substring(0, mid).trimRight()}…', style) <= available) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    return '${text.substring(0, low).trimRight()}…';
  }

  void _measure() {
    final item = widget.item;
    final head = item.modelDef.label;
    final time = item.relativeTime;
    _headWidth = 7 + 8 +
        _widthOf(head, VType.caption(color: VColors.textPrimary, weight: FontWeight.w600)) +
        (time.isEmpty ? 0 : 10 + _widthOf(time, VType.metaCaption(color: VColors.textTertiary)));

    final base = VType.summary(color: VColors.textSecondary);
    final available = widget.maxWidth - _pad * 2;

    // Largest standard size at which the whole summary fits the line.
    TextStyle? fitted;
    for (final size in _sizes) {
      final style = base.copyWith(fontSize: size);
      if (_widthOf(_rawSummary, style) <= available) {
        fitted = style;
        break;
      }
    }
    final style = fitted ?? base.copyWith(fontSize: _sizes.last);
    _summaryText = fitted != null
        ? _rawSummary
        : _fitTo(_rawSummary, style, available);
    _summaryStyle = style;
    _summaryWidth = _widthOf(_summaryText, style);
  }

  @override
  void initState() {
    super.initState();
    _measure();
  }

  @override
  void didUpdateWidget(_SummaryTab old) {
    super.didUpdateWidget(old);
    if (old.item.summary != widget.item.summary ||
        old.item.relativeTime != widget.item.relativeTime ||
        old.item.conversation.length != widget.item.conversation.length ||
        old.item.modelDef.id != widget.item.modelDef.id ||
        old.maxWidth != widget.maxWidth) {
      _measure();
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final hue = item.modelDef.providerColor;
    final content = _summaryWidth > _headWidth ? _summaryWidth : _headWidth;
    final width = (content + _pad * 2).clamp(168.0, widget.maxWidth);
    final focused = widget.focused;

    return VPress(
      onTap: widget.onTap,
      child: AnimatedContainer(
        duration: VMotion.base,
        curve: Curves.easeOutCubic,
        width: width,
        padding: const EdgeInsets.fromLTRB(_pad, 7, _pad, 8),
        decoration: BoxDecoration(
          color: focused ? const Color(0x2EFFFFFF) : const Color(0x16FFFFFF),
          borderRadius: BorderRadius.circular(VRadius.md),
          border: Border.all(
            color: focused ? const Color(0x47FFFFFF) : const Color(0x1FFFFFFF),
            width: 0.6,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                VAmbientPulse(
                  active: item.isStreaming,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hue,
                      boxShadow: focused ? VShadow.emissive(hue, intensity: 0.85) : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: widget.onOpenModel == null
                        ? null
                        : () => widget.onOpenModel!(item.modelDef.id),
                    child: Text(
                      item.modelDef.label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w600),
                    ),
                  ),
                ),
                if (item.relativeTime.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Text(item.relativeTime, style: VType.metaCaption(color: VColors.textTertiary)),
                ],
              ],
            ),
            const SizedBox(height: 3),
            // The complete summary on one line: it is measured to fit, not scaled
            // down into illegibility. Tapping it opens the whole conversation right
            // here — the name above is the only thing that goes to History.
            Semantics(
              button: true,
              label: 'Open ${item.modelDef.label} conversation',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onTap,
                child: SizedBox(
                  height: 16,
                  child: Text(
                    _summaryText,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.clip,
                    style: focused
                        ? _summaryStyle.copyWith(color: VColors.textPrimary)
                        : _summaryStyle,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
