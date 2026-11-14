// E.D. — Collider — Signed: Gemini 4 Argon (2026-10-27)
import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import '../../../models/ticker_item.dart';
import '../../../core/theme/edge_fade.dart';
import '../../../core/vision/vision_kit.dart';

/// The ticker's response tape.
///
/// One tab per chosen model. Each tab carries that model's *one-line* summary —
/// the distinguishing line of its latest response, never its rationale. While a
/// response is being written the tab says so with its own animation instead of
/// pretending to be idle, and its width stays put: the tape never reflows under
/// the reader's finger.
///
/// The whole tab is one target: tapping it opens that model's conversation.
/// Long-press opens the model's history.
class TickerTabs extends StatefulWidget {
  final List<TickerItem> items;
  final String? focusedId;
  final ValueChanged<TickerItem> onSelect;

  /// The model's name is held down for its history; a tap always opens the
  /// conversation, so the tab never has two competing hit areas.
  final ValueChanged<String>? onOpenModel;

  /// The widest a single tab may become.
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
        height: 48,
        child: Center(
          child: Text('Send a message to see the responses', style: VType.caption(color: VColors.textTertiary)),
        ),
      );
    }
    return SizedBox(
      height: 48,
      // A tab that continues past the glass dissolves into it instead of being
      // sliced in half: the fade says "there is more this way".
      child: EdgeFade(
        axis: Axis.horizontal,
        focus: FadeFocus.top,
        fadeHeight: 20,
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
      ),
    );
  }
}

/// One tab: the model's name above, its latest distinguishing line below.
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

class _SummaryTabState extends State<_SummaryTab> with SingleTickerProviderStateMixin {
  /// Horizontal padding inside a tab.
  static const double _pad = 12.0;

  /// The summary never shrinks below this fraction of its type size, so it stays
  /// readable on a phone. Past that, the sentence is cut with an ellipsis instead.
  static const List<double> _sizes = [11.5, 10.5, 10.0];

  /// One steady breathing cycle for the "writing" state.
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1150),
  );

  String _summaryText = '';
  TextStyle _summaryStyle = const TextStyle();
  double _summaryWidth = 0;
  double _headWidth = 0;

  /// The tab's presented width. It is decided when a response *settles*, never
  /// while it streams, so text arriving cannot pump the tape.
  double? _width;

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
    // A settled response with no line still deserves an honest label.
    final live = _liveText;
    if (live.isNotEmpty && !item.isStreaming) return live;
    if (item.failed) return 'No response';
    if (item.isStreaming) return 'Writing';
    return item.modelDef.desc;
  }

  /// Fits the summary onto one line without making it unreadable.
  ///
  /// A tab can never be wider than the glass it sits in, so the line has a hard
  /// budget. The summary keeps the largest standard type size that still fits
  /// whole; only if even the smallest does not fit is the sentence cut.
  static String _fitTo(
      String text, TextStyle style, double available, TextScaler scale) {
    if (_widthOf(text, style, scale) <= available) return text;

    final sentence = RegExp(r'^.*?[.!?](?=\s|$)').firstMatch(text);
    if (sentence != null) {
      final first = sentence.group(0)!.trim();
      if (first.isNotEmpty &&
          _widthOf(first, style, scale) <= available) {
        return first;
      }
      text = first.isNotEmpty ? first : text;
    }

    if (_widthOf(text, style, scale) <= available) return text;

    var low = 1;
    var high = text.length;
    while (low < high) {
      final mid = (low + high + 1) ~/ 2;
      if (_widthOf('${text.substring(0, mid).trimRight()}…', style, scale) <=
          available) {
        low = mid;
      } else {
        high = mid - 1;
      }
    }
    // Cut between words: "with assorted yea…" reads as damage, "with assorted…"
    // reads as an unfinished thought.
    var cut = text.substring(0, low);
    final space = cut.lastIndexOf(' ');
    if (space > cut.length * 0.6) cut = cut.substring(0, space);
    return '${cut.trimRight()}…';
  }

  void _measure() {
    final item = widget.item;
    final scale = MediaQuery.textScalerOf(context);
    final head = item.modelDef.label;
    final time = item.relativeTime;
    _headWidth = 7 +
        8 +
        _widthOf(head, VType.caption(color: VColors.textPrimary, weight: FontWeight.w600), scale) +
        (time.isEmpty
            ? 0
            : 10 + _widthOf(time, VType.metaCaption(color: VColors.textTertiary), scale));

    final base = VType.summary(color: VColors.textSecondary);
    // Slack: painted metrics can run a hair wider than the measured ones, and a
    // tab that re-ellipsizes text its own fitter accepted reads as broken.
    final available = widget.maxWidth - _pad * 2 - 6;

    // Largest standard size at which the whole summary fits the line.
    TextStyle? fitted;
    for (final size in _sizes) {
      final style = base.copyWith(fontSize: size);
      if (_widthOf(_rawSummary, style, scale) <= available) {
        fitted = style;
        break;
      }
    }
    final style = fitted ?? base.copyWith(fontSize: _sizes.last);
    _summaryText =
        fitted != null ? _rawSummary : _fitTo(_rawSummary, style, available, scale);
    _summaryStyle = style;
    _summaryWidth = _widthOf(_summaryText, style, scale);

    // A streaming tab keeps the width it already has. Only a settled response
    // may resize it — one transition, with a cause the reader can see.
    if (_width == null || !item.isStreaming) {
      final content = math.max(_summaryWidth, _headWidth);
      final floor = math.min(168.0, widget.maxWidth);
      _width = (content + _pad * 2 + 4).clamp(floor, widget.maxWidth);
    }
  }

  /// The first frames can be laid out with the fallback font, before the app's
  /// serif arrives; that makes the measured line narrower than the painted one,
  /// which cut words in half. Measure again once the real font is in place.
  void _remeasureSoon() {
    for (final ms in const [240, 1100]) {
      Timer(Duration(milliseconds: ms), () {
        if (!mounted) return;
        setState(_measure);
      });
    }
  }

  void _syncBreathing() {
    if (widget.item.isStreaming) {
      if (!_c.isAnimating) _c.repeat();
    } else if (_c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void initState() {
    super.initState();
    _syncBreathing();
    _remeasureSoon();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _measure();
  }

  @override
  void didUpdateWidget(_SummaryTab old) {
    super.didUpdateWidget(old);
    if (old.item.summary != widget.item.summary ||
        old.item.relativeTime != widget.item.relativeTime ||
        old.item.isStreaming != widget.item.isStreaming ||
        old.item.failed != widget.item.failed ||
        old.item.modelDef.id != widget.item.modelDef.id ||
        old.maxWidth != widget.maxWidth) {
      _measure();
    }
    _syncBreathing();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final hue = item.modelDef.providerColor;
    final focused = widget.focused;
    final busy = item.isStreaming;
    final failed = item.failed && !busy;
    final width = _width ?? widget.maxWidth;

    return Semantics(
      button: true,
      label: '${item.modelDef.label}. ${busy ? 'Writing a response' : failed ? 'No response' : _summaryText}. Open conversation',
      hint: widget.onOpenModel == null ? null : 'Hold for history',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPress: widget.onOpenModel == null
            ? null
            : () => widget.onOpenModel!(item.modelDef.id),
        child: VPress(
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: VMotion.base,
            curve: Curves.easeOutCubic,
            width: width,
            height: 48,
            padding: const EdgeInsets.fromLTRB(_pad, 7, _pad, 8),
            decoration: BoxDecoration(
              color: focused ? const Color(0x2EFFFFFF) : const Color(0x16FFFFFF),
              borderRadius: BorderRadius.circular(VRadius.md),
              border: Border.all(
                color: focused ? const Color(0x47FFFFFF) : const Color(0x1FFFFFFF),
                width: 0.6,
              ),
              boxShadow: focused
                  ? [BoxShadow(color: hue.withValues(alpha: 0.16), blurRadius: 18, spreadRadius: -2)]
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    // The provider dot is the tab's attention beacon: it breathes
                    // while the model is writing, and rests when it is done.
                    AnimatedBuilder(
                      animation: _c,
                      builder: (_, __) {
                        final pulse = busy ? 0.5 + 0.5 * math.sin(_c.value * math.pi * 2) : 0.0;
                        return Container(
                          width: 7 + 1.5 * pulse,
                          height: 7 + 1.5 * pulse,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: failed ? VColors.textTertiary : hue,
                            boxShadow: focused || busy
                                ? [BoxShadow(color: hue.withValues(alpha: 0.35 + 0.45 * pulse), blurRadius: 6 + 8 * pulse)]
                                : null,
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        item.modelDef.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w600),
                      ),
                    ),
                    if (item.relativeTime.isNotEmpty && !busy) ...[
                      const SizedBox(width: 10),
                      Text(item.relativeTime, style: VType.metaCaption(color: VColors.textTertiary)),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                SizedBox(
                  height: 16,
                  child: busy
                      ? _Writing(animation: _c)
                      : Text(
                          _summaryText,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: failed
                              ? _summaryStyle.copyWith(color: VColors.textTertiary)
                              : focused
                                  ? _summaryStyle.copyWith(color: VColors.textPrimary)
                                  : _summaryStyle,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The tape's processing state: three dots breathing in sequence. Deliberately
/// small — it is a sign of life, not a progress bar with invented numbers.
class _Writing extends StatelessWidget {
  final Animation<double> animation;
  const _Writing({required this.animation});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (_, __) {
        final t = animation.value;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++) ...[
              Builder(builder: (_) {
                final phase = (t + i * 0.16) % 1.0;
                final lift = math.sin(phase * math.pi).clamp(0.0, 1.0);
                return Container(
                  width: 5,
                  height: 5,
                  margin: EdgeInsets.only(right: i < 2 ? 4 : 0),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: VColors.textSecondary.withValues(alpha: 0.28 + 0.62 * lift),
                  ),
                );
              }),
            ],
          ],
        );
      },
    );
  }
}
