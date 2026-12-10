// E.D. â€” Collider â€” Signed: Gemini 4 Argon (2026-10-27)
import 'package:material_ui/material_ui.dart' hide GlobalMaterialLocalizations;
import 'package:flutter/services.dart';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:shared_preferences/shared_preferences.dart';

import 'core/vision/vision_kit.dart' hide GlobalCupertinoLocalizations;
import 'core/api/collider_api.dart';
import 'features/music/music_widget.dart';
import 'core/audio/music_player.dart';
import 'models/model_def.dart';
import 'models/theme_def.dart';
import 'models/ticker_item.dart';
import 'features/ticker/widgets/consensus_row.dart';
import 'features/ticker/widgets/conversation_view.dart';
import 'features/ticker/widgets/ticker_panel.dart';
import 'features/ticker/widgets/message_zoom_overlay.dart';
import 'features/ticker/widgets/research_document.dart';
import 'features/ticker/widgets/local_history_pane.dart';
import 'features/prompt/floating_prompt.dart';
import 'features/nav/permanent_nav_bar.dart';
import 'features/nav/side_nav_rail.dart';
import 'features/nav/contextual_side_nav.dart';
import 'features/split_view/screens/synced_split_control_room.dart';
import 'features/apps/apps_popup_pane.dart';
import 'features/wallpaper/widgets/windowless_theme_scroller.dart';
import 'features/drawers/settings_drawer.dart';
import 'features/consensus/consensus_webview.dart';
import 'features/smartgen/memex_pane.dart';
import 'features/smartgen/smartgen_store.dart';
import 'features/market/screens/market_screen.dart';
import 'features/upgrade/screens/upgrade_screen.dart';
import 'features/files/screens/files_screen.dart';
import 'features/documents/documents_screen.dart';
import 'core/voice/voice.dart';
import 'features/browser/models/browser_tab.dart';
import 'features/browser/screens/in_app_browser_sheet.dart';
import 'features/theme/premium_theme_market_view.dart';
import 'features/theme/theme_living_media.dart';
import 'features/theme/theme_pack_store.dart';
import 'features/media/generations_pane.dart';
import 'core/media/theme_blur_cache.dart';
import 'core/media/theme_cloud.dart';
import 'features/drawers/history_pane.dart';
import 'core/media/theme_media_bundle.dart';
import 'core/drafts.dart';
import 'core/platform/open_url.dart';
import 'package:device_preview/device_preview.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:memex/l10n/app_localizations.dart';

Future<void> main() async {
  DevicePreview.enable();
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
    ),
  );
  ThemeCloud.instance.init();
  ThemeBlurCache.instance.prewarmThemes(WallpaperCatalog.freeThemes);
  ConsensusWebView.preload();
  SmartGenStore.instance.load();
  await AccountStore.load();
  await Drafts.load();
  runApp(const ColliderApp());
}

class ColliderApp extends StatelessWidget {
  const ColliderApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      title: 'Collider',
      debugShowCheckedModeBanner: false,
      scrollBehavior:
          const MaterialScrollBehavior().copyWith(scrollbars: false),
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF07080B),
        textTheme: ThemeData.dark()
            .textTheme
            .apply(fontFamily: VType.bodyFamily),
      ),
      builder: (context, child) => MaterialUiCompatibilityBridge(
          child: DefaultAssetBundle(
              bundle: ThemeMediaAssetBundle.instance, child: child!)),
      home: const ColliderHomeScreen(),
    );
  }
}

class ColliderHomeScreen extends StatefulWidget {
  const ColliderHomeScreen({super.key});

  @override
  State<ColliderHomeScreen> createState() => _ColliderHomeScreenState();
}

class _ColliderHomeScreenState extends State<ColliderHomeScreen> {
  WallpaperTheme _currentTheme = WallpaperCatalog.defaultTheme;
  WallpaperTheme _savedThemeBeforePreview = WallpaperCatalog.defaultTheme;

  /// Premium market: browsing a card switches [_currentTheme] to it so the live wallpaper
  /// plays that theme's video. While the theme is locked the backdrop renders ambient
  /// (dimmed/blurred/artifacted) â€” the tease (R31/R63). The store's preview pane shows the
  /// clean still. On close/cancel a locked peek is rolled back to [_savedThemeBeforePreview].

  final List<String> _selectedModelIds = [
    'free/gpt-5-nano',
    'free/gemini-3-6-flash-lite',
    'free/mistral-small',
    'pro/claude-3-7-sonnet',
    'image/flux-1-1-pro',
    'free/qwen-3-6-27b',
    'free/minimax-m3',
    'free/laguna-s-2-1',
    'pro/mistral-large',
  ];

  ModelCategory _activeCategory = ModelCategory.general;
  String _aspect = '9:16';
  int _count = 4;
  bool _mediaExpanded = false;
  int _mediaRefresh = 0;

  String? _activeDrawer;
  String? _activeOverlay;

  /// Overlays opened ON TOP of [_activeOverlay]. The top one is _activeOverlay;
  /// these stay mounted and visible behind it. Settings -> Upgrade used to
  /// replace Settings outright: it vanished and the only way back was to
  /// reopen it from the rail.
  final List<String> _overlayStack = [];

  /// Which list the History pane opens on: 'all', 'consensus', or 'm:<id>'.
  /// The agreement drawer opens it on 'consensus' so that corner button lands
  /// straight on the snapshot list.
  String _historyFocus = 'all';
  final Set<String> _mountedSurfaces = {};
  ModelDef? _localHistoryModel;
  TickerMessage? _zoomedMessage;
  ModelDef? _zoomedModelDef;

  /// The model whose conversation is open in the panel (one at a time).
  String? _focusModelId;
  /// Where the tape's bottom edge sits above the workspace's floor, measured.
  /// The panel is anchored there from the outside, so opening it neither pushes
  /// the composer down nor moves the plane.
  double _tapeBottomInset = 96;
  bool _restingQueued = false;
  final GlobalKey _tapeKey = GlobalKey();
  final GlobalKey _restingKey = GlobalKey();

  bool _isComposerSummoned = true;
  bool _isMobileSideNavOpen = false;
  String _currentPrompt = '';

  String _consensusRatio = 'Consensus';
  String _consensusSummary = '';
  bool _isConsensusGenerating = false;

  MessageMode _mode = MessageMode.standard;
  bool _incognito = false;
  bool _autosave = true;
  bool _busy = false;
  DateTime? _promptTime;
  final Map<String, JobState> _jobsById = {};
  String? _currentJobId;
  Offset? _musicPos;

  late List<TickerItem> _tickerItems;
  late List<ConversationHistorySession> _globalHistorySessions;
  late Map<String, List<ConversationHistorySession>> _localHistorySessions;
  late List<BrowserTab> _browserTabs;

  String _smartGenView = 'boards';
  int _smartGenNewCardTrigger = 0;
  String _smartGenBoardType = 'kanban';
  String _marketCategory = 'discover';
  String _themeSection = 'gallery';
  String _filesCategory = 'all';
  String _filesPlace = 'home';
  String? _docUrl;
  bool _voiceChat = false;
  String _voicePhase = '';
  bool _musicHeldForVoice = false;
  String? _docName;
  String _chatSection = 'history';

  /// The rail ornament shows on the resting canvas and durable work surfaces.
  bool get _railVisible {
    if (_localHistoryModel != null || _zoomedMessage != null || _browserOpen)
      return false;
    if (_focusModelId != null) return false;
    const surfaces = {
      null,
      'smartgen',
      'market',
      'themes',
      'premium',
      'history'
    };
    return surfaces.contains(_activeDrawer);
  }

  ActiveWorkSurface get _currentActiveSurface {
    if (_activeDrawer == 'smartgen') return ActiveWorkSurface.smartgen;
    if (_activeDrawer == 'market') return ActiveWorkSurface.market;
    if (_activeDrawer == 'themes' || _activeDrawer == 'premium')
      return ActiveWorkSurface.themes;
    if (_activeDrawer == 'files') return ActiveWorkSurface.files;
    if (_activeDrawer == 'splitview') return ActiveWorkSurface.splitview;
    return ActiveWorkSurface.chat;
  }

  @override
  void initState() {
    super.initState();
    ThemeBlurCache.instance.setActiveTheme(_currentTheme);
    if (Uri.base.queryParameters['drawer'] == 'premium' ||
        (Uri.base.queryParameters['drawer'] == 'market' &&
            Uri.base.queryParameters['sub'] == 'themes')) {
      _activeDrawer = 'premium';
      _mountedSurfaces.add('premium');
    } else if (Uri.base.queryParameters['drawer'] == 'music') {
      _activeDrawer = 'files';
      _filesPlace = 'music';
      _mountedSurfaces.add('files');
    } else if (Uri.base.queryParameters['drawer'] != null) {
      final d = Uri.base.queryParameters['drawer']!;
      if (const {'apps', 'settings', 'history', 'upgrade'}.contains(d)) {
        _activeOverlay = d;
      } else {
        _activeDrawer = d;
        _mountedSurfaces.add(d);
      }
    }
    if (Uri.base.queryParameters['composer'] == '1') _isComposerSummoned = true;
    if (Uri.base.queryParameters['rail'] == '1') _isMobileSideNavOpen = true;
    if (Uri.base.queryParameters['view'] != null)
      _smartGenView = Uri.base.queryParameters['view']!;
    _initializeTickerItems();
    _initializeHistorySessions();
    _initializeBrowserTabs();
    _boot();
    final qp = Uri.base.queryParameters;
    if (qp['zoom'] == '1' && _tickerItems.isNotEmpty) {
      _zoomedMessage = _tickerItems.first.conversation.last;
      _zoomedModelDef = _tickerItems.first.modelDef;
    }
    if (qp['local'] == '1' && _tickerItems.isNotEmpty) {
      _localHistoryModel = _tickerItems.first.modelDef;
    }
    if (qp['expand'] == '1') {
      if (_tickerItems.isNotEmpty)
        _focusModelId = _tickerItems.first.modelDef.id;
    }
    if (qp['browser'] == '1') {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _openBrowserForTab('user_default'));
    }
  }

  void _initializeTickerItems() {
    _tickerItems = [];
  }

  String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    if (d.inDays == 1) return 'Yesterday';
    return '${d.inDays}d ago';
  }

  static const _kThemeId = 'collider_theme_id_v1';
  static const _kSelectedModels = 'collider_selected_models_v1';
  static const _kActiveCat = 'collider_active_cat_v1';
  static const _kAutosave = 'collider_autosave_v1';

  Future<void> _persistState() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kThemeId, _currentTheme.id);
    await p.setStringList(_kSelectedModels, _selectedModelIds);
    await p.setString(_kActiveCat, _activeCategory.name);
    await p.setBool(_kAutosave, _autosave);
  }

  Future<void> _boot() async {
    final prefs = await SharedPreferences.getInstance();
    final savedThemeId = prefs.getString(_kThemeId);
    if (savedThemeId != null) {
      final found = WallpaperCatalog.allThemes
          .where((t) => t.id == savedThemeId)
          .firstOrNull;
      if (found != null && mounted) {
        setState(() {
          _currentTheme = found;
          _savedThemeBeforePreview = found;
        });
      }
    }
    final savedCat = prefs.getString(_kActiveCat);
    if (savedCat != null) {
      final cat =
          ModelCategory.values.where((c) => c.name == savedCat).firstOrNull;
      if (cat != null && mounted) setState(() => _activeCategory = cat);
    }
    final savedAutosave = prefs.getBool(_kAutosave);
    if (savedAutosave != null && mounted)
      setState(() => _autosave = savedAutosave);

    final ok = await ColliderApi.instance.loadRoster();
    if (!mounted || !ok) return;
    ColliderApi.instance.files();
    SmartGenStore.instance.syncAutonomousCards();
    final savedModels = prefs.getStringList(_kSelectedModels);
    final seen = <String>{};
    final live = <String>[
      for (final m in ModelRoster.allModels.where((m) => !m.isMedia))
        if (seen.add(m.desc)) m.id,
    ];
    setState(() {
      if (savedModels != null && savedModels.isNotEmpty) {
        _selectedModelIds
          ..clear()
          ..addAll(savedModels);
      } else {
        _selectedModelIds
          ..clear()
          ..addAll(live.take(5))
          ..addAll(ModelRoster.forCategory(ModelCategory.image)
              .take(1)
              .map((m) => m.id));
      }
    });
    await _reloadHistory(restoreLatest: true);
    final qp = Uri.base.queryParameters;
    if (qp['mode'] != null) {
      _mode = MessageMode.values
          .firstWhere((m) => m.wire == qp['mode'], orElse: () => MessageMode.standard);
    }
    if (qp['message'] != null && qp['message']!.trim().isNotEmpty)
      _onSendPrompt(qp['message']!);
    if (qp['music'] == '1') {
      _ensureMusicQueue();
    }
    if (_tickerItems.isNotEmpty) {
      setState(() {
        if (qp['expand'] == '1') _focusModelId = _tickerItems.first.modelDef.id;
        if (qp['local'] == '1')
          _localHistoryModel = _tickerItems.first.modelDef;
        if (qp['zoom'] == '1') {
          _zoomedMessage = _tickerItems.first.conversation.last;
          _zoomedModelDef = _tickerItems.first.modelDef;
        }
      });
    }
  }

  List<TickerMessage> _messagesFromResult(
      JobState j, String mid, ModelResult r) {
    if (r.messages.isNotEmpty) {
      final list = [
        for (var i = 0; i < r.messages.length; i++)
          TickerMessage(
            id: '${j.id}_${mid}_$i',
            sender:
                (r.messages[i]['role'] ?? 'user') == 'user' ? 'user' : 'model',
            text: r.messages[i]['content'] ?? '',
            timestamp: j.created.add(Duration(seconds: i)),
          ),
      ];
      if (r.text.isNotEmpty && list.last.sender == 'user') {
        list.add(TickerMessage(
          id: '${j.id}_live_$mid',
          sender: 'model',
          text: r.text,
          timestamp: j.created.add(Duration(seconds: list.length)),
        ));
      }
      return list;
    }
    return [
      TickerMessage(
          id: '${j.id}_u',
          sender: 'user',
          text: j.prompt,
          timestamp: j.created),
      if (r.text.isNotEmpty)
        TickerMessage(
            id: '${j.id}_$mid',
            sender: 'model',
            text: r.text,
            timestamp: j.created),
    ];
  }

  static bool _isTrivialPrompt(String p) {
    final t = p.trim().toLowerCase();
    return t.isEmpty ||
        t == 'ok then' ||
        t == 'hi' ||
        t == 'hello' ||
        t == 'test' ||
        t.contains('what model are you') ||
        t.contains('2+2');
  }

  Future<void> _reloadHistory(
      {bool restoreLatest = false, bool forceRefresh = false}) async {
    final hist = await ColliderApi.instance.history(forceRefresh: forceRefresh);
    if (!mounted) return;
    setState(() {
      for (final j in hist) {
        _jobsById[j.id] = j;
      }
      _globalHistorySessions = [
        for (final j in hist)
          if (!_isTrivialPrompt(j.prompt)) _sessionFromJob(j),
      ];
      final local = <String, List<ConversationHistorySession>>{};
      for (final j in hist) {
        if (_isTrivialPrompt(j.prompt)) continue;
        j.results.forEach((mid, r) {
          if (r.status != 'done') return;
          (local[mid] ??= []).add(ConversationHistorySession(
            id: '${j.id}_$mid',
            title: j.prompt,
            targetModelId: mid,
            relativeTime: _ago(j.created),
            timestamp: j.created,
            summary: r.line.isNotEmpty
                ? r.line
                : _firstSentence(r.essence.isNotEmpty ? r.essence : r.text),
            messages: _messagesFromResult(j, mid, r),
          ));
        });
      }
      _localHistorySessions = local;
      if (restoreLatest && hist.isNotEmpty && _tickerItems.isEmpty) {
        final meaningful =
            hist.where((j) => !_isTrivialPrompt(j.prompt)).firstOrNull;
        if (meaningful != null) _applyJob(meaningful, restored: true);
      }
    });
  }

  ConversationHistorySession _sessionFromJob(JobState j) {
    final firstEssence = j.results.values
        .map((r) => r.essence)
        .firstWhere((e) => e.isNotEmpty, orElse: () => '');
    final firstWithMsgs =
        j.results.entries.where((e) => e.value.messages.isNotEmpty).firstOrNull;
    return ConversationHistorySession(
      id: j.id,
      title: j.prompt,
      relativeTime: _ago(j.created),
      timestamp: j.created,
      summary: j.consensus.line.isNotEmpty
          ? j.consensus.line
          : (j.consensus.summary.isNotEmpty
              ? j.consensus.summary
              : firstEssence),
      modelIds: j.results.keys.toList(),
      messages: firstWithMsgs != null
          ? _messagesFromResult(j, firstWithMsgs.key, firstWithMsgs.value)
          : [
              TickerMessage(
                  id: '${j.id}_u',
                  sender: 'user',
                  text: j.prompt,
                  timestamp: j.created),
              if (j.consensus.summary.isNotEmpty)
                TickerMessage(
                    id: '${j.id}_c',
                    sender: 'model',
                    text: j.consensus.summary,
                    timestamp: j.created),
            ],
    );
  }

  void _applyJob(JobState j, {bool restored = false}) {
    _jobsById[j.id] = j;
    _currentJobId = j.id;
    _currentPrompt = j.prompt;
    _promptTime = j.created;
    final items = <TickerItem>[];
    j.results.forEach((mid, r) {
      final def = ModelRoster.byId(mid);
      if (def == null) return;
      final prev = _tickerItems.where((t) => t.modelDef.id == mid).toList();
      final waiting = r.status == 'pending';
      final serverConv = _messagesFromResult(j, mid, r);
      final usePrevConv = !restored &&
          prev.isNotEmpty &&
          prev.first.conversation.length > serverConv.length;
      final conv = usePrevConv
          ? [
              ...prev.first.conversation
                  .where((m) => !m.id.startsWith('${j.id}_draft_')),
              if (r.text.isNotEmpty &&
                  (prev.first.conversation.isEmpty ||
                      prev.first.conversation.last.sender == 'user'))
                TickerMessage(
                    id: '${j.id}_draft_$mid',
                    sender: 'model',
                    text: r.text,
                    timestamp: j.created),
            ]
          : serverConv;
      final summaryText = r.status == 'error'
          ? ''
          : (r.line.isNotEmpty
              ? r.line
              // A summary is one line: when the model gave no one-liner, the
              // essence's first sentence is the closest thing to it.
              : (r.essence.isNotEmpty
                  ? _firstSentence(r.essence)
                  : _firstSentence(r.text)));
      items.add(TickerItem(
        modelDef: def,
        relativeTime: restored ? _ago(j.created) : 'just now',
        summary: summaryText,
        isStreaming: waiting,
        isIsolated: prev.isNotEmpty && prev.first.isIsolated && !restored,
        conversation: conv,
      ));
    });
    _tickerItems = items;
    if (j.sources.isNotEmpty) {
      _browserTabs = [
        _browserTabs.first,
        for (var i = 0; i < j.sources.length; i++)
          BrowserTab(
            id: 'src_$i',
            title: '${j.sources[i]['title'] ?? ''}',
            url: '${j.sources[i]['url'] ?? ''}',
            isModelAssigned: true,
            modelName: 'Source ${i + 1}',
          ),
      ];
    }
    if (restored) {
      final answeredIds = j.results.entries
          .where((e) =>
              e.value.status == 'done' &&
              e.value.text.isNotEmpty &&
              ModelRoster.byId(e.key) != null)
          .map((e) => e.key)
          .toList();
      if (answeredIds.isNotEmpty) {
        final mediaIds = _selectedModelIds
            .where((id) => ModelRoster.byId(id)?.isMedia ?? false)
            .toList();
        _selectedModelIds
          ..clear()
          ..addAll(answeredIds)
          ..addAll(mediaIds);
      }
    }
    final c = j.consensus;
    _isConsensusGenerating = !j.done;
    _consensusRatio = c.score.isNotEmpty ? c.score : 'Consensus';
    _consensusSummary = c.line.isNotEmpty ? c.line : c.summary;
  }

  static String _firstSentence(String s) {
    // A table's divider row is never the sentence to show in a one-line preview.
    final lines =
        s.split('\n').map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
    final pick =
        lines.firstWhere((l) => !_tableRule.hasMatch(l), orElse: () => '');
    final cleaned = _plain(pick);
    if (cleaned.isEmpty) return '';
    return cleaned.split(RegExp(r'(?<=[.!?])\s+')).first.trim();
  }

  void _initializeHistorySessions() {
    _globalHistorySessions = [];
    _localHistorySessions = {};
  }

  void _initializeBrowserTabs() {
    _browserTabs = [
      BrowserTab(
          id: 'user_default',
          title: 'Search',
          url: 'https://www.google.com/?igu=1',
          isUserControlling: true),
    ];
  }

  static final _tableRule = RegExp(r'^\s*\|?\s*:?-{2,}:?\s*(\|\s*:?-{2,}:?\s*)*\|?\s*$');

  static String _plain(String s) {
    var t = s
        .replaceAll(RegExp(r'\*\*|__|`'), '')
        .replaceFirst(RegExp(r'^\s*(#+|\||[-*>])\s+'), '')
        .trim();
    // Table scaffolding is structure, not words: render a row as its cells.
    if (t.contains('|')) {
      t = t.replaceFirst(RegExp(r'^\|'), '').replaceFirst(RegExp(r'\|$'), '');
      t = t.split('|').map((c) => c.trim()).where((c) => c.isNotEmpty).join(' · ');
    }
    return t
        .replaceAll(RegExp(r'\[(\d+(?:\s*[,–-]\s*\d+)*)\]'), '')
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  static const _kLightweightOverlays = {
    'apps',
    'settings',
    'history',
    'upgrade',
    'skills'
  };

  void _closeAllPanes() {
    _activeDrawer = null;
    _activeOverlay = null;
    _overlayStack.clear();
    _browserOpen = false;
    _localHistoryModel = null;
    _zoomedMessage = null;
    _zoomedModelDef = null;
    _focusModelId = null;
    _isMobileSideNavOpen = false;
  }

  /// Opens overlay [name] ON TOP of the one already open, keeping it mounted
  /// behind.
  void _pushOverlay(String name) {
    setState(() {
      final cur = _activeOverlay;
      if (cur != null && cur != name) _overlayStack.add(cur);
      _activeOverlay = name;
    });
  }

  /// Opens the History pane on [focus]: everything, the agreement snapshots, or
  /// one model's conversations. Each open mounts a fresh pane, so the focus it
  /// is given is the focus it shows.
  void _openHistory({String focus = 'all'}) {
    setState(() => _historyFocus = focus);
    _pushOverlay('history');
  }

  /// Closes the top overlay and restores the one underneath it.
  void _popOverlay() {
    setState(() {
      _activeOverlay =
          _overlayStack.isEmpty ? null : _overlayStack.removeLast();
    });
  }

  /// A rail action REPLACES whatever overlay is open (it is a navigation, not
  /// a step deeper), so it clears the stack. Opening one overlay from inside
  /// another uses [_pushOverlay] instead.
  void _toggleOverlayFromRail(String name) {
    setState(() {
      _activeOverlay = (_activeOverlay == name) ? null : name;
      _overlayStack.clear();
    });
  }

  /// Builds overlay [name]. Kept in one place so the overlay underneath the
  /// top one is built exactly like the top one. Returns an empty box for a
  /// name with no overlay, never null, so the Stack children stay
  /// [Widget]-typed.
  Widget _overlayPane(String name) => switch (name) {
        'history' => Positioned.fill(
            child: HistoryPane(
              sessions: _globalHistorySessions,
              localSessions: _localHistorySessions,
              jobs: _jobsById.values.toList(),
              initialFocus: _historyFocus,
              job: (id) => _jobsById[id],
              onLoad: (sess) => _loadAndExpandSession(sess),
              onOpenConsensusJob: (j) {
                _popOverlay();
                setState(() => _applyJob(j, restored: true));
                _requestSwitchSurface('consensus');
              },
              onClose: _popOverlay,
              onUpdated: () => _reloadHistory(forceRefresh: true),
            ),
          ),
        'settings' => Positioned.fill(
            child: SettingsDrawer(
              onClose: _popOverlay,
              incognito: _incognito,
              autosave: _autosave,
              onIncognito: (v) {
                setState(() => _incognito = v);
                _persistState();
              },
              onAutosave: (v) {
                setState(() => _autosave = v);
                _persistState();
              },
              onOpenPurchased: () {
                _filesPlace = 'purchased';
                _requestSwitchSurface('files');
              },
              // Opens ON TOP of Settings, which stays mounted behind it.
              onOpenUpgrade: () => _pushOverlay('upgrade'),
            ),
          ),
        'upgrade' => Positioned.fill(
            child: UpgradeScreen(onClose: _popOverlay),
          ),
        'apps' => Positioned.fill(
            child: AppsPopupPane(
              onClose: _popOverlay,
              themeArt: _currentTheme.assetPath,
              onOpenSmartGen: () => _requestSwitchSurface('smartgen'),
              onOpenDiscoverMarket: () => _requestSwitchSurface('market'),
              onOpenThemeGallery: () => _requestSwitchSurface('themes'),
              onOpenPremiumMarketplace: () => _requestSwitchSurface('premium'),
              onOpenFiles: () => _openDrawer('files'),
              onOpenDocuments: () => _openDocument(),
              onOpenMusicPlayer: _openMusic,
              onOpenBrowser: () => _openBrowserForTab('user_default'),
              onOpenSplitView: () => _requestSwitchSurface('splitview'),
            ),
          ),
        _ => const SizedBox.shrink(),
      };

  void _requestSwitchSurface(String? targetDrawer) {
    _proceedSwitchSurface(targetDrawer);
  }

  void _proceedSwitchSurface(String? targetDrawer) {
    if (targetDrawer != null && _kLightweightOverlays.contains(targetDrawer)) {
      _toggleOverlayFromRail(targetDrawer);
      return;
    }
    setState(() {
      // Committed wallpaper is never mutated by browsing, so nothing to revert here.
      _closeAllPanes();
      _activeDrawer = targetDrawer;
      if (targetDrawer != null) _mountedSurfaces.add(targetDrawer);
      _isComposerSummoned = (targetDrawer == null);
      if (targetDrawer == 'themes' || targetDrawer == 'premium') {
        _savedThemeBeforePreview = _currentTheme;
      }
    });
  }

  void _openDrawer(String drawer) {
    if (_kLightweightOverlays.contains(drawer)) {
      // From the rail, History always starts on everything; only the agreement
      // drawer's own HISTORY button asks for the snapshot list.
      if (drawer == 'history') _historyFocus = 'all';
      _toggleOverlayFromRail(drawer);
      return;
    }
    if (drawer == 'files') _filesPlace = 'home';
    _requestSwitchSurface(drawer);
  }

  void _openDocument([String? url, String? name]) {
    _docUrl = url;
    _docName = name;
    _requestSwitchSurface('documents');
  }

  void _setVoiceChat(bool on) {
    setState(() {
      _voiceChat = on;
      _voicePhase = '';
    });
    final music = MusicPlayer.instance;
    if (on) {
      _musicHeldForVoice = music.playing;
      if (music.playing) music.toggle();
      _voiceTurn();
    } else {
      Voice.instance.cancelListening();
      Voice.instance.stopSpeaking();
      if (_musicHeldForVoice && !music.playing) music.toggle();
      _musicHeldForVoice = false;
    }
  }

  Future<void> _voiceTurn() async {
    if (!_voiceChat || _voicePhase.isNotEmpty || _busy) return;
    setState(() => _voicePhase = 'listening');
    final said = await Voice.instance.listen();
    if (!mounted || !_voiceChat) return;
    if (said == null) {
      setState(() => _voicePhase = '');
      return;
    }
    setState(() => _voicePhase = 'thinking');
    await _onSendPrompt(said);
    if (!mounted || !_voiceChat) return;
    final j = _currentJobId == null ? null : _jobsById[_currentJobId];
    final answer = (j?.consensus.summary.isNotEmpty ?? false)
        ? j!.consensus.summary
        : _consensusSummary;
    if (answer.isNotEmpty) {
      setState(() => _voicePhase = 'speaking');
      await Voice.instance.speak(answer);
    }
    if (!mounted || !_voiceChat) return;
    setState(() => _voicePhase = '');
    _voiceTurn();
  }

  void _onMic() {
    switch (_voicePhase) {
      case 'listening':
        Voice.instance.finishListening();
      case 'speaking':
        Voice.instance.stopSpeaking();
      case '':
        _voiceTurn();
    }
  }

  void _ensureMusicQueue() {
    final p = MusicPlayer.instance;
    if (p.queue.isNotEmpty) return;
    WallpaperTheme target = _currentTheme;
    if (target.tracks.isEmpty) {
      final withTracks = ThemeCloud.instance.themes
          .where((t) => t.tracks.isNotEmpty)
          .firstOrNull;
      if (withTracks != null) target = withTracks;
    }
    final songs = MusicPlayer.forTheme(target);
    if (songs.isNotEmpty) {
      setState(() {
        p
          ..queue = songs
          ..queueId = target.id
          ..index = 0;
      });
    }
  }

  /// Opens the Music Player: queues ambient tracks for the top MusicWidget bar AND opens Files > Music.
  void _openMusic() {
    _ensureMusicQueue();
    _filesPlace = 'music';
    _requestSwitchSurface('files');
  }

  void _openHomeComposer() {
    setState(() {
      _closeAllPanes();
      _focusModelId = null;
      _isComposerSummoned = true;
    });
  }

  void _toggleComposer() {
    setState(() {
      _closeAllPanes();
      _focusModelId = null;
      _isComposerSummoned = !_isComposerSummoned;
    });
  }

  void _newConversation() {
    setState(() {
      _closeAllPanes();
      _focusModelId = null;
      _currentJobId = null;
      _currentPrompt = '';
      _tickerItems = [];
      _consensusRatio = 'Consensus';
      _consensusSummary = '';
      _isConsensusGenerating = false;
      _isComposerSummoned = true;
    });
  }

  /// Opens one model's conversation in the focused card, or closes it if it is already open.
  void _focusModel(String id) {
    setState(() {
      _focusModelId = _focusModelId == id ? null : id;
    });
  }

  String _conversationText(TickerItem it) => [
        for (final m in it.conversation)
          '${m.sender == 'user' ? 'You' : it.modelDef.label}:\n${m.text}',
      ].join('\n\n');

  Future<void> _sendText(String text) async {
    if (!await shareText(text))
      await Clipboard.setData(ClipboardData(text: text));
  }

  /// Says what happened when an action could not complete. Silence reads as a
  /// broken button; a model without a response says so.
  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
      backgroundColor: VColors.glassDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VRadius.full)),
      margin: EdgeInsets.fromLTRB(
          MediaQuery.sizeOf(context).width * 0.26, 0, MediaQuery.sizeOf(context).width * 0.26, 96),
      elevation: 0,
      content: Text(text, textAlign: TextAlign.center, style: VType.callout()),
    ));
  }

  Future<void> _openTextAsDocument(
      String title, String text, String model) async {
    final words = text
        .replaceAll(RegExp(r'[#*_`>\[\]\n]'), ' ')
        .trim()
        .split(RegExp(r'\s+'))
        .take(6)
        .join(' ');
    final name = await ColliderApi.instance
        .saveGenerated('$title - $words.md', text, model: model);
    if (name == null || !mounted) return;
    final all = await ColliderApi.instance.files(forceRefresh: true);
    final f = (all['generated'] ?? const <ColliderFile>[])
        .where((f) => f.name == name)
        .firstOrNull;
    if (f == null || !mounted) return;
    setState(() {
      _zoomedMessage = null;
      _focusModelId = null;
    });
    _openDocument(f.url, f.name);
  }

  Future<void> _onSendInlineReply(String modelId, String text,
      [List<String> files = const []]) async {
    final idx = _tickerItems.indexWhere((it) => it.modelDef.id == modelId);
    if (text.trim().isEmpty && files.isEmpty) return;
    if (idx == -1) {
      _toast('${ModelRoster.byId(modelId)?.label ?? 'That model'} is no longer in the ticker.');
      return;
    }
    final now = DateTime.now();
    final activeJobId = _currentJobId;
    setState(() {
      final cur = _tickerItems[idx];
      _tickerItems[idx] = cur.copyWith(
        isIsolated: true,
        isStreaming: true,
        failed: false,
        conversation: [
          ...cur.conversation,
          TickerMessage(
              id: 'u${now.microsecondsSinceEpoch}',
              sender: 'user',
              text: text,
              timestamp: now)
        ],
      );
    });
    final conv = _tickerItems[idx].conversation;
    final draftId = 'm${now.microsecondsSinceEpoch}';
    try {
      await for (final d in ColliderApi.instance.replyStream(
        model: modelId,
        mode: _mode,
        attachments: files,
        jobId: activeJobId,
        messages: [
          for (final m in conv)
            {
              'role': m.sender == 'user' ? 'user' : 'assistant',
              'content': m.text
            }
        ],
      )) {
        if (!mounted) return;
        setState(() {
          final i = _tickerItems.indexWhere((it) => it.modelDef.id == modelId);
          if (i == -1) return;
          final cur = _tickerItems[i];
          _tickerItems[i] = cur.copyWith(
            isStreaming: !d.done,
            failed: false,
            relativeTime: d.done ? 'just now' : cur.relativeTime,
            summary: d.done && d.line.isNotEmpty ? d.line : cur.summary,
            conversation: [
              for (final m in cur.conversation)
                if (m.id != draftId) m,
              if (d.text.isNotEmpty)
                TickerMessage(
                    id: draftId,
                    sender: 'model',
                    text: d.text,
                    timestamp: DateTime.now()),
            ],
          );
          if (d.done &&
              activeJobId != null &&
              _jobsById.containsKey(activeJobId)) {
            final oldJob = _jobsById[activeJobId]!;
            final oldRes = oldJob.results[modelId];
            if (oldRes != null) {
              final updatedResults =
                  Map<String, ModelResult>.from(oldJob.results);
              updatedResults[modelId] = ModelResult(
                'done',
                d.text,
                d.line.isNotEmpty ? d.line : oldRes.essence,
                null,
                d.line.isNotEmpty ? d.line : oldRes.line,
                d.messages.isNotEmpty
                    ? d.messages
                    : [
                        for (final m in _tickerItems[i].conversation)
                          {
                            'role': m.sender == 'user' ? 'user' : 'assistant',
                            'content': m.text
                          }
                      ],
              );
              _jobsById[activeJobId] = JobState(
                oldJob.id,
                oldJob.prompt,
                oldJob.mode,
                oldJob.stage,
                oldJob.done,
                updatedResults,
                oldJob.consensus,
                oldJob.sources,
                oldJob.created,
              );
            }
          }
        });
        if (d.done) {
          ColliderApi.instance.cachedHistory = null;
          await _reloadHistory(forceRefresh: true);
        }
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        final i = _tickerItems.indexWhere((it) => it.modelDef.id == modelId);
        if (i != -1) {
          _tickerItems[i] = _tickerItems[i].copyWith(
            isStreaming: false,
            failed: true,
            summary: '',
          );
        }
      });
      // A refused turn keeps the words, so the reader can try again or switch model.
      final draft = Drafts.text('reply:$modelId');
      if (draft.text.trim().isEmpty) draft.text = text;
      _toast('No response from ${ModelRoster.byId(modelId)?.label ?? 'that model'}. Try again.');
    }
  }

  Future<void> _onSendImage(String prompt,
      [List<String> files = const []]) async {
    var models = _selectedModelIds
        .where((id) =>
            ModelRoster.byId(id)?.categories.contains(ModelCategory.image) ??
            false)
        .toList();
    if (models.isEmpty)
      models = ModelRoster.forCategory(ModelCategory.image)
          .take(1)
          .map((m) => m.id)
          .toList();
    if (models.isEmpty) return;
    final refs = [for (final f in files) f.contains('/') ? f : 'uploaded/$f'];
    setState(() => _isComposerSummoned = false);
    for (final m in models) {
      await ColliderApi.instance.make(prompt, 'image',
          model: m, references: refs, aspect: _aspect, count: _count);
    }
    if (mounted) setState(() => _mediaRefresh++);
  }

  void _toImageChat({String? text, String? reference}) {
    _requestSwitchSurface(null);
    setState(() {
      _activeCategory = ModelCategory.image;
      _isComposerSummoned = reference != null;
    });
    if (reference != null) {
      FloatingPrompt.attach.value = (file: reference, draft: 'composer');
    }
    if (text != null) _onSendImage(text);
  }

  Future<void> _onSendPrompt(String prompt,
      [List<String> files = const []]) async {
    if (_activeCategory == ModelCategory.image)
      return _onSendImage(prompt, files);
    final models = _selectedModelIds.where((id) {
      final d = ModelRoster.byId(id);
      return d != null && !d.isMedia;
    }).toList();
    if (models.isEmpty) return;
    final now = DateTime.now();
    final continuingSessionId =
        (_tickerItems.isNotEmpty && _currentJobId != null)
            ? _currentJobId
            : null;
    final prevConvByModel = <String, List<TickerMessage>>{
      for (final t in _tickerItems)
        t.modelDef.id: List<TickerMessage>.from(t.conversation),
    };
    setState(() {
      _busy = true;
      _isComposerSummoned = _voiceChat;
      _closeAllPanes();
      _currentPrompt = prompt;
      _promptTime = now;
      _isConsensusGenerating = true;
      _consensusRatio = 'Consensus';
      _consensusSummary = '';
      _tickerItems = [
        for (final id in models)
          TickerItem(
            modelDef: ModelRoster.byId(id)!,
            relativeTime: '',
            summary: '',
            isStreaming: true,
            conversation: [
              if (continuingSessionId != null &&
                  prevConvByModel.containsKey(id))
                ...prevConvByModel[id]!,
              TickerMessage(
                  id: 'u_${now.microsecondsSinceEpoch}_$id',
                  sender: 'user',
                  text: prompt,
                  timestamp: now),
            ],
          ),
      ];
    });
    try {
      final id = await ColliderApi.instance.sendMessage(
        prompt: prompt,
        models: models,
        mode: _mode,
        autosave: _autosave,
        incognito: _incognito,
        attachments: files,
        sessionId: continuingSessionId,
      );
      await for (final j in ColliderApi.instance.watch(id)) {
        if (!mounted) return;
        setState(() => _applyJob(j));
      }
      ColliderApi.instance.cachedHistory = null;
      await _reloadHistory(forceRefresh: true);
      SmartGenStore.instance.syncAutonomousCards();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isConsensusGenerating = false;
        _consensusSummary = '';
        _tickerItems = [
          for (final t in _tickerItems)
            t.copyWith(isStreaming: false, failed: true, summary: '')
        ];
      });
      _toast('No response from the selected models. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _loadAndExpandSession(ConversationHistorySession session) {
    final jobId = session.id.split('_').first;
    if (_jobsById.containsKey(jobId)) {
      setState(() {
        _closeAllPanes();
        _tickerItems = [];
        _applyJob(_jobsById[jobId]!, restored: true);
        _focusModelId = null;
        final targetId = session.targetModelId ??
            (_tickerItems.isNotEmpty ? _tickerItems.first.modelDef.id : null);
        if (targetId != null) {
          final targetDef = ModelRoster.byId(targetId);
          if (targetDef != null &&
              !targetDef.categories.contains(_activeCategory) &&
              targetDef.categories.isNotEmpty) {
            _activeCategory = targetDef.categories.first;
          }
          _focusModelId = targetId;
        }
      });
      return;
    }
    setState(() {
      _activeDrawer = null;
      _localHistoryModel = null;
      _zoomedMessage = null;
      _isMobileSideNavOpen = false;

      final targetId = session.targetModelId ??
          (session.modelIds.isNotEmpty
              ? session.modelIds.first
              : (_selectedModelIds.isNotEmpty ? _selectedModelIds.first : null));
      if (targetId != null) {
        if (!_selectedModelIds.contains(targetId)) {
          _selectedModelIds.insert(0, targetId);
        }

        final targetDef = ModelRoster.byId(targetId);
        if (targetDef != null &&
            !targetDef.categories.contains(_activeCategory) &&
            targetDef.categories.isNotEmpty) {
          _activeCategory = targetDef.categories.first;
        }

        final idx = _tickerItems.indexWhere((it) => it.modelDef.id == targetId);
        if (idx != -1) {
          _tickerItems[idx] = _tickerItems[idx].copyWith(
            conversation: session.messages,
            summary: session.summary,
            relativeTime: session.relativeTime,
          );
        }

        _focusModelId = targetId;
      } else {
        _focusModelId = null;
      }
    });
  }

  bool _browserOpen = false;
  bool _browserEverOpened = false;
  String _browserInitialTabId = 'user_default';

  List<Map<String, dynamic>> get _currentSources =>
      _jobsById[_currentJobId]?.sources ?? const [];

  void _openBrowserForTab(String tabId) {
    setState(() {
      _activeOverlay = null;
      _overlayStack.clear();
      _browserInitialTabId = tabId;
      _browserEverOpened = true;
      _browserOpen = true;
    });
  }

  bool _locked(WallpaperTheme t) =>
      ThemePackStore.instance.priceFor(t) != null &&
      !ThemePackStore.instance.isUnlocked(t.id);

  Widget _buildSideNav({required bool isMobile}) {
    final surface = _currentActiveSurface;
    final String? railKey = switch (surface) {
      ActiveWorkSurface.chat => _activeOverlay == 'history'
          ? 'history'
          : (_isMobileSideNavOpen ? _chatSection : null),
      ActiveWorkSurface.smartgen => _smartGenView,
      ActiveWorkSurface.market => _marketCategory,
      ActiveWorkSurface.themes =>
        _activeDrawer == 'premium' ? 'premium' : 'gallery',
      ActiveWorkSurface.browser => null,
      ActiveWorkSurface.files => _filesCategory,
      ActiveWorkSurface.splitview => 'splits',
    };

    void togglePanel(void Function() apply, bool same) {
      setState(() {
        apply();
        _isMobileSideNavOpen = same ? !_isMobileSideNavOpen : true;
      });
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SideNavRail(
          surface: surface,
          activeKey: railKey,
          compact: isMobile,
          onSelect: (key) {
            switch (surface) {
              case ActiveWorkSurface.chat:
                if (key == 'new') {
                  _newConversation();
                } else if (key == 'history') {
                  _openDrawer('history');
                } else {
                  togglePanel(() => _chatSection = key, key == _chatSection);
                }
              case ActiveWorkSurface.smartgen:
                setState(() {
                  _isMobileSideNavOpen = false;
                  if (key == 'new') {
                    _smartGenNewCardTrigger++;
                  } else {
                    _smartGenView = key;
                  }
                });
              case ActiveWorkSurface.market:
                setState(() {
                  _isMobileSideNavOpen = false;
                  _marketCategory = key;
                });
              case ActiveWorkSurface.themes:
                setState(() {
                  _isMobileSideNavOpen = false;
                  _themeSection = key;
                  _activeDrawer = key == 'gallery' ? 'themes' : key;
                });
              case ActiveWorkSurface.browser:
                break;
              case ActiveWorkSurface.files:
                setState(() {
                  _isMobileSideNavOpen = false;
                  _filesCategory = key;
                });
              case ActiveWorkSurface.splitview:
                setState(() {
                  _isMobileSideNavOpen = false;
                });
            }
          },
        ),
        if (_isMobileSideNavOpen &&
            (surface == ActiveWorkSurface.chat ||
                surface == ActiveWorkSurface.market)) ...[
          const SizedBox(width: 10),
          ContextualSideNav(
            activeSurface: _currentActiveSurface,
            activeCategory: _activeCategory,
            selectedModelIds: _selectedModelIds,
            localHistory: _localHistorySessions,
            globalHistory: _globalHistorySessions,
            expandedModelId: _focusModelId,
            chatSection: _chatSection,
            onClose: () => setState(() => _isMobileSideNavOpen = false),
            onSelectCategory: (cat) => setState(() => _activeCategory = cat),
            onToggleModel: (modelId) => _toggleModel(modelId),
            onSelectSession: (sess) => _loadAndExpandSession(sess),
            onNewConversation: _newConversation,
            activeSmartGenView: _smartGenView,
            activeSmartGenBoardType: _smartGenBoardType,
            onSelectSmartGenView: (v) => setState(() => _smartGenView = v),
            onSelectSmartGenBoardType: (b) =>
                setState(() => _smartGenBoardType = b),
            activeMarketCategory: _marketCategory,
            onSelectMarketCategory: (c) => setState(() => _marketCategory = c),
            activeThemeSection: _themeSection,
            onSelectThemeSection: (s) {
              setState(() {
                _themeSection = s;
                if (s == 'gallery') {
                  _activeDrawer = 'themes';
                } else if (s == 'premium') {
                  _activeDrawer = 'premium';
                }
              });
            },
            browserTabs: _browserTabs,
            activeBrowserTabId: 'user_default',
            onCloseBrowserTab: (id) =>
                setState(() => _browserTabs.removeWhere((t) => t.id == id)),
            activeFilesCategory: _filesCategory,
            onSelectFilesCategory: (c) => setState(() => _filesCategory = c),
            onRequestSwitchSurface: (surface) {
              final target = switch (surface) {
                ActiveWorkSurface.chat => null,
                ActiveWorkSurface.smartgen => 'smartgen',
                ActiveWorkSurface.market => 'market',
                ActiveWorkSurface.themes => 'themes',
                ActiveWorkSurface.browser => null,
                ActiveWorkSurface.files => 'files',
                ActiveWorkSurface.splitview => 'splitview',
              };
              _requestSwitchSurface(target);
            },
            onPaneInteraction: () {},
          ),
        ],
      ],
    );
  }

  /// Selects a model, or removes it (nine at most). Zero selected is allowed and
  /// shows guidance instead of forcing a fallback pick.
  void _toggleModel(String id) {
    setState(() {
      if (_selectedModelIds.contains(id)) {
        _selectedModelIds.remove(id);
        if (_focusModelId == id) _focusModelId = null;
      } else if (_selectedModelIds.length < 9) {
        _selectedModelIds.add(id);
      }
    });
    _persistState();
  }

  static String _categoryLabel(ModelCategory c) => switch (c) {
        ModelCategory.general => 'General',
        ModelCategory.image => 'Image',
        ModelCategory.video => 'Video',
        ModelCategory.audio => 'Music',
        ModelCategory.coding => 'Coding',
      };

  void _cycleCategory(int delta) {
    final cats =
        ModelCategory.values.where((c) => c != ModelCategory.coding).toList();
    final idx = cats.indexOf(_activeCategory);
    final next =
        cats[((idx < 0 ? 0 : idx) + delta + cats.length) % cats.length];
    setState(() {
      _activeCategory = next;
      _focusModelId = null;
    });
    _persistState();
  }

  /// Measures where the tape's bottom edge sits, in the resting plane's own
  /// coordinates, so the panel can be drawn above it without ever entering the
  /// tape's layout. Anything below the tape (a taller composer, the media row) is
  /// accounted for on the next frame.
  void _measureResting() {
    if (_restingQueued) return;
    _restingQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _restingQueued = false;
      if (!mounted) return;
      final tape = _tapeKey.currentContext?.findRenderObject() as RenderBox?;
      final stack = _restingKey.currentContext?.findRenderObject() as RenderBox?;
      if (tape == null || stack == null || !tape.hasSize || !stack.hasSize) return;
      final bottom = stack.size.height -
          tape.localToGlobal(Offset(0, tape.size.height), ancestor: stack).dy;
      if ((bottom - _tapeBottomInset).abs() < 0.5) return;
      setState(() => _tapeBottomInset = bottom);
    });
  }

  @override
  Widget build(BuildContext context) {
    TickerItem rowFor(ModelDef d) =>
        _tickerItems.where((t) => t.modelDef.id == d.id).firstOrNull ??
        TickerItem(
            modelDef: d,
            relativeTime: '',
            summary: d.desc,
            conversation: const []);
    final roster = ModelRoster.forCategory(_activeCategory);
    var activePills = [
      for (final id in _selectedModelIds)
        if (roster.where((m) => m.id == id).firstOrNull case final d?)
          rowFor(d),
    ];

    final media = _activeCategory == ModelCategory.image;
    final isMobile = MediaQuery.of(context).size.width < 768;
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    final openId = _focusModelId;
    final TickerItem? openItem =
        activePills.where((p) => p.modelDef.id == openId).firstOrNull;
    final railVisible = _railVisible;

    // The tape hugs its content and never sprawls: at most 60% of the window, at
    // most 460 (520 for media), and always clear of the edges. A fixed pixel cap
    // alone lets the cluster go edge-to-edge on narrow windows, which is exactly
    // what a floating surface must not do.
    final widthCap = (screenWidth * 0.60).clamp(280.0, media ? 520.0 : 460.0);
    final windowMaxWidth =
        isMobile ? widthCap.clamp(280.0, screenWidth - 40.0) : widthCap;
    // Mobile half-width law (2026-11-09): the tape covers half the scene, never
    // edge to edge on a phone.
    final double tapeWidth =
        isMobile ? (screenWidth * 0.52).clamp(180.0, 300.0) : windowMaxWidth;

    // ---- the panel's two shapes -------------------------------------------
    // Closed, the panel is exactly the slot the tape reserves. Open, the
    // conveyor gives up half its width and one model's conversation draws out
    // beside it under the same glass. Both are measured from the tape's own left
    // edge, so the summaries sit on the same vertical line at rest and while the
    // pane is out.
    final double planeWidth = screenWidth - 24;
    final double restingWidth = isMobile && !media ? tapeWidth : windowMaxWidth;
    final List<ModelDef> availableModels = [
      for (final m in roster)
        if (!activePills.any((p) => p.modelDef.id == m.id)) m,
    ];
    final double restingPanelHeight = TickerPanel.restingHeightOf(
      selected: activePills.length,
      available: availableModels.length,
    );
    final double openRail =
        isMobile ? 96.0 : (restingWidth * 0.5).clamp(200.0, 260.0);
    final double openConv = isMobile
        ? math.max(160.0, planeWidth - openRail - 1)
        : (restingWidth * 0.98).clamp(340.0, 460.0);
    final double openWidth = math.min(openRail + 1 + openConv, planeWidth);
    final double restingLeft = math.max(0.0, (planeWidth - restingWidth) / 2);
    // A phone cannot halve a 200px tape and keep a readable column, so the open
    // panel takes the whole width and slides its left edge out to the plane's.
    final double openLeft =
        planeWidth - openWidth < restingLeft - 1 ? 0.0 : restingLeft;
    final double openHeight = (screenHeight * 0.68).clamp(340.0, 600.0);

    // One conversation, built when the panel asks for it. It carries the same
    // composer as the resting plane — every mode, attachments, Private, voice —
    // with its own draft, so replying to one model never touches another's words.
    Widget conversationFor(TickerItem item) => ConversationView(
          key: ValueKey('conv-${item.modelDef.id}'),
          item: item,
          fill: true,
          mode: _mode,
          incognito: _incognito,
          onMode: (m) => setState(() => _mode = m),
          onIncognito: (v) {
            setState(() => _incognito = v);
            _persistState();
          },
          voice: _voiceChat ? _voicePhase : null,
          onVoiceChat: _setVoiceChat,
          onMic: _onMic,
          onClose: () => setState(() => _focusModelId = null),
          onSendReply: (reply, files) =>
              _onSendInlineReply(item.modelDef.id, reply, files),
          onOpenBrowser: () => _openBrowserForTab(
              _browserTabs.length > 1 ? _browserTabs[1].id : 'user_default'),
          onTapMessage: (msg) => setState(() {
            _zoomedMessage = msg;
            _zoomedModelDef = item.modelDef;
          }),
          onOpenLocalHistory: () =>
              setState(() => _localHistoryModel = item.modelDef),
          onSend: () => _sendText(_conversationText(item)),
          onOpen: () => _openTextAsDocument(
              item.modelDef.label, _conversationText(item), item.modelDef.label),
        );

    // The category is two things: a display and a selection. A label. Tap cycles;
    // swipe still works. No chevrons, no dots, no chrome around a name.
    final Widget categoryHeader = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _cycleCategory(1),
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 90) _cycleCategory(v < 0 ? 1 : -1);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 2, 8, 4),
        child: Center(
          child: Text(
            _categoryLabel(_activeCategory),
            style: VType.metaCaption(
                color: VColors.textTertiary, weight: FontWeight.w600)
                .copyWith(fontSize: 9.5),
          ),
        ),
      ),
    );

    // The consensus sits where the prompt used to float: the models' agreement
    // comes before anything else. A "Consensus" label names the block; when the
    // server hasn't reported a ratio, the answered tabs count toward it locally.
    final int consensusTotal = activePills.length;
    final int consensusAnswered = [
      for (final t in activePills)
        if (t.summary.trim().isNotEmpty && t.summary.trim() != t.modelDef.desc) t,
    ].length;
    final bool serverRatio =
        RegExp(r'^\d+\s*/\s*\d+$').hasMatch(_consensusRatio.replaceAll('Consensus', '').trim());
    final String consensusRatioText = serverRatio
        ? _consensusRatio
        : 'Consensus $consensusAnswered/$consensusTotal';
    final List<String> excludedModels = [
      for (final t in activePills)
        if (!t.isStreaming &&
            (t.failed ||
                t.summary.trim().isEmpty ||
                t.summary.trim() == t.modelDef.desc))
          t.modelDef.label,
    ];
    final String? consensusExclusionNote = excludedModels.isEmpty
        ? null
        : 'No response: ${excludedModels.join(', ')}';
    final bool consensusVisible = _tickerItems.isNotEmpty &&
        !media &&
        (_isConsensusGenerating ||
            consensusAnswered > 0 ||
            _consensusSummary.trim().isNotEmpty ||
            serverRatio ||
            excludedModels.isNotEmpty);
    final String consensusSummaryText = _consensusSummary.trim().isNotEmpty
        ? _consensusSummary
        : consensusTotal == 1 && consensusAnswered == 1
            ? activePills.first.summary.trim()
            : '';
    final Widget consensusBlock = !consensusVisible
        ? const SizedBox.shrink()
        : ConstrainedBox(
            constraints: BoxConstraints(maxWidth: windowMaxWidth),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 14, bottom: 4),
                  child: Text('Consensus',
                      style: VType.headline(
                          color: VColors.textPrimary, weight: FontWeight.w600)
                          .copyWith(fontSize: 11.5)),
                ),
                ConsensusRow(
                  agreementRatio: consensusRatioText,
                  summary: consensusSummaryText,
                  isGenerating: _isConsensusGenerating,
                  exclusionNote: consensusExclusionNote,
                  onTap: () => setState(() => _activeDrawer = 'consensus'),
                ),
              ],
            ),
          );

    // Pinned user prompt floating above the ticker window as the reference point for all responses.
    final Widget pinnedPrompt = _currentPrompt.trim().isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: VPress(
              onTap: () => setState(() {
                if (_promptTime != null) {
                  _zoomedMessage = TickerMessage(
                    id: 'prompt_ref',
                    sender: 'user',
                    text: _currentPrompt,
                    timestamp: _promptTime!,
                  );
                  _zoomedModelDef = activePills.isNotEmpty
                      ? activePills.first.modelDef
                      : ModelRoster.allModels.first;
                } else {
                  _isComposerSummoned = true;
                }
              }),
              child: VGlass(
                material: VMaterial.prompt,
                radius: VRadius.full,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: VColors.accentBlue,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _currentPrompt,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: VType.callout(
                            color: VColors.textPrimary,
                            weight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

    // The media tape keeps its own column: the image grid and its controls are
    // not a conversation, so the panel never opens for them and never drags
    // them with it.
    final Widget rows = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        categoryHeader,
        const TickerDivider(),
        SizedBox(
          height: _mediaExpanded ? 240 : 120,
          child: GenerationsPane(
            aspect: _aspect,
            count: _count,
            onAspect: (a) => setState(() => _aspect = a),
            onCount: (n) => setState(() => _count = n),
            expanded: _mediaExpanded,
            onToggleExpanded: () =>
                setState(() => _mediaExpanded = !_mediaExpanded),
            onRemix: (ref) => _toImageChat(reference: ref),
            refresh: _mediaRefresh,
          ),
        ),
      ],
    );

    if (ThemeBlurCache.instance.activeAssetPath != _currentTheme.assetPath) {
      ThemeBlurCache.instance.setActiveTheme(_currentTheme);
    }
    final desktopSurfaceLeft =
        isMobile ? 0.0 : (_isMobileSideNavOpen ? 240.0 : 0.0);
    _measureResting();

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ================= PLANE 0: BACKGROUND WALLPAPER =================
          // PLANE 0: the live wallpaper. While the premium store sits on a locked theme,
          // the video keeps playing but is rendered ambient: dimmed, blurred, artifacted.
          // That is the tease (R31/R63). The clean look lives in the store's preview pane,
          // so browsing never shows the wallpaper clear before it is unlocked.
          // When the composer holds focus, the scene softens slightly (depth of field)
          // so text entry stands forward without hiding the wallpaper.
          Positioned.fill(
            child: ValueListenableBuilder<bool>(
              valueListenable: FloatingPrompt.focused,
              builder: (context, focused, child) => AnimatedContainer(
                duration: VMotion.base,
                curve: Curves.easeOutCubic,
                foregroundDecoration: BoxDecoration(
                  color: focused
                      ? Colors.black.withValues(alpha: 0.10)
                      : Colors.transparent,
                ),
                child: ImageFiltered(
                  imageFilter: ui.ImageFilter.blur(
                    sigmaX: focused ? 3.0 : 0.0,
                    sigmaY: focused ? 3.0 : 0.0,
                  ),
                  child: child,
                ),
              ),
              child: ThemeLivingBackdrop(
                theme: _currentTheme,
                preferVideo: true,
                // The resting wallpaper is always the clean image/video. The
                // ambient tease belongs to the market's locked-theme preview, not
                // to the screen the user works on (it read as a 120p wash).
                builderAmbient: false,
              ),
            ),
          ),

          if (_activeDrawer == 'themes')
            Positioned.fill(
              child: CachedThemeSurface(
                assetPath: _currentTheme.assetPath,
                preset: ThemeBlurPreset.galleryRoom,
              ),
            ),

          // ================= PLANE 1: RESTING WORKSPACE =================
          Positioned.fill(
            bottom: 72,
            child: Builder(builder: (context) {
              // R60: Full-view takeovers hide & pause the active layer; lightweight overlays (apps, settings, history)
              // are strictly exempt from hiding the underlying layer, only pausing it while open.
              final restingVisible = !_browserOpen &&
                  !(isMobile && _isMobileSideNavOpen) &&
                  !const {
                    'premium',
                    'themes',
                    'smartgen',
                    'market',
                    'files',
                    'consensus',
                    'documents',
                  }.contains(_activeDrawer);
              final restingEnabled = restingVisible &&
                  _activeOverlay == null &&
                  _localHistoryModel == null &&
                  _zoomedMessage == null;
              return Visibility(
                visible: restingVisible,
                maintainState: true,
                child: TickerMode(
                  enabled: restingEnabled,
                  child: IgnorePointer(
                    ignoring: !restingEnabled,
                    child: SafeArea(
                      bottom: false,
                      // Ticker and Composer stay centered on screen without being pushed right by SideNavRail.
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                        child: Stack(
                          key: _restingKey,
                          children: [
                            // The resting plane: the tape and the composer hold their
                            // place at all times.
                            Positioned(
                              left: 0,
                              right: 0,
                              bottom: 0,
                              child: Align(
                                alignment: Alignment.bottomCenter,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Consensus first: agreement before anything else. It steps
                                    // aside (fades) when a model's card is open, so the card is
                                    // the only thing in focus and nothing overlaps it.
                                    AnimatedOpacity(
                                      opacity: openItem != null ? 0 : 1,
                                      duration: VMotion.base,
                                      curve: Curves.easeOutCubic,
                                      child: IgnorePointer(
                                        ignoring: openItem != null,
                                        child: consensusBlock,
                                      ),
                                    ),
                                    ConstrainedBox(
                                      constraints:
                                          BoxConstraints(maxWidth: windowMaxWidth),
                                      child: AnimatedOpacity(
                                        opacity: openItem == null ? 1 : 0,
                                        duration: VMotion.base,
                                        curve: Curves.easeOutCubic,
                                        child: IgnorePointer(
                                          ignoring: openItem != null,
                                          child: pinnedPrompt,
                                        ),
                                      ),
                                    ),
                                    // The tape's slot: exact, transparent, in flow.
                                    // The panel itself is drawn over the plane
                                    // below, so it can grow upward past this slot
                                    // and keep every pixel of itself hittable.
                                    SizedBox(
                                      key: _tapeKey,
                                      width: restingWidth,
                                      height: restingPanelHeight,
                                      child: media
                                          ? VGlass(
                                              radius: VRadius.card,
                                              material: VMaterial.resting,
                                              padding: const EdgeInsets.all(4),
                                              child: rows,
                                            )
                                          : null,
                                    ),
                                    // The focused card carries its own composer, so the
                                    // global one fades where it stands. Its slot remains:
                                    // collapsing it would push the tape up.
                                    ExcludeFocus(
                                      excluding: openItem != null,
                                      child: IgnorePointer(
                                        ignoring: openItem != null,
                                        child: AnimatedOpacity(
                                          opacity: openItem != null ? 0 : 1,
                                          duration: VMotion.base,
                                          curve: Curves.easeOutCubic,
                                          child: Padding(
                                            padding:
                                                const EdgeInsets.only(top: 12),
                                            child: ConstrainedBox(
                                              constraints: BoxConstraints(
                                                  maxWidth: isMobile
                                                      ? 284.0
                                                      : 460.0),
                                              child: FloatingPrompt(
                                                summoned: _isComposerSummoned,
                                                busy: _busy,
                                                mode: _mode,
                                                incognito: _incognito,
                                                onMode: (m) =>
                                                    setState(() => _mode = m),
                                                onIncognito: (v) {
                                                  setState(() => _incognito = v);
                                                  _persistState();
                                                },
                                                onSubmitPrompt: (text, files) =>
                                                    _onSendPrompt(text, files),
                                                voice: _voiceChat
                                                    ? _voicePhase
                                                    : null,
                                                onVoiceChat: _setVoiceChat,
                                                onMic: _onMic,
                                                onSummon: () => setState(() {
                                                  _closeAllPanes();
                                                  _isComposerSummoned = true;
                                                }),
                                                onTuck: () => setState(() =>
                                                    _isComposerSummoned = false),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // One panel, drawn over the plane and anchored to the
                            // tape's own bottom edge. Closed it is the tape; open it
                            // grows upward and to the right, so nothing below it and
                            // nothing behind it moves.
                            if (!media)
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: _tapeBottomInset,
                                child: Align(
                                  alignment: Alignment.bottomLeft,
                                  child: TickerPanel(
                                    header: categoryHeader,
                                    items: activePills,
                                    available: availableModels,
                                    focusedId: openId,
                                    openItem: openItem,
                                    restingWidth: restingWidth,
                                    restingPanelHeight: restingPanelHeight,
                                    restingLeft: restingLeft,
                                    openLeft: openLeft,
                                    openRailWidth: openRail,
                                    openWidth: openWidth,
                                    openHeight: openHeight,
                                    conversation: conversationFor,
                                    onOpen: (item) =>
                                        _focusModel(item.modelDef.id),
                                    onAdd: (m) => _toggleModel(m.id),
                                    onRemove: _toggleModel,
                                    onHistory: (id) =>
                                        _openHistory(focus: 'm:$id'),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),

          // ================= PLANE 2: DURABLE WORK SURFACES (Hide-and-Pause Lifecycle per R59 & R60) =================
          if (!_browserOpen &&
              (_activeDrawer == 'smartgen' ||
                  _activeDrawer == 'market' ||
                  _activeDrawer == 'files' ||
                  _activeDrawer == 'documents' ||
                  _activeDrawer == 'splitview'))
            const Positioned.fill(child: VScrim()),

          if (_mountedSurfaces.contains('smartgen') ||
              _activeDrawer == 'smartgen')
            Positioned(
              left: desktopSurfaceLeft,
              right: 0,
              top: 0,
              bottom: 72,
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'smartgen',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen &&
                      _activeDrawer == 'smartgen' &&
                      _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: SmartGenMemexPane(
                      onClose: () => _requestSwitchSurface(null),
                      viewMode: _smartGenView,
                      onViewModeChanged: (v) =>
                          setState(() => _smartGenView = v),
                      newCardTrigger: _smartGenNewCardTrigger,
                    ),
                  ),
                ),
              ),
            ),

          if (_mountedSurfaces.contains('market') || _activeDrawer == 'market')
            Positioned(
              left: desktopSurfaceLeft,
              right: 0,
              top: 0,
              bottom: 72,
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'market',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen &&
                      _activeDrawer == 'market' &&
                      _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: MarketScreen(
                      onClose: () => _requestSwitchSurface(null),
                      view: _marketCategory,
                      onCreate: (t) => _toImageChat(text: t),
                      onRemix: (ref) => _toImageChat(reference: ref),
                    ),
                  ),
                ),
              ),
            ),

          if (_mountedSurfaces.contains('files') || _activeDrawer == 'files')
            Positioned(
              left: desktopSurfaceLeft,
              right: 0,
              top: 0,
              bottom: 72,
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'files',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen &&
                      _activeDrawer == 'files' &&
                      _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: FilesScreen(
                      key: ValueKey('files-$_filesPlace'),
                      initialPlace: _filesPlace,
                      onClose: () => _requestSwitchSurface(null),
                      onOpenDocument: (url, name) => _openDocument(url, name),
                    ),
                  ),
                ),
              ),
            ),

          if (_mountedSurfaces.contains('documents') ||
              _activeDrawer == 'documents')
            Positioned(
              left: desktopSurfaceLeft,
              right: 0,
              top: 0,
              bottom: 72,
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'documents',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen &&
                      _activeDrawer == 'documents' &&
                      _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: DocumentsScreen(
                      key: ValueKey('documents-$_docUrl'),
                      fileUrl: _docUrl,
                      fileName: _docName,
                      onClose: () => _requestSwitchSurface(null),
                    ),
                  ),
                ),
              ),
            ),

          if (_mountedSurfaces.contains('splitview') ||
              _activeDrawer == 'splitview')
            Positioned.fill(
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'splitview',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen &&
                      _activeDrawer == 'splitview' &&
                      _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: SyncedSplitControlRoom(
                      onClose: () => _requestSwitchSurface(null),
                    ),
                  ),
                ),
              ),
            ),

          if (_mountedSurfaces.contains('themes') || _activeDrawer == 'themes')
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 72,
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'themes',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen &&
                      _activeDrawer == 'themes' &&
                      _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: WindowlessThemeScroller(
                      currentTheme: _currentTheme,
                      onLivePreview: (theme) =>
                          setState(() => _currentTheme = theme),
                      onConfirmTheme: (theme) {
                        setState(() {
                          _currentTheme = theme;
                          _savedThemeBeforePreview = theme;
                          _activeDrawer = null;
                        });
                        _persistState();
                      },
                      onCancel: () => setState(() {
                        _currentTheme = _savedThemeBeforePreview;
                        _activeDrawer = null;
                      }),
                      onUpgradeTier: () => _requestSwitchSurface('premium'),
                    ),
                  ),
                ),
              ),
            ),

          if (_mountedSurfaces.contains('premium') ||
              _activeDrawer == 'premium')
            Positioned.fill(
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'premium',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen &&
                      _activeDrawer == 'premium' &&
                      _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onVerticalDragEnd: (d) {
                        if ((d.primaryVelocity ?? 0) > 300) {
                          setState(() {
                            if (_locked(_currentTheme))
                              _currentTheme = _savedThemeBeforePreview;
                            _mountedSurfaces.add('themes');
                            _activeDrawer = 'themes';
                          });
                        }
                      },
                      child: PremiumThemeMarketView(
                        currentTheme: _currentTheme,
                        onApplyTheme: (theme) {
                          setState(() {
                            _currentTheme = theme;
                            _savedThemeBeforePreview = theme;
                            _activeDrawer = null;
                          });
                          _persistState();
                        },
                        onPreviewTheme: (theme) =>
                            setState(() => _currentTheme = theme),
                        onClose: () => setState(() {
                          if (_locked(_currentTheme))
                            _currentTheme = _savedThemeBeforePreview;
                          _activeDrawer = null;
                        }),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          if (_mountedSurfaces.contains('consensus') ||
              _activeDrawer == 'consensus')
            Positioned.fill(
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'consensus',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen &&
                      _activeDrawer == 'consensus' &&
                      _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: ConsensusWebView(
                      job: _currentJobId == null
                          ? null
                          : _jobsById[_currentJobId],
                      onClose: () => setState(() => _activeDrawer = null),
                      onOpenHistory: () => _openHistory(focus: 'consensus'),
                    ),
                  ),
                ),
              ),
            ),

          // ================= SINGLETON IN-APP BROWSER (Kept alive per R34, R59, R60) =================
          if (_browserEverOpened || _browserOpen)
            Positioned.fill(
              child: Visibility(
                visible: _browserOpen,
                maintainState: true,
                child: TickerMode(
                  enabled: _browserOpen && _activeOverlay == null,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() => _browserOpen = false),
                        child: CachedThemeSurface(
                          assetPath: _currentTheme.assetPath,
                          preset: ThemeBlurPreset.scrim,
                        ),
                      ),
                      InAppBrowserSheet(
                        initialTabId: _browserInitialTabId,
                        tabs: _browserTabs,
                        incognito: _incognito,
                        onClose: () => setState(() => _browserOpen = false),
                        onTabUpdated: (updated) {
                          setState(() {
                            final idx = _browserTabs
                                .indexWhere((t) => t.id == updated.id);
                            if (idx != -1) _browserTabs[idx] = updated;
                          });
                        },
                        onNewUserTab: (newTab) {
                          setState(() {
                            _browserTabs.add(newTab);
                          });
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // ================= PLANE 3: LOCAL MODEL HISTORY & MESSAGE ZOOM =================
          if (_localHistoryModel != null)
            Positioned.fill(
              child: LocalHistoryPane(
                modelDef: _localHistoryModel!,
                sessions:
                    _localHistorySessions[_localHistoryModel!.id] ?? const [],
                onSelectSession: (sess) => _loadAndExpandSession(sess),
                onClose: () => setState(() => _localHistoryModel = null),
              ),
            ),

          if (_zoomedMessage != null &&
              _zoomedModelDef != null &&
              _zoomedMessage!.sender == 'model' &&
              _currentSources.isNotEmpty)
            Positioned.fill(
              child: ResearchDocument(
                message: _zoomedMessage!,
                modelName: _zoomedModelDef!.label,
                sources: _currentSources,
                onOpenSource: (i) => _openBrowserForTab('src_$i'),
                onClose: () => setState(() => _zoomedMessage = null),
              ),
            )
          else if (_zoomedMessage != null && _zoomedModelDef != null)
            Positioned.fill(
              child: MessageZoomOverlay(
                message: _zoomedMessage!,
                modelName: _zoomedModelDef!.label,
                providerColor: _zoomedModelDef!.providerColor,
                onClose: () => setState(() => _zoomedMessage = null),
                onOpen: () => _openTextAsDocument(_zoomedModelDef!.label,
                    _zoomedMessage!.text, _zoomedModelDef!.label),
              ),
            ),

          // ================= PLANE 4: LIGHTWEIGHT NON-TAKEOVER OVERLAYS (Exempt from hiding active layer per R60) =================
          // Overlays stack: the ones beneath stay mounted and visible behind
          // the top one, and closing the top restores them.
          for (final under in _overlayStack.reversed) _overlayPane(under),
          if (_activeOverlay != null) _overlayPane(_activeOverlay!),

          // ================= PLANE 3: CONTEXTUAL SIDE NAV (Always anchored on left edge; never pushes ticker) =================
          if (isMobile) ...[
            if (_isMobileSideNavOpen && railVisible)
              Positioned.fill(
                child: VScrim(
                    soft: true,
                    onTap: () => setState(() => _isMobileSideNavOpen = false)),
              ),
            if (railVisible)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: _buildSideNav(isMobile: true),
                ),
              ),
          ] else ...[
            if (railVisible)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 16),
                  child: _buildSideNav(isMobile: false),
                ),
              ),
          ],

          // ================= MUSIC WIDGET: draggable, stays where it is placed =================
          // Lives above every drawer, premium market included â€” the market had
          // no pause of its own and the bar vanished exactly there. 
          Builder(builder: (context) {
            final size = MediaQuery.of(context).size;
            final pos = _musicPos ?? Offset((size.width - 308) / 2, 16);
            return Positioned(
              left: pos.dx,
              top: pos.dy,
              child: GestureDetector(
                onPanUpdate: (d) => setState(() {
                  final n = (_musicPos ?? pos) + d.delta;
                  _musicPos = Offset(n.dx.clamp(0.0, size.width - 120),
                      n.dy.clamp(0.0, size.height - 60));
                }),
                child: MusicWidget(onOpenLibrary: _openMusic),
              ),
            );
          }),

          // ================= PLANE 4: PERMANENT BOTTOM DOCK =================
          Positioned(
            left: 0,
            right: 0,
            bottom: 12,
            child: SafeArea(
              top: false,
              child: Center(
                child: PermanentNavBar(
                  isComposerSummoned: _isComposerSummoned,
                  onToggleComposer: _toggleComposer,
                  onHome: () {
                    if (_browserOpen ||
                        _activeOverlay != null ||
                        _activeDrawer != null) {
                      _requestSwitchSurface(null);
                    } else {
                      _openHomeComposer();
                    }
                  },
                  onApps: () => _openDrawer('apps'),
                  onSettings: () => _openDrawer('settings'),
                  activeDrawer: _activeOverlay ?? _activeDrawer,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

