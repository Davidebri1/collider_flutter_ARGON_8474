import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'browser_tab.dart';

class BookmarkItem {
  final String title;
  final String url;
  final DateTime createdAt;

  const BookmarkItem({
    required this.title,
    required this.url,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'title': title,
        'url': url,
        'createdAt': createdAt.toIso8601String(),
      };

  factory BookmarkItem.fromJson(Map<String, dynamic> json) => BookmarkItem(
        title: json['title'] as String? ?? 'Bookmark',
        url: json['url'] as String? ?? 'https://www.google.com/?igu=1',
        createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ??
            DateTime.now(),
      );
}

class DownloadItem {
  final String id;
  final String filename;
  final String url;
  final int progress;
  final String status;
  final DateTime downloadedAt;

  DownloadItem({
    required this.id,
    required this.filename,
    required this.url,
    this.progress = 100,
    this.status = 'Completed',
    DateTime? downloadedAt,
  }) : downloadedAt = downloadedAt ?? DateTime.now();

  Map<String, dynamic> toJson() => {
        'id': id,
        'filename': filename,
        'url': url,
        'progress': progress,
        'status': status,
        'downloadedAt': downloadedAt.toIso8601String(),
      };
}

/// Pure-Dart Global Singleton BrowserModel (TECH-04 / R19 / R35 / R78 / R97)
/// Manages tabs, bookmarks, history, downloads, adblock/tracker stats,
/// model context isolation, and debounced state persistence.
class BrowserModel extends ChangeNotifier {
  static final BrowserModel instance = BrowserModel._internal();
  factory BrowserModel() => instance;

  static const String defaultHomeUrl = 'https://www.google.com/?igu=1';
  static const String _prefsKey = 'collider_argon_8474_browser_state_v2';

  final List<BrowserTab> _tabs = [];
  int _currentTabIndex = 0;
  bool _showTabSwitcher = false;
  bool _adBlockEnabled = true;
  bool _popupBlockEnabled = true;
  int _blockedTrackersCount = 42;
  int _blockedPopupsCount = 3;
  Timer? _saveDebounceTimer;

  final List<BookmarkItem> _bookmarks = [
    BookmarkItem(
      title: 'Google Search',
      url: 'https://www.google.com/?igu=1',
      createdAt: DateTime.utc(2026, 11, 1),
    ),
    BookmarkItem(
      title: 'Flutter Documentation',
      url: 'https://docs.flutter.dev',
      createdAt: DateTime.utc(2026, 11, 1),
    ),
    BookmarkItem(
      title: 'Apple visionOS HIG',
      url: 'https://developer.apple.com/design/human-interface-guidelines/designing-for-visionos',
      createdAt: DateTime.utc(2026, 11, 1),
    ),
  ];

  final List<BookmarkItem> _history = [];
  final List<DownloadItem> _downloads = [];

  BrowserTab get _defaultTab => BrowserTab(
        id: 'user_default',
        title: 'Search',
        url: defaultHomeUrl,
        isUserControlling: true,
      );

  BrowserModel._internal() {
    _tabs.add(_defaultTab);
    _restoreState();
  }

  List<BrowserTab> get tabs => List.unmodifiable(_tabs);
  int get currentTabIndex => _tabs.isEmpty
      ? 0
      : _currentTabIndex.clamp(0, math.max(0, _tabs.length - 1));
  BrowserTab get currentTab =>
      _tabs.isNotEmpty ? _tabs[currentTabIndex] : _defaultTab;
  bool get showTabSwitcher => _showTabSwitcher;
  bool get adBlockEnabled => _adBlockEnabled;
  bool get popupBlockEnabled => _popupBlockEnabled;
  int get blockedTrackersCount => _blockedTrackersCount;
  int get blockedPopupsCount => _blockedPopupsCount;
  List<BookmarkItem> get bookmarks => List.unmodifiable(_bookmarks);
  List<BookmarkItem> get history => List.unmodifiable(_history);
  List<DownloadItem> get downloads => List.unmodifiable(_downloads);

  void addTab({
    String? url,
    String? title,
    bool isIncognito = false,
    String? scopedModelId,
    String? modelName,
  }) {
    final finalUrl = url ?? defaultHomeUrl;
    final finalTitle = title ?? (finalUrl.contains('google.com') ? 'Search' : 'New Tab');
    final tab = BrowserTab(
      id: 'tab_${DateTime.now().millisecondsSinceEpoch}_${_tabs.length}',
      title: finalTitle,
      url: finalUrl,
      isModelAssigned: scopedModelId != null,
      modelId: scopedModelId,
      modelName: modelName,
      isUserControlling: scopedModelId == null,
      isIncognito: isIncognito,
    );
    _tabs.add(tab);
    _currentTabIndex = _tabs.length - 1;
    _showTabSwitcher = false;
    _scheduleSave();
    notifyListeners();
  }

  void closeTab(int index) {
    if (index < 0 || index >= _tabs.length) return;
    if (_tabs.length == 1) {
      // Don't close last tab, reset to home
      _tabs[0] = _defaultTab;
      _currentTabIndex = 0;
    } else {
      _tabs.removeAt(index);
      if (index < _currentTabIndex) {
        _currentTabIndex--;
      } else if (_currentTabIndex >= _tabs.length) {
        _currentTabIndex = _tabs.length - 1;
      }
    }
    _scheduleSave();
    notifyListeners();
  }

  void closeTabById(String id) {
    final index = _tabs.indexWhere((t) => t.id == id);
    if (index != -1) {
      closeTab(index);
    }
  }

  void selectTab(int index) {
    if (index >= 0 && index < _tabs.length) {
      _currentTabIndex = index;
      _showTabSwitcher = false;
      notifyListeners();
    }
  }

  void selectTabById(String id) {
    final index = _tabs.indexWhere((t) => t.id == id);
    if (index != -1) {
      selectTab(index);
    }
  }

  void navigateCurrentTab(String rawInput) {
    final q = rawInput.trim();
    if (q.isEmpty) return;
    final isUrl = !q.contains(' ') && (q.contains('.') || q.startsWith('http'));
    final targetUrl = isUrl
        ? (q.startsWith('http') ? q : 'https://$q')
        : 'https://www.google.com/search?igu=1&q=${Uri.encodeComponent(q)}';

    if (_tabs.isEmpty) {
      addTab(url: targetUrl);
      return;
    }

    final cur = currentTab;
    final updated = cur.copyWith(
      url: targetUrl,
      title: isUrl ? Uri.tryParse(targetUrl)?.host ?? q : q,
    );
    _tabs[currentTabIndex] = updated;

    if (!cur.isIncognito) {
      _history.insert(
        0,
        BookmarkItem(
          title: updated.title,
          url: updated.url,
          createdAt: DateTime.now(),
        ),
      );
      if (_history.length > 200) _history.removeLast();
    }

    _scheduleSave();
    notifyListeners();
  }

  /// Fulfills R19 per-model contextual browser isolation
  void openForModelContext(
    String modelId, {
    String? initialUrl,
    String? modelName,
  }) {
    final existingIdx = _tabs.indexWhere((t) => t.modelId == modelId);
    if (existingIdx != -1) {
      _currentTabIndex = existingIdx;
      if (initialUrl != null && initialUrl.isNotEmpty) {
        _tabs[existingIdx] = _tabs[existingIdx].copyWith(url: initialUrl);
      }
    } else {
      final tab = BrowserTab(
        id: 'model_${modelId}_${DateTime.now().millisecondsSinceEpoch}',
        title: modelName != null ? '$modelName Source' : 'Model Context',
        url: (initialUrl != null && initialUrl.isNotEmpty) ? initialUrl : defaultHomeUrl,
        isModelAssigned: true,
        modelId: modelId,
        modelName: modelName,
        isUserControlling: false,
      );
      _tabs.add(tab);
      _currentTabIndex = _tabs.length - 1;
    }
    _showTabSwitcher = false;
    _scheduleSave();
    notifyListeners();
  }

  void toggleTabSwitcher([bool? value]) {
    _showTabSwitcher = value ?? !_showTabSwitcher;
    notifyListeners();
  }

  void toggleBookmarkCurrentTab() {
    final url = currentTab.url;
    final idx = _bookmarks.indexWhere((b) => b.url == url);
    if (idx != -1) {
      _bookmarks.removeAt(idx);
    } else {
      _bookmarks.add(
        BookmarkItem(
          title: currentTab.title,
          url: url,
          createdAt: DateTime.now(),
        ),
      );
    }
    _scheduleSave();
    notifyListeners();
  }

  bool isCurrentTabBookmarked() {
    return _bookmarks.any((b) => b.url == currentTab.url);
  }

  void recordDownload(String filename, String url) {
    _downloads.insert(
      0,
      DownloadItem(
        id: 'dl_${DateTime.now().millisecondsSinceEpoch}',
        filename: filename,
        url: url,
        progress: 100,
        status: 'Completed',
      ),
    );
    notifyListeners();
  }

  void updateCurrentTab({String? title, String? url, String? thumbnailUrl}) {
    if (_tabs.isEmpty) return;
    final cur = currentTab;
    _tabs[currentTabIndex] = cur.copyWith(
      title: title ?? cur.title,
      url: url ?? cur.url,
      thumbnailUrl: thumbnailUrl ?? cur.thumbnailUrl,
    );
    notifyListeners();
  }

  void setAdBlock(bool enabled) {
    _adBlockEnabled = enabled;
    notifyListeners();
  }

  void setPopupBlock(bool enabled) {
    _popupBlockEnabled = enabled;
    notifyListeners();
  }

  void incrementBlockedTrackers([int count = 1]) {
    _blockedTrackersCount += count;
    notifyListeners();
  }

  void incrementBlockedPopups([int count = 1]) {
    _blockedPopupsCount += count;
    notifyListeners();
  }

  void clearHistory() {
    _history.clear();
    _scheduleSave();
    notifyListeners();
  }

  void syncFromTabs(List<BrowserTab> tabs, String activeTabId) {
    _tabs.clear();
    _tabs.addAll(tabs);
    final idx = _tabs.indexWhere((t) => t.id == activeTabId);
    _currentTabIndex = idx != -1 ? idx : 0;
    notifyListeners();
  }

  void _scheduleSave() {
    _saveDebounceTimer?.cancel();
    _saveDebounceTimer = Timer(const Duration(milliseconds: 600), () async {
      try {
        final prefs = await SharedPreferences.getInstance();
        final rawTabs = jsonEncode(_tabs.map((t) => t.toJson()).toList());
        final rawBookmarks = jsonEncode(_bookmarks.map((b) => b.toJson()).toList());
        await prefs.setString('${_prefsKey}_tabs', rawTabs);
        await prefs.setString('${_prefsKey}_bookmarks', rawBookmarks);
      } catch (e) {
        debugPrint('BrowserModel save failed: $e');
      }
    });
  }

  Future<void> _restoreState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final rawTabs = prefs.getString('${_prefsKey}_tabs');
      if (rawTabs != null) {
        final list = (jsonDecode(rawTabs) as List)
            .map((e) => BrowserTab.fromJson(e as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) {
          _tabs.clear();
          _tabs.addAll(list);
          _currentTabIndex = 0;
          notifyListeners();
        }
      }
      final rawBookmarks = prefs.getString('${_prefsKey}_bookmarks');
      if (rawBookmarks != null) {
        final list = (jsonDecode(rawBookmarks) as List)
            .map((e) => BookmarkItem.fromJson(e as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) {
          _bookmarks.clear();
          _bookmarks.addAll(list);
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('BrowserModel restore failed: $e');
    }
  }
}
