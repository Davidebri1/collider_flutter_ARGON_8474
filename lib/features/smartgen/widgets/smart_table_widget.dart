import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../core/theme/edge_fade.dart';
import 'smartgen_tokens.dart';
import '../smartgen_store.dart';

/// REQ-18 & PRD R24: Universal Editable Data Visualizer & Polymorphic List View.
/// Shows every standard and custom field as a sortable, filterable, inline-editable column.
class SmartTableWidget extends StatefulWidget {
  final SmartGenStore store;
  final String query;
  final ValueChanged<SgCard>? onSelectCard;

  const SmartTableWidget({
    super.key,
    required this.store,
    this.query = '',
    this.onSelectCard,
  });

  @override
  State<SmartTableWidget> createState() => _SmartTableWidgetState();
}

class _SmartTableWidgetState extends State<SmartTableWidget> {
  String? _sortCol;
  bool _sortAsc = true;
  String _typeFilter = 'All';

  List<String> get _customColNames {
    final names = <String>{};
    for (final t in widget.store.cardTypes) {
      for (final def in widget.store.customFieldsForType(t)) {
        names.add(def.name);
      }
    }
    for (final c in widget.store.allCards) {
      names.addAll(c.customFields.keys);
    }
    return names.toList();
  }

  List<SgCard> _filteredAndSortedCards() {
    final q = widget.query.trim().toLowerCase();
    final list = widget.store.allCards.where((c) {
      if (_typeFilter != 'All' && c.type != _typeFilter) return false;
      if (q.isEmpty) return true;
      return c.title.toLowerCase().contains(q) ||
          c.subtitle.toLowerCase().contains(q) ||
          c.assignee.toLowerCase().contains(q) ||
          c.status.toLowerCase().contains(q) ||
          c.company.toLowerCase().contains(q);
    }).toList();

    if (_sortCol != null) {
      list.sort((a, b) {
        int cmp;
        switch (_sortCol) {
          case 'type':
            cmp = a.type.compareTo(b.type);
            break;
          case 'status':
            cmp = a.status.compareTo(b.status);
            break;
          case 'priority':
            cmp = a.priority.compareTo(b.priority);
            break;
          case 'assignee':
            cmp = a.assignee.compareTo(b.assignee);
            break;
          case 'dueDate':
            cmp = a.dueDate.compareTo(b.dueDate);
            break;
          default:
            final sc = _sortCol!;
            if (a.customFields.containsKey(sc) || b.customFields.containsKey(sc)) {
              cmp = '${a.customFields[sc] ?? ''}'.compareTo('${b.customFields[sc] ?? ''}');
            } else {
              cmp = a.title.compareTo(b.title);
            }
        }
        return _sortAsc ? cmp : -cmp;
      });
    }
    return list;
  }

  void _toggleSort(String col) {
    setState(() {
      if (_sortCol == col) {
        _sortAsc = !_sortAsc;
      } else {
        _sortCol = col;
        _sortAsc = col == 'title' ? false : true;
      }
    });
  }

  String _exportCsv(List<SgCard> rows, List<String> customCols) {
    final headers = ['ID', 'Title', 'Type', 'Status', 'Priority', 'Assignee', 'Due Date', ...customCols];
    final sb = StringBuffer()..writeln(headers.join(','));
    for (final c in rows) {
      final base = [
        c.id,
        '"${c.title.replaceAll('"', '""')}"',
        c.type,
        c.status,
        c.priority,
        c.assignee,
        c.dueDate,
        ...customCols.map((k) => '"${c.customFields[k] ?? ''}"'),
      ];
      sb.writeln(base.join(','));
    }
    return sb.toString();
  }

  @override
  Widget build(BuildContext context) {
    final rows = _filteredAndSortedCards();
    final customCols = _customColNames;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final t in ['All', ...widget.store.cardTypes])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: VTabPill(
                          label: t,
                          selected: _typeFilter == t,
                          onTap: () => setState(() => _typeFilter = t),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            VCircleIconButton(
              icon: Icons.table_view_rounded,
              tooltip: 'Copy CSV Export',
              onTap: () {
                Clipboard.setData(ClipboardData(text: _exportCsv(rows, customCols)));
              },
            ),
            const SizedBox(width: 8),
            VCircleIconButton(
              icon: Icons.data_object_rounded,
              tooltip: 'Copy JSON Export',
              onTap: () {
                final j = jsonEncode(rows.map((r) => r.toJson()).toList());
                Clipboard.setData(ClipboardData(text: j));
              },
            ),
          ],
        ),
        const SizedBox(height: VSpacing.sm),
        Expanded(
          child: EdgeFade(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                width: 920 + (customCols.length * 140.0),
                child: Column(
                  children: [
                    _buildHeaderRow(customCols),
                    const Divider(color: VColors.glassBorder, height: 1),
                    Expanded(
                      child: ListView.separated(
                        itemCount: rows.length,
                        separatorBuilder: (_, __) => const Divider(color: VColors.glassBorder, height: 1),
                        itemBuilder: (context, idx) => _buildDataRow(rows[idx], customCols),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildHeaderCell(String label, String key, double width) {
    final isSorted = _sortCol == key;
    return GestureDetector(
      onTap: () => _toggleSort(key),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: width,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: [
              Flexible(
                child: Text(
                  label,
                  style: VType.callout.copyWith(fontWeight: FontWeight.w700),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (isSorted) ...[
                const SizedBox(width: 4),
                Icon(
                  _sortAsc ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                  size: 13,
                  color: VColors.accentBlue,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeaderRow(List<String> customCols) {
    return Container(
      decoration: BoxDecoration(
        color: VColors.fillCell,
        borderRadius: BorderRadius.circular(VRadius.sm),
      ),
      child: Row(
        children: [
          _buildHeaderCell('Title', 'title', 260),
          _buildHeaderCell('Type (Convert)', 'type', 140),
          _buildHeaderCell('Status', 'status', 130),
          _buildHeaderCell('Priority', 'priority', 130),
          _buildHeaderCell('Assignee', 'assignee', 120),
          _buildHeaderCell('Due / Timer', 'dueDate', 130),
          for (final c in customCols) _buildHeaderCell(c, c, 140),
        ],
      ),
    );
  }

  Widget _buildDataRow(SgCard card, List<String> customCols) {
    final hue = VCardHues.byId(card.color);
    return Container(
      key: ValueKey('row_${card.id}'),
      decoration: BoxDecoration(
        gradient: hue.surfaceGradient(opacity: 0.14),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 260,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              child: TextFormField(
                key: ValueKey('title_${card.id}'),
                initialValue: card.title,
                style: VType.body,
                decoration: const InputDecoration(isDense: true, border: InputBorder.none),
                onChanged: (v) {
                  card.title = v;
                  widget.store.updateCardInPlace(card);
                },
              ),
            ),
          ),
          SizedBox(
            width: 140,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  isExpanded: true,
                  isDense: true,
                  value: widget.store.cardTypes.contains(card.type) ? card.type : widget.store.cardTypes.first,
                  dropdownColor: VColors.surfaceScaffold,
                  style: VType.callout,
                  items: [
                    for (final t in widget.store.cardTypes)
                      DropdownMenuItem(value: t, child: Text(t)),
                  ],
                  onChanged: (val) {
                    if (val != null) widget.store.convertCardType(card.id, val);
                  },
                ),
              ),
            ),
          ),
          SizedBox(
            width: 130,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(card.status, style: VType.callout),
            ),
          ),
          SizedBox(
            width: 130,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(card.priority, style: VType.callout),
            ),
          ),
          SizedBox(
            width: 120,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: TextFormField(
                key: ValueKey('assignee_${card.id}'),
                initialValue: card.assignee,
                style: VType.callout,
                decoration: const InputDecoration(isDense: true, border: InputBorder.none),
                onChanged: (v) {
                  card.assignee = v;
                  widget.store.updateCardInPlace(card);
                },
              ),
            ),
          ),
          SizedBox(
            width: 130,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Text(
                card.urgent ? card.formatCountdown(widget.store.now) : card.dueDate,
                style: card.urgent ? VType.tabularTimer : VType.caption,
              ),
            ),
          ),
          for (final c in customCols)
            SizedBox(
              width: 140,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: TextFormField(
                  key: ValueKey('cf_${card.id}_$c'),
                  initialValue: '${card.customFields[c] ?? ''}',
                  style: VType.callout,
                  decoration: const InputDecoration(isDense: true, border: InputBorder.none, hintText: '—'),
                  onChanged: (v) {
                    card.customFields[c] = v;
                    widget.store.updateCardInPlace(card);
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}
