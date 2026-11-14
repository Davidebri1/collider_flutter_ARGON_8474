// Markdown renderer for model responses. Made by Claude.
// Headings, bold, italics, inline code, bullets, numbered lists, quotes, fenced code,
// and real tables (header row, columns, alignment) rendered as calm text (no raw symbols).
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'vision_tokens.dart';

class MdText extends StatelessWidget {
  final String text;
  final TextStyle? style;

  /// When given, a citation like [3] or [2, 5] becomes a small mark that opens that source (Claude, 2026-10-20).
  final void Function(int n)? onCite;
  const MdText(this.text, {super.key, this.style, this.onCite});

  static final _boldRe = RegExp(r'\*\*(.+?)\*\*|__(.+?)__|(?<![\w*])\*(?!\s)([^*\n]+?)(?<!\s)\*(?![\w*])');
  static final _cite = RegExp(r'\[(\d+(?:\s*[,–-]\s*\d+)*)\]');
  static final _code = RegExp(r'`([^`\n]+)`');
  static final _rule = RegExp(r'^(---+|\*\*\*+|___+)$');

  List<InlineSpan> _inline(String s, TextStyle base) {
    if (onCite == null) return _styled(s, base);
    final spans = <InlineSpan>[];
    var i = 0;
    for (final m in _cite.allMatches(s)) {
      if (m.start > i) spans.addAll(_styled(s.substring(i, m.start), base));
      for (final n in RegExp(r'\d+').allMatches(m.group(1)!)) {
        final k = int.parse(n.group(0)!);
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: GestureDetector(
            onTap: () => onCite!(k),
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(VRadius.full)),
                child: Text('$k', style: base.copyWith(fontSize: (base.fontSize ?? 13) * 0.72, height: 1.2, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ));
      }
      i = m.end;
    }
    if (i < s.length) spans.addAll(_styled(s.substring(i), base));
    return spans;
  }

  /// Inline code first, bold and italics inside the rest.
  List<InlineSpan> _styled(String s, TextStyle base) {
    final spans = <InlineSpan>[];
    var i = 0;
    for (final m in _code.allMatches(s)) {
      if (m.start > i) spans.addAll(_boldSpans(s.substring(i, m.start), base));
      spans.add(TextSpan(
        text: m.group(1),
        style: base.copyWith(
          fontFamily: 'monospace',
          fontSize: (base.fontSize ?? 13) * 0.92,
          backgroundColor: const Color(0x1FFFFFFF),
        ),
      ));
      i = m.end;
    }
    if (i < s.length) spans.addAll(_boldSpans(s.substring(i), base));
    return spans;
  }

  List<InlineSpan> _boldSpans(String s, TextStyle base) {
    final spans = <InlineSpan>[];
    var i = 0;
    for (final m in _boldRe.allMatches(s)) {
      if (m.start > i) spans.add(TextSpan(text: s.substring(i, m.start)));
      if (m.group(3) != null) {
        spans.add(TextSpan(text: m.group(3), style: base.copyWith(fontStyle: FontStyle.italic)));
      } else {
        spans.add(TextSpan(text: m.group(1) ?? m.group(2), style: base.copyWith(fontWeight: FontWeight.w700)));
      }
      i = m.end;
    }
    if (i < s.length) spans.add(TextSpan(text: s.substring(i)));
    return spans;
  }

  static List<String> _cells(String line) {
    var s = line.trim();
    if (s.startsWith('|')) s = s.substring(1);
    if (s.endsWith('|')) s = s.substring(0, s.length - 1);
    return s.split('|').map((c) => c.trim().replaceAll(r'\|', '|')).toList();
  }

  static bool _isSeparator(List<String> cells) =>
      cells.isNotEmpty && cells.every((c) => RegExp(r'^:?-{1,}:?$').hasMatch(c.trim()));

  /// A markdown table as an actual table: header row, columns, alignment, hairlines.
  /// Wider than the pane scrolls sideways instead of squeezing or clipping.
  Widget _table(List<String> block, TextStyle base) {
    final rows = <List<String>>[];
    var aligns = <TextAlign>[];
    for (final line in block) {
      final cells = _cells(line);
      if (_isSeparator(cells)) {
        aligns = [
          for (final c in cells)
            c.startsWith(':') && c.endsWith(':')
                ? TextAlign.center
                : c.endsWith(':')
                    ? TextAlign.right
                    : TextAlign.left,
        ];
        continue;
      }
      if (cells.any((c) => c.isNotEmpty)) rows.add(cells);
    }
    if (rows.isEmpty) return const SizedBox.shrink();

    final cols = rows.map((r) => r.length).reduce(math.max);
    final header = rows.length > 1;
    final headStyle = base.copyWith(fontWeight: FontWeight.w700, color: VColors.textPrimary);
    const padH = 10.0;

    final widths = List<double>.filled(cols, 44);
    final tp = TextPainter(textDirection: TextDirection.ltr);
    for (final r in rows) {
      for (var c = 0; c < cols; c++) {
        final cell = c < r.length ? r[c] : '';
        tp.text = TextSpan(text: cell, style: base);
        tp.layout();
        widths[c] = math.max(widths[c], tp.width + padH * 2);
      }
    }
    for (var c = 0; c < cols; c++) {
      widths[c] = widths[c].clamp(56, 320).toDouble();
    }
    final natural = widths.fold<double>(0, (a, b) => a + b);

    Widget cellText(String cell, int r, int c, double w) => SizedBox(
          width: w,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: padH),
            child: Text.rich(
              TextSpan(children: _inline(cell, r == 0 && header ? headStyle : base)),
              style: r == 0 && header ? headStyle : base,
              textAlign: c < aligns.length ? aligns[c] : TextAlign.left,
            ),
          ),
        );

    Widget buildTable(double width, List<double> w) => SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var r = 0; r < rows.length; r++) ...[
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 7),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var c = 0; c < cols; c++)
                        cellText(c < rows[r].length ? rows[r][c] : '', r, c, w[c]),
                    ],
                  ),
                ),
                if (r < rows.length - 1)
                  Container(
                    height: 0.7,
                    color: r == 0 && header ? VColors.borderLight : VColors.borderSubtle,
                  ),
              ],
            ],
          ),
        );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: LayoutBuilder(builder: (context, cons) {
        final avail = cons.maxWidth;
        if (avail.isFinite && natural > 0 && natural <= avail) {
          final scale = avail / natural;
          return buildTable(avail, [for (final x in widths) x * scale]);
        }
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: buildTable(natural, widths),
        );
      }),
    );
  }

  Widget _codeBlock(String body, TextStyle base) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 7),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 11),
      decoration: BoxDecoration(
        color: const Color(0x40000000),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: VColors.borderSubtle, width: 0.7),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text(
          body,
          style: base.copyWith(
            fontFamily: 'monospace',
            fontSize: (base.fontSize ?? 13) * 0.9,
            height: 1.5,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final base = style ?? VType.callout(weight: FontWeight.w400).copyWith(height: 1.45);
    final lines = text.replaceAll('\r', '').split('\n');
    final children = <Widget>[];
    var i = 0;
    while (i < lines.length) {
      final line = lines[i].trimRight();
      final trimmed = line.trim();
      if (trimmed.isEmpty) {
        children.add(const SizedBox(height: 6));
        i++;
        continue;
      }
      if (_rule.hasMatch(trimmed)) {
        i++;
        continue;
      }

      // Fenced code: everything to the closing fence, verbatim.
      if (trimmed.startsWith('```')) {
        final body = <String>[];
        i++;
        while (i < lines.length && !lines[i].trim().startsWith('```')) {
          body.add(lines[i]);
          i++;
        }
        if (i < lines.length) i++;
        children.add(_codeBlock(body.join('\n'), base));
        continue;
      }

      // A run of pipe lines is one table.
      if (trimmed.startsWith('|')) {
        final block = <String>[];
        while (i < lines.length && lines[i].trim().startsWith('|')) {
          block.add(lines[i].trim());
          i++;
        }
        children.add(_table(block, base));
        continue;
      }

      final h = RegExp(r'^(#{1,6})\s+(.*)$').firstMatch(trimmed);
      if (h != null) {
        final level = h.group(1)!.length;
        children.add(Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 2),
          child: Text.rich(TextSpan(children: _inline(h.group(2)!.replaceAll('*', ''), base)),
              style: base.copyWith(fontWeight: FontWeight.w700, fontSize: (base.fontSize ?? 13) + (level <= 2 ? 3 : 1))),
        ));
        i++;
        continue;
      }

      final b = RegExp(r'^(\s*)[-*•]\s+(.*)$').firstMatch(line);
      final n = RegExp(r'^(\s*)(\d+)[.)]\s+(.*)$').firstMatch(line);
      if (b != null || n != null) {
        final indent = ((b ?? n)!.group(1)!.length / 2).clamp(0, 3) * 12.0;
        final marker = b != null ? '•' : '${n!.group(2)}.';
        final body = b != null ? b.group(2)! : n!.group(3)!;
        children.add(Padding(
          padding: EdgeInsets.only(left: indent, top: 1, bottom: 1),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 18, child: Text(marker, style: base.copyWith(color: VColors.textSecondary))),
            Expanded(child: Text.rich(TextSpan(children: _inline(body, base)), style: base)),
          ]),
        ));
        i++;
        continue;
      }

      if (trimmed.startsWith('>')) {
        children.add(Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.only(left: 12),
          decoration: const BoxDecoration(
            border: Border(left: BorderSide(color: VColors.borderLight, width: 2)),
          ),
          child: Text.rich(
            TextSpan(children: _inline(trimmed.replaceFirst(RegExp(r'^>\s?'), ''), base)),
            style: base.copyWith(color: VColors.textSecondary, fontStyle: FontStyle.italic),
          ),
        ));
        i++;
        continue;
      }

      children.add(Text.rich(TextSpan(children: _inline(line, base)), style: base));
      i++;
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: children);
  }
}
