import 'package:material_ui/material_ui.dart';

import '../../../core/vision/vision_kit.dart';
import '../../../models/model_def.dart';
import '../../../models/ticker_item.dart';

/// Compact recognizable badge name/abbreviation for column vote badges & composer ribbon.
String modelShortBadge(ModelDef def) {
  final id = def.id.toLowerCase();
  final label = def.label;
  if (id.contains('bolt')) return 'Bolt';
  if (id.contains('super')) return 'Super';
  if (id.contains('ultra')) return 'Ultra';
  if (id.contains('nano') && id.contains('nemotron')) return 'Nano';
  if (id.contains('lightning')) return 'Light';
  if (id.contains('mistral')) return 'Mistral';
  if (id.contains('minimax')) return 'MM3';
  if (id.contains('glm')) return 'GLM';
  if (id.contains('gpt-5-nano')) return 'GPT-5N';
  if (id.contains('gemini-3-6')) return 'G3.6';
  if (id.contains('grok')) return 'Grok';
  if (id.contains('deepseek')) return 'DS-V3';
  if (id.contains('qwen')) return 'Qwen';
  if (id.contains('llama')) return 'Llama';
  if (def.short.isNotEmpty && def.short.length <= 6) return def.short;
  final parts = label.trim().split(RegExp(r'\s+'));
  return parts.length > 1 ? parts.last : label;
}

/// One unique simplified latest-message takeaway paired with the models holding that position.
class UniqueSummaryGroup {
  final String summary;
  final List<TickerItem> items;

  const UniqueSummaryGroup({required this.summary, required this.items});
}

/// Groups [TickerItem] responses by unique simplified latest-message takeaway.
/// Uses the consensus agent's objective server groups when available, so identical
/// viewpoints group together organically rather than by artificial thresholds.
List<UniqueSummaryGroup> groupUniqueSummaries(
  List<TickerItem> items, {
  List<List<String>> serverGroups = const [],
  Map<String, String> serverSummaries = const {},
}) {
  if (items.isEmpty) return const [];
  final byId = <String, TickerItem>{for (final it in items) it.modelDef.id: it};
  final assigned = <String>{};
  final result = <UniqueSummaryGroup>[];

  if (serverGroups.isNotEmpty) {
    for (final rawGroup in serverGroups) {
      final matched = <TickerItem>[];
      String? header;
      for (final mid in rawGroup) {
        final item = byId[mid];
        if (item == null || !assigned.add(mid)) continue;
        matched.add(item);
        final candidate = (serverSummaries[mid] ?? item.summary).trim();
        if ((header == null || header.isEmpty) && candidate.isNotEmpty) {
          header = candidate;
        }
      }
      if (matched.isNotEmpty) {
        result.add(UniqueSummaryGroup(
          summary: (header != null && header.isNotEmpty) ? header : 'Open conversation…',
          items: matched,
        ));
      }
    }
  }

  final remaining = [for (final it in items) if (!assigned.contains(it.modelDef.id)) it];
  final groups = <String, List<TickerItem>>{};
  final displaySummary = <String, String>{};

  String normalize(String s) {
    final lower = s.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
    return lower.replaceAll(RegExp(r'[^a-z0-9 ]'), '').trim();
  }

  for (final item in remaining) {
    final raw = (serverSummaries[item.modelDef.id] ?? item.summary).trim();
    if (raw.isEmpty) {
      final pendingKey = '__pending_${item.modelDef.id}';
      displaySummary[pendingKey] = item.isStreaming ? 'Thinking…' : 'Open conversation…';
      (groups[pendingKey] ??= []).add(item);
      continue;
    }
    final norm = normalize(raw);
    String? matchedKey;
    if (groups.containsKey(norm)) {
      matchedKey = norm;
    } else {
      final wordsA = norm.split(' ').where((w) => w.length > 2).toSet();
      if (wordsA.isNotEmpty) {
        for (final existingKey in groups.keys) {
          if (existingKey.startsWith('__pending_')) continue;
          final wordsB = existingKey.split(' ').where((w) => w.length > 2).toSet();
          if (wordsB.isEmpty) continue;
          final inter = wordsA.intersection(wordsB).length;
          final minLen = wordsA.length < wordsB.length ? wordsA.length : wordsB.length;
          if (minLen >= 4 && inter / minLen >= 0.80) {
            matchedKey = existingKey;
            break;
          }
        }
      }
    }
    final key = matchedKey ?? norm;
    displaySummary.putIfAbsent(key, () => raw);
    (groups[key] ??= []).add(item);
  }

  for (final entry in groups.entries) {
    result.add(UniqueSummaryGroup(summary: displaySummary[entry.key]!, items: entry.value));
  }

  result.sort((a, b) => b.items.length.compareTo(a.items.length));
  return result;
}

/// Side-by-side columnar viewpoints on equal hierarchical footing:
/// - High-contrast editorial `Consensus` badge pinned on the winning majority column
/// - Ratio indicator (`3/6`, `2/6`) instead of raw counts
/// - Interactive Group Selector Toggle (lit elevated vs dim recessed) syncing to composer ribbon
/// - Color-coded short model badges beneath each summary header
///
/// Three positions sit side by side. Rarely, more than three distinct positions
/// appear - then the row scrolls horizontally instead of wrapping into stacked
/// rows, so every position keeps the same footing. Column geometry is fixed, so
/// the surface never jumps while a reply streams in.
class UniqueSummaryTicker extends StatelessWidget {
  final List<TickerItem> items;
  final List<List<String>> serverGroups;
  final Map<String, String> serverSummaries;
  final String? expandedModelId;
  final Set<String> excludedGroupModelIds;
  final ValueChanged<String> onTapModelChip;
  final ValueChanged<List<String>>? onToggleGroup;
  final VoidCallback? onOpenConsensusMap;
  final bool compact;
  final bool edgeFade;

  const UniqueSummaryTicker({
    super.key,
    required this.items,
    this.serverGroups = const [],
    this.serverSummaries = const {},
    this.expandedModelId,
    this.excludedGroupModelIds = const {},
    required this.onTapModelChip,
    this.onToggleGroup,
    this.onOpenConsensusMap,
    this.compact = false,
    this.edgeFade = true,
  });

  @override
  Widget build(BuildContext context) {
    final groups = groupUniqueSummaries(
      items,
      serverGroups: serverGroups,
      serverSummaries: serverSummaries,
    );
    if (groups.isEmpty) return const SizedBox.shrink();

    final totalModels = items.length;
    final hasAnyFinished = items.any((it) => it.summary.trim().isNotEmpty);
    final columnHeight = compact ? 108.0 : 132.0;

    Widget buildColumn(int index, UniqueSummaryGroup g) {
      final groupIds = [for (final it in g.items) it.modelDef.id];
      final bool isGroupSelected = groupIds.any((id) => !excludedGroupModelIds.contains(id));
      final bool isWinner = index == 0 && totalModels > 1 && hasAnyFinished;
      final String ratioLabel = '${g.items.length}/$totalModels';

      return AnimatedOpacity(
        duration: VMotion.fast,
        curve: Curves.easeOutCubic,
        opacity: isGroupSelected ? 1.0 : 0.44,
        child: AnimatedContainer(
          duration: VMotion.fast,
          curve: Curves.easeOutCubic,
          height: columnHeight,
          padding: EdgeInsets.fromLTRB(compact ? 7 : 9, 6, compact ? 7 : 9, 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            color: isGroupSelected ? const Color(0x16FFFFFF) : const Color(0x06000000),
            border: Border.all(
              color: isWinner && isGroupSelected
                  ? const Color(0x42FFFFFF)
                  : (isGroupSelected ? const Color(0x1EFFFFFF) : const Color(0x0FFFFFFF)),
              width: isWinner ? 0.85 : 0.6,
            ),
            boxShadow: isGroupSelected
                ? [
                    BoxShadow(
                      color: const Color(0x28000000),
                      blurRadius: isWinner ? 14 : 8,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Column top meta: winner editorial `Consensus` badge + ratio (`3/6`) + group toggle
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _CollapsibleBadge(
                    visible: isWinner,
                    child: VPress(
                      onTap: isWinner ? onOpenConsensusMap : null,
                      tooltip: 'View viewpoint map',
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6.5, vertical: 2),
                        margin: const EdgeInsets.only(right: 5),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A0A0D),
                          borderRadius: BorderRadius.circular(VRadius.full),
                          border: Border.all(color: const Color(0x99FFFFFF), width: 0.75),
                          boxShadow: const [
                            BoxShadow(color: Color(0x44FFFFFF), blurRadius: 8, spreadRadius: -1),
                            BoxShadow(color: Color(0x99000000), blurRadius: 6, offset: Offset(0, 2)),
                          ],
                        ),
                        child: Text(
                          'Consensus',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VType.geist(
                            compact ? 8.8 : 9.4,
                            weight: FontWeight.w700,
                            color: Colors.white,
                            height: 1.15,
                            letterSpacing: 0.1,
                          ),
                        ),
                      ),
                    ),
                  ),
                  AnimatedContainer(
                    duration: VMotion.fast,
                    curve: Curves.easeOutCubic,
                    padding: const EdgeInsets.symmetric(horizontal: 5.5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: isWinner ? const Color(0x28FFFFFF) : const Color(0x14FFFFFF),
                      borderRadius: BorderRadius.circular(VRadius.full),
                    ),
                    child: AnimatedSwitcher(
                      duration: VMotion.fast,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [
                          ...previous,
                          if (current != null) current,
                        ],
                      ),
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: child,
                      ),
                      child: Text(
                        ratioLabel,
                        key: ValueKey(isWinner ? 'winner-$ratioLabel' : 'ratio-$ratioLabel'),
                        style: VType.geist(
                          compact ? 9.0 : 9.5,
                          weight: FontWeight.w600,
                          color: isWinner ? Colors.white : VColors.textSecondary,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ),
                  const Spacer(),
                  if (onToggleGroup != null)
                    VPress(
                      onTap: () => onToggleGroup!(groupIds),
                      tooltip: isGroupSelected ? 'Exclude group from reply' : 'Include group in reply',
                      child: AnimatedContainer(
                        duration: VMotion.fast,
                        width: 22,
                        height: 14,
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(VRadius.full),
                          color: isGroupSelected ? const Color(0xD9FFFFFF) : const Color(0x26FFFFFF),
                          boxShadow: isGroupSelected
                              ? const [BoxShadow(color: Color(0x66FFFFFF), blurRadius: 8)]
                              : null,
                        ),
                        child: AnimatedAlign(
                          duration: VMotion.fast,
                          curve: Curves.easeOutCubic,
                          alignment: isGroupSelected ? Alignment.centerRight : Alignment.centerLeft,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isGroupSelected ? const Color(0xFF0A0A0D) : const Color(0x88FFFFFF),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              // Summary text, scrollable inside the column if it runs long
              Flexible(
                fit: FlexFit.loose,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Text(
                    g.summary,
                    style: VOneLine.rowStyle.copyWith(
                      color: isGroupSelected ? VColors.textPrimary : VColors.textSecondary,
                      fontSize: compact ? 10.2 : 11.0,
                      fontWeight: FontWeight.w500,
                      height: 1.32,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 7),
              // Color-coded model abbreviation badges
              Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final item in g.items)
                    _ModelVoteChip(
                      item: item,
                      selected: item.modelDef.id == expandedModelId,
                      compact: compact,
                      onTap: () => onTapModelChip(item.modelDef.id),
                    ),
                ],
              ),
            ],
          ),
        ),
      );
    }

    final layout = groups.length <= 3
        ? Row(
            key: const ValueKey('ticker-columns'),
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (int i = 0; i < groups.length; i++) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(child: buildColumn(i, groups[i])),
              ],
            ],
          )
        // Rare: more than three distinct positions. Scroll them side by side
        // instead of stacking, so the hierarchy never becomes a flat list.
        : SingleChildScrollView(
            key: const ValueKey('ticker-scroll'),
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (int i = 0; i < groups.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  SizedBox(width: compact ? 124 : 142, child: buildColumn(i, groups[i])),
                ],
              ],
            ),
          );

    // The two layouts are different shapes, so cross-fade between them
    // instead of letting the columns teleport into their new arrangement.
    return AnimatedSwitcher(
      duration: VMotion.fast,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.topCenter,
        children: [
          ...previous,
          if (current != null) current,
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: child,
      ),
      child: layout,
    );
  }
}

class _ModelVoteChip extends StatelessWidget {
  final TickerItem item;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;

  const _ModelVoteChip({
    required this.item,
    required this.selected,
    required this.compact,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hue = item.modelDef.providerColor;
    final badgeName = modelShortBadge(item.modelDef);
    return VPress(
      onTap: onTap,
      tooltip: item.modelDef.label,
      child: AnimatedContainer(
        duration: VMotion.fast,
        curve: Curves.easeOutCubic,
        padding: EdgeInsets.symmetric(horizontal: compact ? 6.5 : 7.5, vertical: compact ? 3 : 3.5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(VRadius.full),
          color: selected
              ? Color.alphaBlend(hue.withValues(alpha: 0.36), const Color(0x55121622))
              : Color.alphaBlend(hue.withValues(alpha: 0.16), const Color(0x38121622)),
          border: Border.all(
            color: selected ? hue.withValues(alpha: 0.92) : hue.withValues(alpha: 0.45),
            width: selected ? 1.0 : 0.65,
          ),
          boxShadow: selected
              ? [BoxShadow(color: hue.withValues(alpha: 0.38), blurRadius: 8, spreadRadius: -1)]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: VMotion.fast,
              curve: Curves.easeOutCubic,
              width: compact ? 5.5 : 6.5,
              height: compact ? 5.5 : 6.5,
              margin: const EdgeInsets.only(right: 4),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: item.isStreaming ? hue.withValues(alpha: 0.72) : hue,
                boxShadow: [BoxShadow(color: hue.withValues(alpha: 0.55), blurRadius: 5)],
              ),
            ),
            AnimatedDefaultTextStyle(
              duration: VMotion.fast,
              curve: Curves.easeOutCubic,
              style: VType.geist(
                compact ? 9.5 : 10.2,
                weight: selected ? FontWeight.w700 : FontWeight.w600,
                color: Colors.white,
                height: 1.15,
              ),
              child: Text(
                badgeName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row item that grows into and out of a row instead of popping. The width
/// is scaled rather than the content re-laid out, so neighbours slide over
/// rather than jump.
class _CollapsibleBadge extends StatelessWidget {
  final bool visible;
  final Widget child;

  const _CollapsibleBadge({required this.visible, required this.child});

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: VMotion.fast,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.centerLeft,
        children: [
          ...previous,
          if (current != null) current,
        ],
      ),
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SizeTransition(
          sizeFactor: animation,
          axis: Axis.horizontal,
          alignment: Alignment.centerLeft,
          child: child,
        ),
      ),
      child: visible
          ? KeyedSubtree(key: const ValueKey('shown'), child: child)
          : const SizedBox.shrink(key: ValueKey('hidden')),
    );
  }
}
