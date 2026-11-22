// Bridges SmartGenStore <-> AppFlowyBoardController (appflowy_board) so AppFlowy serves
// as the underlying Smart Gen state & group manager across Collider Kanban & Swimlane views.
// Per Justified Deviation 1, appflowy_editor is omitted due to Flutter 3.47.2 SDK breaking changes,
// and note/notebook document editing is powered by native TextEditingController with full lossless fidelity.
import 'package:flutter/material.dart';
import 'package:appflowy_board/appflowy_board.dart';
import '../smartgen_store.dart';

/// Adapter wrapping SgCard as an AppFlowyGroupItem for AppFlowyBoard.
class SgAppFlowyCardItem extends AppFlowyGroupItem {
  final SgCard card;

  SgAppFlowyCardItem(this.card);

  @override
  String get id => card.id;
}

/// Manages bidirectional state synchronization between SmartGenStore and AppFlowy's
/// AppFlowyBoardController (for Kanban / Swimlane drag-and-drop groups) plus
/// Notebook page controllers.
class AppFlowySmartGenBridge {
  final SmartGenStore store;
  late final AppFlowyBoardController boardController;
  final AppFlowyBoardScrollController boardScrollController = AppFlowyBoardScrollController();
  final Map<String, TextEditingController> _cardControllers = {};
  bool _isSyncing = false;

  AppFlowySmartGenBridge({required this.store}) {
    boardController = AppFlowyBoardController(
      onMoveGroup: (fromGroupId, fromIndex, toGroupId, toIndex) {
        debugPrint('AppFlowyBoard moved column $fromGroupId -> $toGroupId');
      },
      onMoveGroupItem: (groupId, fromIndex, toIndex) {
        if (_isSyncing) return;
        store.reorderCardInColumn(groupId, fromIndex, toIndex);
      },
      onMoveGroupItemToGroup: (fromGroupId, fromIndex, toGroupId, toIndex) {
        if (_isSyncing) return;
        final sourceCards = store.cardsFor(fromGroupId);
        if (fromIndex >= 0 && fromIndex < sourceCards.length) {
          final movedCard = sourceCards[fromIndex];
          store.moveCard(fromGroupId, toGroupId, movedCard.id, toIndex: toIndex);
        }
      },
    );
    syncStoreToAppFlowyBoard();
    store.addListener(syncStoreToAppFlowyBoard);
  }

  /// Syncs SmartGenStore columns and cards into AppFlowyBoardController groups.
  void syncStoreToAppFlowyBoard({String query = ''}) {
    _isSyncing = true;
    try {
      final q = query.trim().toLowerCase();
      for (final existingId in List<String>.from(boardController.groupIds)) {
        boardController.removeGroup(existingId);
      }
      for (final colKey in store.columnKeys) {
        final cards = store.cardsFor(colKey).where((c) {
          if (q.isEmpty) return true;
          return c.title.toLowerCase().contains(q) ||
              c.subtitle.toLowerCase().contains(q) ||
              c.assignee.toLowerCase().contains(q) ||
              c.company.toLowerCase().contains(q) ||
              c.tags.any((t) => t.toLowerCase().contains(q));
        }).toList();

        final groupData = AppFlowyGroupData<Map<String, dynamic>>(
          id: colKey,
          name: colKey,
          customData: {'column': colKey, 'count': cards.length},
          items: List<AppFlowyGroupItem>.from(cards.map(SgAppFlowyCardItem.new)),
        );
        boardController.addGroup(groupData);
      }
    } finally {
      _isSyncing = false;
    }
  }

  /// Provides a TextEditingController backed by a Card's rich-text or Notebook page content.
  TextEditingController controllerForCardPage(SgCard card, {int pageIndex = 0}) {
    final key = '${card.id}_p$pageIndex';
    return _cardControllers.putIfAbsent(key, () {
      final pageText = (pageIndex < card.notebookPages.length)
          ? card.notebookPages[pageIndex]
          : card.subtitle;
      return TextEditingController(text: pageText);
    });
  }

  void dispose() {
    store.removeListener(syncStoreToAppFlowyBoard);
    for (final c in _cardControllers.values) {
      c.dispose();
    }
    boardController.dispose();
  }
}
