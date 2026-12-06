// Model-response rendering, on gpt_markdown. Made by mavis.
//
// One renderer for every model answer, streaming or settled. gpt_markdown
// parses the Markdown, keeps the paragraphs that have settled while a reply is
// still arriving, and draws LaTeX, code blocks and citation chips — the app's
// own typography and palette decide how all of that looks.
import 'package:gpt_markdown/gpt_markdown.dart';
import 'package:material_ui/material_ui.dart';

import '../platform/open_url.dart';
import '../theme/spatial_theme.dart';
import 'vision_tokens.dart';

/// Renders a model response as Markdown.
///
/// The styling is the app's own: Cormorant Garamond for headings, Instrument
/// Sans for everything else, and the ink and glass palette for surfaces.
/// Nothing here introduces a face or a colour the app does not already own.
class ResponseMarkdown extends StatefulWidget {
  const ResponseMarkdown(
    this.text, {
    super.key,
    this.style,
    this.onCite,
    this.streaming = false,
  });

  /// The response, as Markdown.
  final String text;

  /// The base type style for the response. Defaults to the app's callout.
  final TextStyle? style;

  /// When given, a citation like [3] or [2, 5] becomes a small mark that
  /// opens that source.
  final void Function(int n)? onCite;

  /// Whether more of this response may still arrive.
  ///
  /// While it may, the renderer holds a half-written emphasis or formula back
  /// instead of flashing it as raw source.
  final bool streaming;

  @override
  State<ResponseMarkdown> createState() => _ResponseMarkdownState();
}

class _ResponseMarkdownState extends State<ResponseMarkdown> {
  /// Citations naming more than one source, e.g. [2, 5]. A single [2] is the
  /// package's own source tag; this pattern only claims the lists it cannot
  /// read itself.
  ///
  /// The list is built once and kept. The package compares patterns by
  /// identity, so a list rebuilt on every token would cost a re-parse of the
  /// whole reply.
  late final List<InlinePattern> _citationPatterns = <InlinePattern>[
    InlinePattern(
      pattern: _multiCitation,
      builder: (context, match, style) => _citationList(match.group(1) ?? '', style),
    ),
  ];

  static final RegExp _multiCitation = RegExp(r'\[(\d+(?:\s*[,–-]\s*\d+)+)\]');
  static final RegExp _citationNumber = RegExp(r'\d+');

  @override
  Widget build(BuildContext context) {
    final base = widget.style ?? VType.callout(weight: FontWeight.w400).copyWith(height: 1.45);
    return GptMarkdownTheme(
      gptThemeData: _themeData,
      child: GptMarkdown(
        widget.text,
        style: base,
        styleSheet: _styleSheet,
        inlinePatterns: _citationPatterns,
        isStreaming: widget.streaming,
        useDollarSignsForLatex: true,
        onSourceTagTap: widget.onCite == null ? null : _onSourceTagTap,
        onLinkTap: _openLink,
        inlineSourceTagBuilder: _sourceTagBuilder,
      ),
    );
  }

  /// A citation the package parsed as a source tag, e.g. [3].
  InlineSpan _sourceTagBuilder(SourceTagBuildDetails details) {
    return details.asWidgetSpan(
      _CitationMark(
        label: details.id,
        style: details.style,
        onTap: details.onTap,
      ),
    );
  }

  /// A citation naming several sources, e.g. [2, 5]: one mark per source.
  InlineSpan _citationList(String group, TextStyle style) {
    final marks = <Widget>[];
    for (final match in _citationNumber.allMatches(group)) {
      final number = int.parse(match.group(0)!);
      marks.add(
        _CitationMark(
          label: '$number',
          style: style,
          onTap: widget.onCite == null ? null : () => widget.onCite!(number),
        ),
      );
    }
    return WidgetSpan(
      alignment: PlaceholderAlignment.middle,
      child: Row(mainAxisSize: MainAxisSize.min, children: marks),
    );
  }

  void _onSourceTagTap(String id) {
    final number = int.tryParse(id);
    if (number != null) {
      widget.onCite?.call(number);
    }
  }

  void _openLink(String url, String title) => openUrl(url);
}

/// The small pill a source number renders as.
class _CitationMark extends StatelessWidget {
  const _CitationMark({required this.label, required this.style, this.onTap});

  final String label;
  final TextStyle style;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: MouseRegion(
        cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 1.5),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
          decoration: BoxDecoration(
            color: VColors.fillActive,
            borderRadius: BorderRadius.circular(VRadius.full),
          ),
          child: Text(
            label,
            style: style.copyWith(
              fontSize: (style.fontSize ?? 13) * 0.72,
              height: 1.2,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}

/// The app's Markdown theme: Cormorant Garamond headings, Instrument Sans body,
/// and the one cyan accent for links.
final GptMarkdownThemeData _themeData = GptMarkdownThemeData(
  brightness: Brightness.dark,
  h1: SpatialTypography.cinematicDisplay(fontSize: 16, fontWeight: FontWeight.w600),
  h2: SpatialTypography.cinematicDisplay(fontSize: 14.5, fontWeight: FontWeight.w600),
  h3: VType.headline(),
  h4: VType.headline(weight: FontWeight.w500),
  h5: VType.callout(),
  h6: VType.callout(weight: FontWeight.w500),
  linkColor: VColors.accentCyan,
  linkHoverColor: VColors.accentCyan,
  autoAddDividerLineAfterH1: false,
  hrLineColor: VColors.borderSubtle,
  hrLineThickness: 1,
);

/// The app's Markdown styling, mapped onto the package's component styles.
///
/// Every colour here is a token the app already uses and every face is one of
/// its two.
final GptMarkdownStyleSheet _styleSheet = GptMarkdownStyleSheet(
  heading: const HeadingStyle(
    showDivider: false,
    padding: EdgeInsets.only(top: 10, bottom: 2),
  ),
  link: const LinkStyle(
    color: VColors.accentCyan,
    hoverColor: VColors.accentCyan,
    decoration: TextDecoration.underline,
    decorationThickness: 1,
  ),
  inlineCode: const InlineCodeStyle(
    color: VColors.textPrimary,
    backgroundColor: VColors.fillCell,
    borderColor: VColors.borderSubtle,
    borderWidth: 1,
    borderRadius: Radius.circular(VRadius.xs),
    fontSizeFactor: 0.94,
    fontWeight: FontWeight.w500,
    padding: EdgeInsets.symmetric(horizontal: 4, vertical: 1),
  ),
  list: ListStyle(
    bulletSize: 3,
    bulletColor: VColors.textSecondary,
    markerTextStyle: VType.callout(weight: FontWeight.w400).copyWith(color: VColors.textSecondary),
    indent: 12,
    gapAfterMarker: 6,
  ),
  codeBlock: const CodeBlockStyle(
    backgroundColor: VColors.fillRecessed,
    borderColor: VColors.borderSubtle,
    borderWidth: 1,
    borderRadius: Radius.circular(VRadius.sm),
    padding: EdgeInsets.all(12),
    textColor: VColors.textPrimary,
    showCopyButton: true,
    copyLabel: 'Copy',
    copiedLabel: 'Copied',
  ),
  table: TableStyle(
    borderColor: VColors.borderSubtle,
    borderWidth: 1,
    borderRadius: const Radius.circular(VRadius.sm),
    cellPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    headerBackground: VColors.fillCell,
    headerTextStyle: VType.headline(),
    rowStripeColor: VColors.fillRow,
  ),
  sourceTag: const SourceTagStyle(
    backgroundColor: VColors.fillActive,
    padding: EdgeInsets.zero,
  ),
  blockQuote: BlockQuoteStyle(
    barWidth: 2,
    barColor: VColors.borderLight,
    barRadius: const Radius.circular(VRadius.full),
    backgroundColor: VColors.fillCell,
    padding: const EdgeInsets.only(left: 10, top: 2, bottom: 2),
    textStyle: VType.footnote(),
  ),
  hr: const HrStyle(
    thickness: 1,
    color: VColors.borderSubtle,
    padding: EdgeInsets.symmetric(vertical: 8),
  ),
  latex: LatexStyle(
    textStyle: VType.body(weight: FontWeight.w400),
    padding: const EdgeInsets.symmetric(vertical: 6),
    backgroundColor: VColors.fillCell,
    borderRadius: const Radius.circular(VRadius.sm),
    scrollBlockHorizontally: true,
  ),
  image: const ImageStyle(borderRadius: Radius.circular(VRadius.sm)),
  blockSpacing: 8,
);
