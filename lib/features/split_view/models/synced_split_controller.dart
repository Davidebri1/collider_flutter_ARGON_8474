import 'package:flutter/foundation.dart';

enum SplitContentKind {
  blankChooser,
  newsApp,
  webBrowser,
  fileManager,
  docProcessor,
  smartGenBoard,
  mediaPlayer,
}

/// Sparse-indexed tab slot (1..10). A pane can hold any subset of indexes.
class SplitTabSlot {
  final int index;
  String title;
  SplitContentKind kind;
  String subtitle;
  String? payloadUrlOrPath;
  final List<String> droppedAssets;

  SplitTabSlot({
    required this.index,
    required this.title,
    required this.kind,
    this.subtitle = '',
    this.payloadUrlOrPath,
    List<String>? droppedAssets,
  }) : droppedAssets = droppedAssets ?? <String>[];
}

class SplitPaneState {
  final String paneId;
  final String paneLabel;
  bool isSynced;
  bool isMinimized;
  bool isExpanded;
  int activeTabIndex;
  int? pendingMissingSyncIndex;
  final Map<int, SplitTabSlot> tabs;

  SplitPaneState({
    required this.paneId,
    required this.paneLabel,
    this.isSynced = true,
    this.isMinimized = false,
    this.isExpanded = false,
    this.activeTabIndex = 1,
    this.pendingMissingSyncIndex,
    Map<int, SplitTabSlot>? initialTabs,
  }) : tabs = initialTabs ?? <int, SplitTabSlot>{};

  SplitTabSlot? get activeSlot => tabs[activeTabIndex];
}

/// System-level synced multi-pane split view controller (2/3/4 panes, sparse tabs 1..10).
class SyncedSplitController extends ChangeNotifier {
  SyncedSplitController._internal() {
    _panes = <SplitPaneState>[
      SplitPaneState(
        paneId: 'pane_1',
        paneLabel: 'Top Window',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: <int, SplitTabSlot>{
          1: SplitTabSlot(index: 1, title: 'Reuters Live Wire', kind: SplitContentKind.newsApp, subtitle: 'Breaking global market & tech wire'),
          2: SplitTabSlot(index: 2, title: 'Ars Technica', kind: SplitContentKind.newsApp, subtitle: 'Synced #2: drag assets to another pane', droppedAssets: <String>['Impeller_Shader_Diagram_4K.png', 'VisionOS_Window_Spec.pdf']),
          3: SplitTabSlot(index: 3, title: 'Hacker News', kind: SplitContentKind.newsApp, subtitle: 'Engineering threads & repos'),
          4: SplitTabSlot(index: 4, title: 'Bloomberg Tech', kind: SplitContentKind.newsApp, subtitle: 'AI infrastructure coverage'),
        },
      ),
      SplitPaneState(
        paneId: 'pane_2',
        paneLabel: 'Bottom Window',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: <int, SplitTabSlot>{
          1: SplitTabSlot(index: 1, title: 'Google Browser', kind: SplitContentKind.webBrowser, subtitle: 'https://www.google.com (bounded window)'),
          2: SplitTabSlot(index: 2, title: 'Asset Vault', kind: SplitContentKind.fileManager, subtitle: 'Synced #2: receives assets from Top #2', droppedAssets: <String>['observatory_4k.jpg', 'Collider_PRD_5.xlsx']),
          3: SplitTabSlot(index: 3, title: 'PDF / DOCX', kind: SplitContentKind.docProcessor, subtitle: 'Inline document processor'),
          4: SplitTabSlot(index: 4, title: 'Research Browser', kind: SplitContentKind.webBrowser, subtitle: 'https://docs.flutter.dev'),
          5: SplitTabSlot(index: 5, title: 'Downloads', kind: SplitContentKind.fileManager, subtitle: 'Recent downloaded files'),
          6: SplitTabSlot(index: 6, title: 'Smart Gen Board', kind: SplitContentKind.smartGenBoard, subtitle: 'Kanban & board view'),
          7: SplitTabSlot(index: 7, title: 'Security Archive #7', kind: SplitContentKind.fileManager, subtitle: 'Select #7 to test missing-tab sync prompt'),
        },
      ),
      SplitPaneState(
        paneId: 'pane_3',
        paneLabel: 'Pane 3',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: <int, SplitTabSlot>{
          1: SplitTabSlot(index: 1, title: 'Smart Gen Board', kind: SplitContentKind.smartGenBoard, subtitle: 'Kanban & Notebook view'),
          2: SplitTabSlot(index: 2, title: 'Spec Processor', kind: SplitContentKind.docProcessor, subtitle: 'Synced #2: live spec viewer'),
          6: SplitTabSlot(index: 6, title: 'Sparse Tab #6', kind: SplitContentKind.webBrowser, subtitle: 'Sparse index (#6 without #3-#5)'),
        },
      ),
      SplitPaneState(
        paneId: 'pane_4',
        paneLabel: 'Pane 4',
        isSynced: true,
        activeTabIndex: 2,
        initialTabs: <int, SplitTabSlot>{
          2: SplitTabSlot(index: 2, title: 'Media Monitor', kind: SplitContentKind.mediaPlayer, subtitle: 'Synced #2: 4K video & waveform monitor'),
          3: SplitTabSlot(index: 3, title: 'Sparse Tab #3', kind: SplitContentKind.fileManager, subtitle: 'Demonstrates sparse indexing'),
        },
      ),
    ];
  }

  static final SyncedSplitController instance = SyncedSplitController._internal();
  factory SyncedSplitController() => instance;

  int _splitCount = 2;
  bool _globalSyncEnabled = true;
  late final List<SplitPaneState> _panes;

  int get splitCount => _splitCount;
  bool get globalSyncEnabled => _globalSyncEnabled;
  List<SplitPaneState> get activePanes => _panes.take(_splitCount).toList(growable: false);

  void setSplitCount(int count) {
    _splitCount = count.clamp(2, 4);
    notifyListeners();
  }

  void toggleGlobalSync([bool? value]) {
    _globalSyncEnabled = value ?? !_globalSyncEnabled;
    for (final p in _panes) {
      p.isSynced = _globalSyncEnabled;
      p.pendingMissingSyncIndex = null;
    }
    notifyListeners();
  }

  void togglePaneSync(String paneId) {
    final pane = _pane(paneId);
    pane.isSynced = !pane.isSynced;
    pane.pendingMissingSyncIndex = null;
    notifyListeners();
  }

  void selectTabInPane(String sourcePaneId, int tabIndex) {
    final source = _pane(sourcePaneId);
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

  void createSparseTab(
    String paneId,
    int tabIndex, {
    String? title,
    SplitContentKind initialKind = SplitContentKind.blankChooser,
    String subtitle = 'Choose an app, recent window, file, or folder',
    bool takeFocus = true,
  }) {
    if (tabIndex < 1 || tabIndex > 10) return;
    final pane = _pane(paneId);
    pane.tabs[tabIndex] = SplitTabSlot(
      index: tabIndex,
      title: title ?? 'Tab #$tabIndex (Blank)',
      kind: initialKind,
      subtitle: subtitle,
    );
    pane.pendingMissingSyncIndex = null;
    if (takeFocus) pane.activeTabIndex = tabIndex;
    notifyListeners();
  }

  void dismissMissingSyncPrompt(String paneId) {
    _pane(paneId).pendingMissingSyncIndex = null;
    notifyListeners();
  }

  void assignContentToTab(
    String paneId,
    int tabIndex, {
    required String title,
    required SplitContentKind kind,
    required String subtitle,
  }) {
    final slot = _pane(paneId).tabs[tabIndex];
    if (slot == null) return;
    slot.title = title;
    slot.kind = kind;
    slot.subtitle = subtitle;
    notifyListeners();
  }

  void renameTab(String paneId, int tabIndex, String newTitle) {
    final slot = _pane(paneId).tabs[tabIndex];
    final name = newTitle.trim();
    if (slot == null || name.isEmpty) return;
    slot.title = name;
    notifyListeners();
  }

  void removeTab(String paneId, int tabIndex) {
    final pane = _pane(paneId);
    if (pane.tabs.length <= 1) return;
    pane.tabs.remove(tabIndex);
    if (!pane.tabs.containsKey(pane.activeTabIndex)) {
      final keys = pane.tabs.keys.toList()..sort();
      pane.activeTabIndex = keys.first;
    }
    notifyListeners();
  }

  void dropAssetIntoPane(String targetPaneId, String assetName) {
    final slot = _pane(targetPaneId).activeSlot;
    if (slot == null || slot.droppedAssets.contains(assetName)) return;
    slot.droppedAssets.insert(0, assetName);
    notifyListeners();
  }

  void openItemInNewSplitTab({
    required String targetPaneId,
    required String title,
    required SplitContentKind kind,
    required String subtitle,
    required bool takeFocus,
  }) {
    final pane = _pane(targetPaneId);
    int chosenIndex = 1;
    for (int i = 1; i <= 10; i++) {
      if (!pane.tabs.containsKey(i)) {
        chosenIndex = i;
        break;
      }
    }
    createSparseTab(targetPaneId, chosenIndex, title: title, initialKind: kind, subtitle: subtitle, takeFocus: takeFocus);
  }

  SplitPaneState _pane(String paneId) => _panes.firstWhere((p) => p.paneId == paneId);
}
