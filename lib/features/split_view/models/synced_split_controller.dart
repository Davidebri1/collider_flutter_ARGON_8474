import 'package:flutter/foundation.dart';

/// The content a split tab can point at.
///
/// The kinds map onto surfaces that exist in this build: the in-app browser,
/// files, documents, smart gen, media and the ticker research feed.
enum SplitContentKind {
  blankChooser,
  newsApp,
  webBrowser,
  fileManager,
  docProcessor,
  smartGenBoard,
  mediaPlayer,
}

/// One indexed tab slot (1..10) inside a split pane.
///
/// Sparse-indexed: a pane can hold any subset of slots 1..10 (e.g. {1, 2, 4, 7}).
class SplitTabSlot {
  final int index; // 1..10
  String title;
  SplitContentKind kind;
  String subtitle;
  String? payloadUrlOrPath;
  List<String> droppedAssets;

  SplitTabSlot({
    required this.index,
    required this.title,
    required this.kind,
    this.subtitle = '',
    this.payloadUrlOrPath,
    List<String>? droppedAssets,
  }) : droppedAssets = droppedAssets ?? [];
}

/// One split pane in the 2, 3 or 4 split control room.
class SplitPaneState {
  final String paneId;
  String paneLabel;
  bool isSynced;
  bool isMinimized;
  bool isMaximizedInWindow;
  int activeTabIndex;

  /// Non-invasive prompt: a synced pane selected an index this window does not hold.
  int? pendingMissingSyncIndex;

  /// Sparse map of tab index (1..10) -> SplitTabSlot
  final Map<int, SplitTabSlot> tabs;

  SplitPaneState({
    required this.paneId,
    required this.paneLabel,
    this.isSynced = true,
    this.isMinimized = false,
    this.isMaximizedInWindow = false,
    this.activeTabIndex = 1,
    this.pendingMissingSyncIndex,
    Map<int, SplitTabSlot>? initialTabs,
  }) : tabs = initialTabs ?? {};

  SplitTabSlot? get activeSlot => tabs[activeTabIndex];
}

/// System-level synced multi-pane split view controller (2, 3 or 4 splits; sparse tabs 1..10).
class SyncedSplitController extends ChangeNotifier {
  static final SyncedSplitController instance = SyncedSplitController._internal();
  factory SyncedSplitController() => instance;

  int _splitCount = 2; // 2, 3 or 4 panes
  bool _globalSyncEnabled = true;
  late final List<SplitPaneState> _panes;

  SyncedSplitController._internal() {
    _panes = [
      // Pane 1 (top / top-left): research, media and browser tabs.
      SplitPaneState(
        paneId: 'pane_1',
        paneLabel: 'Top Window (Research)',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: {
          1: SplitTabSlot(
            index: 1,
            title: 'Research Feed',
            kind: SplitContentKind.newsApp,
            subtitle: 'Ticker summaries and source documents',
          ),
          2: SplitTabSlot(
            index: 2,
            title: 'Media & Audio',
            kind: SplitContentKind.mediaPlayer,
            subtitle: 'Receives assets from Bottom Window #2',
            droppedAssets: ['Impeller_Shader_Diagram_4K.png', 'VisionOS_Window_Spec.pdf'],
          ),
          3: SplitTabSlot(
            index: 3,
            title: 'Smart Gen Board',
            kind: SplitContentKind.smartGenBoard,
            subtitle: 'Kanban boards, cards and tables',
          ),
          4: SplitTabSlot(
            index: 4,
            title: 'In-App Browser',
            kind: SplitContentKind.webBrowser,
            subtitle: 'Web view, proxy pages, tab strip',
          ),
        },
      ),
      // Pane 2 (bottom / bottom-left): files, browser and document tabs.
      SplitPaneState(
        paneId: 'pane_2',
        paneLabel: 'Bottom Window (Files, Browser & Docs)',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: {
          1: SplitTabSlot(
            index: 1,
            title: 'In-App Browser',
            kind: SplitContentKind.webBrowser,
            subtitle: 'Web view, proxy pages, tab strip',
          ),
          2: SplitTabSlot(
            index: 2,
            title: 'Files',
            kind: SplitContentKind.fileManager,
            subtitle: 'Receives assets from Top Window #2',
            droppedAssets: ['observatory_4k.jpg', 'Collider_PRD_5.xlsx'],
          ),
          3: SplitTabSlot(
            index: 3,
            title: 'Documents',
            kind: SplitContentKind.docProcessor,
            subtitle: 'PDF, DOCX and markdown processor',
          ),
          4: SplitTabSlot(
            index: 4,
            title: 'Research Browser',
            kind: SplitContentKind.webBrowser,
            subtitle: 'docs.flutter.dev reference pages',
          ),
          5: SplitTabSlot(
            index: 5,
            title: 'Downloads',
            kind: SplitContentKind.fileManager,
            subtitle: 'Downloaded files and folders',
          ),
          6: SplitTabSlot(
            index: 6,
            title: 'Smart Gen Board',
            kind: SplitContentKind.smartGenBoard,
            subtitle: 'Kanban boards, cards and tables',
          ),
          7: SplitTabSlot(
            index: 7,
            title: 'Assets',
            kind: SplitContentKind.fileManager,
            subtitle: 'Archive assets held in this window',
          ),
        },
      ),
      // Pane 3 (top-right when 3 or 4 splits are active).
      SplitPaneState(
        paneId: 'pane_3',
        paneLabel: 'Pane 3 (Boards & Documents)',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: {
          1: SplitTabSlot(
            index: 1,
            title: 'Smart Gen Board',
            kind: SplitContentKind.smartGenBoard,
            subtitle: 'Kanban boards, cards and tables',
          ),
          2: SplitTabSlot(
            index: 2,
            title: 'Documents',
            kind: SplitContentKind.docProcessor,
            subtitle: 'Live document view',
          ),
          6: SplitTabSlot(
            index: 6,
            title: 'Research Browser',
            kind: SplitContentKind.webBrowser,
            subtitle: 'Sparse index #6: indexes 3, 4 and 5 absent',
          ),
        },
      ),
      // Pane 4 (bottom-right when 4 splits are active).
      SplitPaneState(
        paneId: 'pane_4',
        paneLabel: 'Pane 4 (Media & Assets)',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: {
          2: SplitTabSlot(
            index: 2,
            title: 'Media & Audio',
            kind: SplitContentKind.mediaPlayer,
            subtitle: 'Video playback and audio monitor',
          ),
          3: SplitTabSlot(
            index: 3,
            title: 'Files',
            kind: SplitContentKind.fileManager,
            subtitle: 'Sparse index #3: index 1 absent',
          ),
        },
      ),
    ];
  }

  int get splitCount => _splitCount;
  bool get globalSyncEnabled => _globalSyncEnabled;
  List<SplitPaneState> get activePanes => _panes.take(_splitCount).toList();

  void setSplitCount(int count) {
    _splitCount = count.clamp(2, 4);
    notifyListeners();
  }

  void toggleGlobalSync([bool? value]) {
    _globalSyncEnabled = value ?? !_globalSyncEnabled;
    for (final p in _panes) {
      p.isSynced = _globalSyncEnabled;
    }
    notifyListeners();
  }

  void togglePaneSync(String paneId) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    pane.isSynced = !pane.isSynced;
    notifyListeners();
  }

  /// Collapses the content of [paneId]; the pane frame keeps its geometry.
  void togglePaneMinimized(String paneId) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    pane.isMinimized = !pane.isMinimized;
    notifyListeners();
  }

  /// Gives [paneId] the whole control room; any other maximized pane is released.
  void togglePaneMaximized(String paneId) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    final next = !pane.isMaximizedInWindow;
    for (final p in _panes) {
      p.isMaximizedInWindow = false;
    }
    pane.isMaximizedInWindow = next;
    notifyListeners();
  }

  /// Selects tab index [tabIndex] (1..10) in [sourcePaneId].
  ///
  /// When sync is on for the source pane, every other synced pane switches to
  /// its own [tabIndex]. A synced pane that does not hold the index keeps its
  /// view and surfaces a prompt asking whether to create it.
  void selectTabInPane(String sourcePaneId, int tabIndex) {
    final source = _panes.firstWhere((p) => p.paneId == sourcePaneId);
    source.activeTabIndex = tabIndex;
    source.pendingMissingSyncIndex = null;

    if (_globalSyncEnabled && source.isSynced) {
      for (final other in activePanes) {
        if (other.paneId == sourcePaneId || !other.isSynced) continue;
        if (other.tabs.containsKey(tabIndex)) {
          other.activeTabIndex = tabIndex;
          other.pendingMissingSyncIndex = null;
        } else {
          other.pendingMissingSyncIndex = tabIndex;
        }
      }
    }
    notifyListeners();
  }

  /// Creates sparse tab slot [tabIndex] (1..10) in [paneId] without requiring
  /// intermediate tabs. Opens the content chooser unless [initialKind] is set.
  void createSparseTab(
    String paneId,
    int tabIndex, {
    String? title,
    SplitContentKind initialKind = SplitContentKind.blankChooser,
    String subtitle = 'Content source not assigned yet',
    bool takeFocus = true,
  }) {
    if (tabIndex < 1 || tabIndex > 10) return;
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    pane.tabs[tabIndex] = SplitTabSlot(
      index: tabIndex,
      title: title ?? 'Tab #$tabIndex (Blank)',
      kind: initialKind,
      subtitle: subtitle,
    );
    pane.pendingMissingSyncIndex = null;
    if (takeFocus) {
      pane.activeTabIndex = tabIndex;
    }
    notifyListeners();
  }

  void dismissMissingSyncPrompt(String paneId) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    pane.pendingMissingSyncIndex = null;
    notifyListeners();
  }

  void assignContentToTab(
    String paneId,
    int tabIndex, {
    required String title,
    required SplitContentKind kind,
    required String subtitle,
  }) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    final slot = pane.tabs[tabIndex];
    if (slot != null) {
      slot.title = title;
      slot.kind = kind;
      slot.subtitle = subtitle;
      notifyListeners();
    }
  }

  void renameTab(String paneId, int tabIndex, String newTitle) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    final slot = pane.tabs[tabIndex];
    if (slot != null && newTitle.trim().isNotEmpty) {
      slot.title = newTitle.trim();
      notifyListeners();
    }
  }

  void removeTab(String paneId, int tabIndex) {
    final pane = _panes.firstWhere((p) => p.paneId == paneId);
    if (pane.tabs.length <= 1) return;
    pane.tabs.remove(tabIndex);
    if (!pane.tabs.containsKey(pane.activeTabIndex)) {
      pane.activeTabIndex = pane.tabs.keys.first;
    }
    notifyListeners();
  }

  /// Cross-pane drag and drop: moves an asset into the target pane's active tab.
  void dropAssetIntoPane(String targetPaneId, String assetName) {
    final pane = _panes.firstWhere((p) => p.paneId == targetPaneId);
    final slot = pane.activeSlot;
    if (slot != null && !slot.droppedAssets.contains(assetName)) {
      slot.droppedAssets.insert(0, assetName);
      notifyListeners();
    }
  }

  /// Opens an item in a new split tab, either taking focus or in the background.
  void openItemInNewSplitTab({
    required String targetPaneId,
    required String title,
    required SplitContentKind kind,
    required String subtitle,
    required bool takeFocus,
  }) {
    final pane = _panes.firstWhere((p) => p.paneId == targetPaneId);
    // First free index 1..10.
    int chosenIndex = 1;
    for (int i = 1; i <= 10; i++) {
      if (!pane.tabs.containsKey(i)) {
        chosenIndex = i;
        break;
      }
    }
    createSparseTab(
      targetPaneId,
      chosenIndex,
      title: title,
      initialKind: kind,
      subtitle: subtitle,
      takeFocus: takeFocus,
    );
  }
}
