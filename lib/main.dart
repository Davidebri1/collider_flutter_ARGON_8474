// E.D. — Collider — Signed: Gemini 4 Argon (2026-10-27)
import 'dart:async';
import 'package:flutter/cupertino.dart' as cu;
import 'package:material_ui/material_ui.dart' hide GlobalMaterialLocalizations;
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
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
import 'features/ticker/widgets/focus_card.dart';
import 'features/ticker/widgets/ticker_tabs.dart';
import 'features/ticker/widgets/message_zoom_overlay.dart';
import 'features/ticker/widgets/research_document.dart';
import 'features/ticker/widgets/model_profile_card.dart';
import 'features/launch/launch_configurator_sheet.dart';
import 'features/prompt/floating_prompt.dart';
import 'features/nav/permanent_nav_bar.dart';
import 'features/nav/side_nav_rail.dart';
import 'features/nav/contextual_side_nav.dart';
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
      scrollBehavior: const MaterialScrollBehavior().copyWith(scrollbars: false),
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: const Color(0xFF07080B),
        textTheme: ThemeData.dark().textTheme.apply(fontFamily: GoogleFonts.instrumentSans().fontFamily),
      ),
      builder: (context, child) =>
          MaterialUiCompatibilityBridge(child: DefaultAssetBundle(bundle: ThemeMediaAssetBundle.instance, child: child!)),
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
  final Set<String> _mountedSurfaces = {};
  ModelDef? _localHistoryModel;
  TickerMessage? _zoomedMessage;
  ModelDef? _zoomedModelDef;

  /// The model whose conversation is open in the focused card (one at a time).
  String? _focusModelId;
  bool _isComposerSummoned = true;
  bool _isMobileSideNavOpen = false;
  String _currentPrompt = '';

  String _consensusRatio = 'Consensus';
  String _consensusSummary = '';
  bool _isConsensusGenerating = false;

  AskMode _mode = AskMode.chat;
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
  /// The category whose answers the ticker holds: the last text ask, or a restored session.
  /// Its consensus shows only under that category, never under another one.
  ModelCategory _tickerCategory = ModelCategory.general;

  /// What this account made (pictures, videos, music), newest first. Polled while something is being made.
  List<Creation> _made = const [];
  Timer? _madePoll;

  /// This account's own stars for each model (1 to 5).
  Map<String, int> _ratings = const {};

  /// The rail ornament shows on the resting canvas and durable work surfaces.
  bool get _railVisible {
    if (_localHistoryModel != null || _zoomedMessage != null || _browserOpen) return false;
    if (_focusModelId != null) return false;
    const surfaces = {null, 'smartgen', 'market', 'themes', 'premium', 'history'};
    return surfaces.contains(_activeDrawer);
  }

  ActiveWorkSurface get _currentActiveSurface {
    if (_activeDrawer == 'smartgen') return ActiveWorkSurface.smartgen;
    if (_activeDrawer == 'market') return ActiveWorkSurface.market;
    if (_activeDrawer == 'themes' || _activeDrawer == 'premium') return ActiveWorkSurface.themes;
    if (_activeDrawer == 'files') return ActiveWorkSurface.files;
    return ActiveWorkSurface.chat;
  }

  @override
  void initState() {
    super.initState();
    ThemeBlurCache.instance.setActiveTheme(_currentTheme);
    if (Uri.base.queryParameters['drawer'] == 'premium' ||
        (Uri.base.queryParameters['drawer'] == 'market' && Uri.base.queryParameters['sub'] == 'themes')) {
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
    if (Uri.base.queryParameters['view'] != null) _smartGenView = Uri.base.queryParameters['view']!;
    // The Launch Configurator opens with the link (2026-11-04): the existing inputs, the
    // host the user wants, then Launch.
    // The Launch Configurator never blocks the app (2026-12-02). The app runs on
    // whatever the server already has configured; the sheet opens only when it is
    // asked for from Settings. ?config=1 still opens it deliberately.
    if (Uri.base.queryParameters['config'] == '1') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _activeOverlay == null) setState(() => _activeOverlay = 'launch');
      });
    }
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
      if (_tickerItems.isNotEmpty) _focusModelId = _tickerItems.first.modelDef.id;
    }
    if (qp['browser'] == '1') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openBrowserForTab('user_default'));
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
      final found = WallpaperCatalog.allThemes.where((t) => t.id == savedThemeId).firstOrNull;
      if (found != null && mounted) {
        setState(() {
          _currentTheme = found;
          _savedThemeBeforePreview = found;
        });
      }
    }
    // ?theme=<id> chooses the canvas for this load, over the saved one.
    final wantTheme = Uri.base.queryParameters['theme'];
    if (wantTheme != null) {
      final t = WallpaperCatalog.allThemes.where((t) => t.id == wantTheme).firstOrNull;
      if (t != null && mounted) {
        setState(() {
          _currentTheme = t;
          _savedThemeBeforePreview = t;
        });
      }
    }
    final savedCat = prefs.getString(_kActiveCat);
    if (savedCat != null) {
      final cat = ModelCategory.values.where((c) => c.name == savedCat).firstOrNull;
      if (cat != null && mounted) setState(() => _activeCategory = cat);
    }
    final savedAutosave = prefs.getBool(_kAutosave);
    if (savedAutosave != null && mounted) setState(() => _autosave = savedAutosave);

    final ok = await ColliderApi.instance.loadRoster();
    if (!mounted || !ok) return;
    ColliderApi.instance.files();
    SmartGenStore.instance.syncAutonomousCards();
    // The responders are the models the configuration names — the roster the server
    // serves (Ticker Response Models in the Launch Configurator). A saved local choice
    // used to narrow that set, and it held ids from an older roster, which left the
    // ticker asking one model and the tape with a single tab. The configuration is the
    // source of truth; the side rail still narrows it for the session in hand.
    final live = <String>[
      for (final m in ModelRoster.allModels.where((m) => !m.isMedia)) m.id,
    ];
    setState(() {
      // Up to 9 General models answer at once (R05); every other category starts with its first model on.
      // The rest keep their place in their category's tape, dimmed.
      _selectedModelIds
        ..clear()
        ..addAll(live.take(_maxFor(ModelCategory.general)));
      for (final c in const [ModelCategory.image, ModelCategory.video, ModelCategory.audio]) {
        _selectedModelIds.addAll(ModelRoster.forCategory(c).take(1).map((m) => m.id));
      }
    });
    _refreshMade();
    ColliderApi.instance.ratings().then((r) {
      if (mounted) setState(() => _ratings = r);
    });
    await _reloadHistory(restoreLatest: true);
    final qp = Uri.base.queryParameters;
    if (qp['mode'] != null) {
      _mode = AskMode.values.firstWhere((m) => m.wire == qp['mode'], orElse: () => AskMode.chat);
    }
    if (qp['ask'] != null && qp['ask']!.trim().isNotEmpty) _onSendPrompt(qp['ask']!);
    if (qp['music'] == '1') {
      _ensureMusicQueue();
    }
    if (_tickerItems.isNotEmpty) {
      setState(() {
        if (qp['expand'] == '1') _focusModelId = _tickerItems.first.modelDef.id;
        if (qp['local'] == '1') _localHistoryModel = _tickerItems.first.modelDef;
        if (qp['zoom'] == '1') {
          _zoomedMessage = _tickerItems.first.conversation.last;
          _zoomedModelDef = _tickerItems.first.modelDef;
        }
      });
    }
  }

  List<TickerMessage> _messagesFromResult(JobState j, String mid, ModelResult r) {
    if (r.messages.isNotEmpty) {
      final list = [
        for (var i = 0; i < r.messages.length; i++)
          TickerMessage(
            id: '${j.id}_${mid}_$i',
            sender: (r.messages[i]['role'] ?? 'user') == 'user' ? 'user' : 'model',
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
      TickerMessage(id: '${j.id}_u', sender: 'user', text: j.prompt, timestamp: j.created),
      if (r.text.isNotEmpty) TickerMessage(id: '${j.id}_$mid', sender: 'model', text: r.text, timestamp: j.created),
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

  Future<void> _reloadHistory({bool restoreLatest = false, bool forceRefresh = false}) async {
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
            summary: r.line.isNotEmpty ? r.line : _firstSentence(r.essence.isNotEmpty ? r.essence : r.text),
            messages: _messagesFromResult(j, mid, r),
          ));
        });
      }
      _localHistorySessions = local;
      if (restoreLatest && hist.isNotEmpty && _tickerItems.isEmpty) {
        final meaningful = hist.where((j) => !_isTrivialPrompt(j.prompt)).firstOrNull;
        if (meaningful != null) _applyJob(meaningful, restored: true);
      }
    });
  }

  ConversationHistorySession _sessionFromJob(JobState j) {
    final firstEssence = j.results.values.map((r) => r.essence).firstWhere((e) => e.isNotEmpty, orElse: () => '');
    final firstWithMsgs = j.results.entries.where((e) => e.value.messages.isNotEmpty).firstOrNull;
    return ConversationHistorySession(
      id: j.id,
      title: j.prompt,
      relativeTime: _ago(j.created),
      timestamp: j.created,
      summary: j.consensus.line.isNotEmpty ? j.consensus.line : (j.consensus.summary.isNotEmpty ? j.consensus.summary : firstEssence),
      modelIds: j.results.keys.toList(),
      messages: firstWithMsgs != null
          ? _messagesFromResult(j, firstWithMsgs.key, firstWithMsgs.value)
          : [
              TickerMessage(id: '${j.id}_u', sender: 'user', text: j.prompt, timestamp: j.created),
              if (j.consensus.summary.isNotEmpty) TickerMessage(id: '${j.id}_c', sender: 'model', text: j.consensus.summary, timestamp: j.created),
            ],
    );
  }

  void _applyJob(JobState j, {bool restored = false}) {
    _jobsById[j.id] = j;
    if (restored) _tickerCategory = ModelCategory.general;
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
      final usePrevConv = !restored && prev.isNotEmpty && prev.first.conversation.length > serverConv.length;
      final conv = usePrevConv
          ? [
              ...prev.first.conversation.where((m) => !m.id.startsWith('${j.id}_draft_')),
              if (r.text.isNotEmpty && (prev.first.conversation.isEmpty || prev.first.conversation.last.sender == 'user'))
                TickerMessage(id: '${j.id}_draft_$mid', sender: 'model', text: r.text, timestamp: j.created),
            ]
          : serverConv;
      final summaryText = r.status == 'error'
          ? ''
          : (r.line.isNotEmpty
              ? r.line
              // A summary is one line: when the model gave no one-liner, the
              // essence's first sentence is the closest thing to it.
              : (r.essence.isNotEmpty ? _firstSentence(r.essence) : _firstSentence(r.text)));
      items.add(TickerItem(
        modelDef: def,
        relativeTime: restored ? _ago(j.created) : 'just now',
        summary: summaryText,
        isStreaming: waiting,
        failed: r.status == 'error',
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
    // Restoring a session shows its answers; it does not decide who answers next.
    // The configured response models do that (D77).
    final c = j.consensus;
    _isConsensusGenerating = !j.done;
    _consensusRatio = c.score.isNotEmpty ? c.score : 'Consensus';
    _consensusSummary = c.line.isNotEmpty ? c.line : c.summary;
  }

  static String _firstSentence(String s) {
    final cleaned = _plain(s);
    if (cleaned.isEmpty) return '';
    return cleaned.split(RegExp(r'(?<=[.!?])\s+')).first.trim();
  }

  void _initializeHistorySessions() {
    _globalHistorySessions = [];
    _localHistorySessions = {};
  }

  void _initializeBrowserTabs() {
    _browserTabs = [
      BrowserTab(id: 'user_default', title: 'Search', url: 'https://www.google.com/?igu=1', isUserControlling: true),
    ];
  }

  static String _plain(String s) => s.replaceAll(RegExp(r'\*\*|__|`'), '').replaceFirst(RegExp(r'^\s*(#+|[-*>])\s+'), '').trim();

  static const _kLightweightOverlays = {'apps', 'settings', 'history', 'upgrade', 'skills'};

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

  /// Closes the top overlay and restores the one underneath it.
  void _popOverlay() {
    setState(() {
      _activeOverlay = _overlayStack.isEmpty ? null : _overlayStack.removeLast();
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
              job: (id) => _jobsById[id],
              onLoad: (sess) => _loadAndExpandSession(sess),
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
              onOpenThemes: () => _openDrawer('themes'),
              onOpenMusic: () {
                _filesPlace = 'music';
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
            ),
          ),
        'launch' => Positioned.fill(
            child: LaunchConfiguratorSheet(
              onClose: _popOverlay,
              onLaunched: _afterLaunch,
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
      if ((_activeDrawer == 'themes' || _activeDrawer == 'premium') &&
          targetDrawer != 'themes' &&
          targetDrawer != 'premium' &&
          _locked(_currentTheme)) {
        _currentTheme = _savedThemeBeforePreview;
      }
      _closeAllPanes();
      _activeDrawer = targetDrawer;
      if (targetDrawer != null) _mountedSurfaces.add(targetDrawer);
      _isComposerSummoned = (targetDrawer == null);
      if (targetDrawer == 'themes' || targetDrawer == 'premium') {
        if (!_locked(_currentTheme)) {
          _savedThemeBeforePreview = _currentTheme;
        }
      }
    });
  }

  /// The Launch Configurator was launched: move the app to the host the user chose,
  /// but only when this app is running on the computer that serves it (a phone on the
  /// tunnel keeps its address, since the tunnel points at one port).
  Future<void> _afterLaunch(String url) async {
    final target = Uri.tryParse(url);
    final moved = target != null && target.port != Uri.base.port;
    _popOverlay();
    if (!moved || !onThisComputer) return;
    navigateTo(url);
  }

  void _openDrawer(String drawer) {
    if (_kLightweightOverlays.contains(drawer)) {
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
    final answer = (j?.consensus.summary.isNotEmpty ?? false) ? j!.consensus.summary : _consensusSummary;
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
      final withTracks = ThemeCloud.instance.themes.where((t) => t.tracks.isNotEmpty).firstOrNull;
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

  /// A quiet glyph with a full-size touch target, for the focused card's footer.
  Widget _cardGlyph(IconData icon, String tooltip, VoidCallback onTap) => VPress(
        onTap: onTap,
        tooltip: tooltip,
        minHitSize: 44,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, size: 19, color: VColors.textSecondary),
        ),
      );

  String _conversationText(TickerItem it) => [
        for (final m in it.conversation) '${m.sender == 'user' ? 'You' : it.modelDef.label}:\n${m.text}',
      ].join('\n\n');

  Future<void> _sendText(String text) async {
    if (!await shareText(text)) await Clipboard.setData(ClipboardData(text: text));
  }

  Future<void> _openTextAsDocument(String title, String text, String model) async {
    final words = text.replaceAll(RegExp(r'[#*_`>\[\]\n]'), ' ').trim().split(RegExp(r'\s+')).take(6).join(' ');
    final name = await ColliderApi.instance.saveGenerated('$title - $words.md', text, model: model);
    if (name == null || !mounted) return;
    final all = await ColliderApi.instance.files(forceRefresh: true);
    final f = (all['generated'] ?? const <ColliderFile>[]).where((f) => f.name == name).firstOrNull;
    if (f == null || !mounted) return;
    setState(() {
      _zoomedMessage = null;
      _focusModelId = null;
    });
    _openDocument(f.url, f.name);
  }

  /// How many models answer at once: 9 in General and Coding (R05), 4 in each media category (Tiers).
  static int _maxFor(ModelCategory c) => c == ModelCategory.general || c == ModelCategory.coding ? 9 : 4;

  void _notice(String text) {
    final w = MediaQuery.sizeOf(context).width;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 2),
      behavior: SnackBarBehavior.floating,
      backgroundColor: VColors.glassDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VRadius.full)),
      margin: EdgeInsets.fromLTRB(w * 0.18, 0, w * 0.18, 100),
      elevation: 0,
      content: Text(text, textAlign: TextAlign.center, style: VType.callout()),
    ));
  }

  /// R07: one app send counts once; on Free the 21st and later sends that day are rejected.
  Future<bool> _takeSend() async {
    if (await AccountStore.takeSend()) return true;
    if (!mounted) return false;
    final w = MediaQuery.sizeOf(context).width;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      duration: const Duration(seconds: 3),
      behavior: SnackBarBehavior.floating,
      backgroundColor: VColors.glassDark,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(VRadius.full)),
      margin: EdgeInsets.fromLTRB(w * 0.12, 0, w * 0.12, 100),
      elevation: 0,
      content: Text("You've Sent Today's ${AccountStore.freeDailySends} Messages. Pro Is Unlimited.",
          textAlign: TextAlign.center, style: VType.callout()),
    ));
    return false;
  }

  Future<void> _onSendInlineReply(String modelId, String text, [List<String> files = const []]) async {
    final idx = _tickerItems.indexWhere((it) => it.modelDef.id == modelId);
    if (idx == -1 || text.trim().isEmpty) return;
    if (!await _takeSend()) return;
    final now = DateTime.now();
    final activeJobId = _currentJobId;
    setState(() {
      final cur = _tickerItems[idx];
      _tickerItems[idx] = cur.copyWith(
        isIsolated: true,
        isStreaming: true,
        conversation: [...cur.conversation, TickerMessage(id: 'u${now.microsecondsSinceEpoch}', sender: 'user', text: text, timestamp: now)],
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
        messages: [for (final m in conv) {'role': m.sender == 'user' ? 'user' : 'assistant', 'content': m.text}],
      )) {
        if (!mounted) return;
        setState(() {
          final i = _tickerItems.indexWhere((it) => it.modelDef.id == modelId);
          if (i == -1) return;
          final cur = _tickerItems[i];
          _tickerItems[i] = cur.copyWith(
            isStreaming: !d.done,
            relativeTime: d.done ? 'just now' : cur.relativeTime,
            summary: d.done && d.line.isNotEmpty ? d.line : cur.summary,
            conversation: [
              for (final m in cur.conversation)
                if (m.id != draftId) m,
              if (d.text.isNotEmpty) TickerMessage(id: draftId, sender: 'model', text: d.text, timestamp: DateTime.now()),
            ],
          );
          if (d.done && activeJobId != null && _jobsById.containsKey(activeJobId)) {
            final oldJob = _jobsById[activeJobId]!;
            final oldRes = oldJob.results[modelId];
            if (oldRes != null) {
              final updatedResults = Map<String, ModelResult>.from(oldJob.results);
              updatedResults[modelId] = ModelResult(
                'done',
                d.text,
                d.line.isNotEmpty ? d.line : oldRes.essence,
                null,
                d.line.isNotEmpty ? d.line : oldRes.line,
                d.messages.isNotEmpty
                    ? d.messages
                    : [for (final m in _tickerItems[i].conversation) {'role': m.sender == 'user' ? 'user' : 'assistant', 'content': m.text}],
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
        if (i != -1) _tickerItems[i] = _tickerItems[i].copyWith(isStreaming: false, summary: '');
      });
    }
  }

  /// The models switched on in [c], in the order they were switched on.
  List<String> _onIn(ModelCategory c) {
    final ids = {for (final m in ModelRoster.forCategory(c)) m.id};
    return [for (final id in _selectedModelIds) if (ids.contains(id)) id];
  }

  static String _kindOf(ModelCategory c) => switch (c) {
        ModelCategory.video => 'video',
        ModelCategory.audio => 'music',
        _ => 'image',
      };

  static bool _isMediaCategory(ModelCategory c) =>
      c == ModelCategory.image || c == ModelCategory.video || c == ModelCategory.audio;

  /// Pictures, a video or music: each model switched on in [cat] makes its own, from the same words.
  Future<void> _onSendMedia(ModelCategory cat, String prompt, [List<String> files = const []]) async {
    final models = _onIn(cat);
    if (models.isEmpty) {
      _notice(ModelRoster.forCategory(cat).isEmpty ? 'No ${_categoryLabel(cat)} Models Configured' : 'Switch On a Model');
      return;
    }
    final kind = _kindOf(cat);
    final refs = [for (final f in files) f.contains('/') ? f : 'uploaded/$f'];
    setState(() {
      _isComposerSummoned = false;
      _focusModelId = null;
    });
    await Future.wait([
      for (final m in models)
        ColliderApi.instance.make(prompt, kind, model: m, references: refs, aspect: _aspect, count: kind == 'image' ? _count : null),
    ]);
    if (mounted) setState(() => _mediaRefresh++);
    _refreshMade();
  }

  Future<void> _refreshMade() async {
    final list = await ColliderApi.instance.creations(mine: true);
    if (!mounted) return;
    setState(() => _made = list);
    _madePoll?.cancel();
    if (list.any((c) => c.making)) _madePoll = Timer(const Duration(seconds: 3), _refreshMade);
  }

  void _toImageChat({String? text, String? reference}) {
    _requestSwitchSurface(null);
    setState(() {
      _activeCategory = ModelCategory.image;
      _isComposerSummoned = reference != null;
    });
    if (reference != null) FloatingPrompt.attach.value = reference;
    if (text != null) _onSendMedia(ModelCategory.image, text);
  }

  Future<void> _onSendPrompt(String prompt, [List<String> files = const []]) async {
    final cat = _activeCategory;
    if (_isMediaCategory(cat)) return _onSendMedia(cat, prompt, files);
    // Only the models switched on in the category on screen are asked.
    final models = _onIn(cat);
    if (models.isEmpty) {
      _notice('Switch On a Model');
      return;
    }
    if (!await _takeSend()) return;
    final now = DateTime.now();
    final continuingSessionId = (_tickerItems.isNotEmpty && _currentJobId != null) ? _currentJobId : null;
    final prevConvByModel = <String, List<TickerMessage>>{
      for (final t in _tickerItems) t.modelDef.id: List<TickerMessage>.from(t.conversation),
    };
    setState(() {
      _busy = true;
      _tickerCategory = cat;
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
              if (continuingSessionId != null && prevConvByModel.containsKey(id)) ...prevConvByModel[id]!,
              TickerMessage(id: 'u_${now.microsecondsSinceEpoch}_$id', sender: 'user', text: prompt, timestamp: now),
            ],
          ),
      ];
    });
    try {
      final id = await ColliderApi.instance.ask(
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
        _tickerItems = [for (final t in _tickerItems) t.copyWith(isStreaming: false, summary: '', failed: t.summary.isEmpty)];
      });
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
        final targetId = session.targetModelId ?? (_tickerItems.isNotEmpty ? _tickerItems.first.modelDef.id : null);
        if (targetId != null) {
          final targetDef = ModelRoster.byId(targetId);
          if (targetDef != null && !targetDef.categories.contains(_activeCategory) && targetDef.categories.isNotEmpty) {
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

      final targetId = session.targetModelId ?? (session.modelIds.isNotEmpty ? session.modelIds.first : _selectedModelIds.first);
      if (!_selectedModelIds.contains(targetId)) {
        _selectedModelIds.insert(0, targetId);
      }

      final targetDef = ModelRoster.byId(targetId);
      if (targetDef != null && !targetDef.categories.contains(_activeCategory) && targetDef.categories.isNotEmpty) {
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
    });
  }

  bool _browserOpen = false;
  bool _browserEverOpened = false;
  String _browserInitialTabId = 'user_default';

  List<Map<String, dynamic>> get _currentSources => _jobsById[_currentJobId]?.sources ?? const [];

  void _openBrowserForTab(String tabId) {
    setState(() {
      _activeOverlay = null;
      _overlayStack.clear();
      _browserInitialTabId = tabId;
      _browserEverOpened = true;
      _browserOpen = true;
    });
  }

  bool _locked(WallpaperTheme t) => ThemePackStore.instance.priceFor(t) != null && !ThemePackStore.instance.isUnlocked(t.id);

  Widget _buildSideNav({required bool isMobile}) {
    final surface = _currentActiveSurface;
    final String? railKey = switch (surface) {
      ActiveWorkSurface.chat => _activeOverlay == 'history' ? 'history' : null,
      ActiveWorkSurface.smartgen => _smartGenView,
      ActiveWorkSurface.market => _marketCategory,
      ActiveWorkSurface.themes => _activeDrawer == 'premium' ? 'premium' : 'gallery',
      ActiveWorkSurface.browser => null,
      ActiveWorkSurface.files => _filesCategory,
    };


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
                  setState(() => _isMobileSideNavOpen = !_isMobileSideNavOpen);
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
            }
          },
        ),
        if (_isMobileSideNavOpen && (surface == ActiveWorkSurface.chat || surface == ActiveWorkSurface.market)) ...[
          const SizedBox(width: 10),
          ContextualSideNav(
            activeSurface: _currentActiveSurface,
            localHistory: _localHistorySessions,
            globalHistory: _globalHistorySessions,
            consensusRatio: _consensusRatio,
            consensusSummary: _consensusSummary,
            expandedModelId: _focusModelId,
            onClose: () => setState(() => _isMobileSideNavOpen = false),
            onSelectSession: (sess) => _loadAndExpandSession(sess),
            onOpenConsensus: () => _requestSwitchSurface('consensus'),
            onNewConversation: _newConversation,
            activeSmartGenView: _smartGenView,
            activeSmartGenBoardType: _smartGenBoardType,
            onSelectSmartGenView: (v) => setState(() => _smartGenView = v),
            onSelectSmartGenBoardType: (b) => setState(() => _smartGenBoardType = b),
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
            onCloseBrowserTab: (id) => setState(() => _browserTabs.removeWhere((t) => t.id == id)),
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
              };
              _requestSwitchSurface(target);
            },
            onPaneInteraction: () {},
          ),
        ],
      ],
    );
  }

  /// Switches a model on or off, from the tape. One model stays on, or the ticker has
  /// nothing to answer with. A model that is off keeps its place in the tape, dimmed, and
  /// is no longer asked (D81).
  /// What this account's own history says about a model: how often it was asked, answered, failed, and, for text
  /// models, how often its answer stood with the consensus.
  ModelRecord _recordOf(ModelDef d) {
    if (d.isMedia) {
      final mine = [for (final c in _made) if (c.model == d.id) c];
      return ModelRecord(
        asked: mine.length,
        answered: mine.where((c) => c.status == 'done').length,
        failed: mine.where((c) => c.failed).length,
      );
    }
    var asked = 0, answered = 0, failed = 0, judged = 0, agreed = 0;
    for (final j in _jobsById.values) {
      final r = j.results[d.id];
      if (r == null) continue;
      asked++;
      if (r.status == 'done') answered++;
      if (r.status == 'error') failed++;
      if (r.status == 'done' && j.consensus.groups.isNotEmpty) {
        judged++;
        if (j.consensus.groups.first.contains(d.id)) agreed++;
      }
    }
    return ModelRecord(asked: asked, answered: answered, failed: failed, judged: judged, agreed: agreed);
  }

  void _toggleModel(String id) {
    final cat = _activeCategory;
    final here = {for (final m in ModelRoster.forCategory(cat)) m.id};
    final on = _selectedModelIds.where(here.contains).length;
    setState(() {
      if (_selectedModelIds.contains(id)) {
        if (on > 1) _selectedModelIds.remove(id);
      } else {
        if (on >= _maxFor(cat)) {
          _notice('Up to ${_maxFor(cat)} Models at Once');
          return;
        }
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
    final cats = ModelCategory.values.where((c) => c != ModelCategory.coding).toList();
    final idx = cats.indexOf(_activeCategory);
    final next = cats[((idx < 0 ? 0 : idx) + delta + cats.length) % cats.length];
    setState(() {
      _activeCategory = next;
      _focusModelId = null;
    });
    _persistState();
  }

  @override
  Widget build(BuildContext context) {
    final media = _isMediaCategory(_activeCategory);
    final kind = _kindOf(_activeCategory);
    // A media model's tab carries what it made last: the words it was asked, while it is made and once it is.
    TickerItem mediaRow(ModelDef d) {
      final c = _made.where((c) => c.model == d.id).firstOrNull;
      return TickerItem(
        modelDef: d,
        relativeTime: c?.created == null ? '' : _ago(c!.created!),
        summary: c == null ? '' : c.text,
        isStreaming: c?.making ?? false,
        failed: c?.failed ?? false,
        conversation: const [],
      );
    }
    TickerItem rowFor(ModelDef d) => media
        ? mediaRow(d)
        : (_tickerCategory == _activeCategory ? _tickerItems.where((t) => t.modelDef.id == d.id).firstOrNull : null) ??
            TickerItem(modelDef: d, relativeTime: '', summary: '', conversation: const []);
    final roster = ModelRoster.forCategory(_activeCategory);
    // Every model of the category has its tab: the ones switched on lead, the rest follow dimmed.
    final onIds = _onIn(_activeCategory);
    final offIds = {for (final m in roster) if (!onIds.contains(m.id)) m.id};
    final activePills = [
      for (final id in onIds) rowFor(ModelRoster.byId(id)!),
      for (final m in roster) if (offIds.contains(m.id)) rowFor(m),
    ];
    // The latest request in a media category: how many of the models asked have made theirs, and the words.
    final lastMade = _made.where((c) => c.kind == kind).firstOrNull;
    final batch = lastMade == null
        ? const <Creation>[]
        : [
            for (final c in _made)
              if (c.kind == kind && c.text == lastMade.text && (c.created == null || lastMade.created == null || lastMade.created!.difference(c.created!).inSeconds.abs() < 120)) c
          ];
    final isMobile = MediaQuery.of(context).size.width < 768;
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;

    final openId = _focusModelId;
    final TickerItem? openItem = activePills.where((p) => p.modelDef.id == openId).firstOrNull;
    final railVisible = _railVisible;

    // The Law of Bounded Spatial Windows (CONVERSATION_TICKER_SPEC 2.1): nothing runs
    // edge to edge. The ticker window, the prompt and the composer share one centred
    // column, and the environment stays visible framing it on every side.
    // One window for every category: switching categories never moves or resizes it.
    final windowMaxWidth = isMobile ? 244.0 : 420.0;
    final cardWidth = isMobile ? 284.0 : windowMaxWidth;
    final cardMaxHeight = (screenHeight * 0.40).clamp(220.0, 360.0);

    final Widget conversation = openItem == null
        ? const SizedBox.shrink()
        : openItem.modelDef.isMedia
        ? Padding(
            key: ValueKey('made-${openItem.modelDef.id}'),
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
            child: GenerationsPane(
              kind: _kindOf(openItem.modelDef.categories.first),
              model: openItem.modelDef.id,
              aspect: _aspect,
              count: _count,
              onAspect: (a) => setState(() => _aspect = a),
              onCount: (n) => setState(() => _count = n),
              expanded: _mediaExpanded,
              onToggleExpanded: () => setState(() => _mediaExpanded = !_mediaExpanded),
              onRemix: (ref) => _toImageChat(reference: ref),
              refresh: _mediaRefresh,
            ),
          )
        : ConversationView(
            key: ValueKey('conv-${openItem.modelDef.id}'),
            item: openItem,
            fill: true,
            attached: true,
            onClose: () => setState(() => _focusModelId = null),
            onSendReply: (reply, files) => _onSendInlineReply(openItem.modelDef.id, reply, files),
            onOpenBrowser: () => _openBrowserForTab(_browserTabs.length > 1 ? _browserTabs[1].id : 'user_default'),
            onTapMessage: (msg) => setState(() {
              _zoomedMessage = msg;
              _zoomedModelDef = openItem.modelDef;
            }),
            onOpenLocalHistory: () => setState(() => _localHistoryModel = openItem.modelDef),
            onSend: () => _sendText(_conversationText(openItem)),
            onOpen: () => _openTextAsDocument(openItem.modelDef.label, _conversationText(openItem), openItem.modelDef.label),
          );

    // The focused card has no header: the model's name rides in the metadata under
    // each bubble. History and closing live in a quiet footer instead.
    final Widget cardFooter = openItem == null
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 2),
            child: Row(
              children: [
                _cardGlyph(
                  cu.CupertinoIcons.person_crop_circle,
                  'Model Profile',
                  () => setState(() => _localHistoryModel = openItem.modelDef),
                ),
                const Spacer(),
                _cardGlyph(
                  Icons.keyboard_arrow_down_rounded,
                  'Close',
                  () => setState(() => _focusModelId = null),
                ),
              ],
            ),
          );

    // Non-button swipe indicator header inside Ticker (swipe left/right to switch categories; no circular button bubbles).
    // The swipe lives on the header alone, so the response tape below can be panned freely.
    final cats = ModelCategory.values.where((c) => c != ModelCategory.coding).toList();
    final Widget categoryHeader = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 90) _cycleCategory(v < 0 ? 1 : -1);
      },
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.chevron_left_rounded, size: 15, color: VColors.textTertiary),
          const SizedBox(width: 8),
          Text(
            _categoryLabel(_activeCategory),
            style: VType.callout(weight: FontWeight.w600),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final c in cats)
                AnimatedContainer(
                  duration: VMotion.fast,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  width: c == _activeCategory ? 12 : 4,
                  height: 4,
                  decoration: BoxDecoration(
                    color: c == _activeCategory ? VColors.textPrimary : const Color(0x47FFFFFF),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right_rounded, size: 15, color: VColors.textTertiary),
        ],
        ),
      ),
    );

    // Pinned user prompt floating above the ticker window as the reference point for all responses.
    final Widget pinnedPrompt = _currentPrompt.trim().isEmpty || media || _tickerCategory != _activeCategory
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
                  _zoomedModelDef = activePills.isNotEmpty ? activePills.first.modelDef : ModelRoster.allModels.first;
                } else {
                  _isComposerSummoned = true;
                }
              }),
              child: VGlass(
                material: VMaterial.prompt,
                radius: VRadius.full,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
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
                        style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w500),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

    // The ticker's strip: category swipe indicator, the pinned consensus, a hairline,
    // and the response tape — one tab per chosen model, each carrying that model's
    // complete one-line summary. No model list, no duplicated rows.
    final Widget rows = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        categoryHeader,
        // The line under the header: the consensus for a text category whose answers the ticker holds, or for a
        // media category, how many of the models asked have made theirs. Its place is kept in every category, empty
        // or not, so the window is the same height whichever category is on screen and never jumps on a switch.
        AnimatedSize(
          duration: VMotion.base,
          curve: Curves.easeOutCubic,
          alignment: Alignment.bottomCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 260),
              layoutBuilder: (cur, prev) => Stack(alignment: Alignment.bottomCenter, children: [...prev, if (cur != null) cur]),
              child: KeyedSubtree(
                key: ValueKey('slot-${_activeCategory.name}'),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (!media &&
                      _tickerCategory == _activeCategory &&
                      _tickerItems.isNotEmpty &&
                      (_isConsensusGenerating || _consensusSummary.trim().isNotEmpty || RegExp(r'^\d+\s*/\s*\d+$').hasMatch(_consensusRatio.replaceAll('Consensus', '').trim()))) ...[
                    ConsensusRow(
                      agreementRatio: _consensusRatio,
                      summary: _consensusSummary,
                      isGenerating: _isConsensusGenerating,
                      onTap: () => setState(() => _activeDrawer = 'consensus'),
                    ),
                    const TickerDivider(),
                  ] else if (media && batch.isNotEmpty) ...[
                    ConsensusRow(
                      agreementRatio: batch.any((c) => c.making) ? '' : '${batch.where((c) => c.status == 'done').length}/${batch.length}',
                      summary: lastMade!.text,
                      isGenerating: batch.any((c) => c.making),
                      onTap: () => _focusModel((batch.firstWhere((c) => c.status == 'done', orElse: () => batch.first)).model),
                    ),
                    const TickerDivider(),
                  ],
                ]),
              ),
            ),
          ),
        ),
        // Switching category crossfades the tape in place: same height, same spot, nothing moves.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (current, previous) => Stack(alignment: Alignment.centerLeft, children: [...previous, if (current != null) current]),
          child: TickerTabs(
          key: ValueKey('tape-${_activeCategory.name}'),
          items: activePills,
          focusedId: openId,
          // The tape scrolls: a tab may be wider than the window, so a summary is
          // never cut short to fit (R10).
          maxTabWidth: isMobile ? 460.0 : windowMaxWidth - 20,
          mutedIds: offIds,
          // A tab with nothing to open shows the model's profile instead.
          onSelect: (item) => (item.conversation.isEmpty && item.summary.isEmpty && !item.isStreaming)
              ? setState(() => _localHistoryModel = item.modelDef)
              : _focusModel(item.modelDef.id),
          onProfile: (item) => setState(() => _localHistoryModel = item.modelDef),
          onToggle: (item) => _toggleModel(item.modelDef.id),
          emptyText: roster.isEmpty ? 'No ${_categoryLabel(_activeCategory)} Models Configured' : null,
          ),
        ),
      ],
    );

    if (ThemeBlurCache.instance.activeAssetPath != _currentTheme.assetPath) {
      ThemeBlurCache.instance.setActiveTheme(_currentTheme);
    }
    final desktopSurfaceLeft = isMobile ? 0.0 : (_isMobileSideNavOpen ? 240.0 : 0.0);

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // ================= PLANE 0: BACKGROUND WALLPAPER =================
          Positioned.fill(
            child: ThemeLivingBackdrop(
              theme: _currentTheme,
              preferVideo: true,
              builderAmbient: _activeDrawer == 'premium' && _locked(_currentTheme),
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
            // 84 leaves the dock floating detached below the window, clear of it.
            bottom: 84,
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
              final restingEnabled = restingVisible && _activeOverlay == null && _localHistoryModel == null && _zoomedMessage == null;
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
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: windowMaxWidth),
                                child: pinnedPrompt,
                              ),
                              // The focused conversation rises out of the tape on a spring.
                              FocusCard(
                                open: openItem != null,
                                width: cardWidth,
                                maxHeight: cardMaxHeight,
                                footer: cardFooter,
                                child: conversation,
                              ),
                              SizedBox(
                                width: windowMaxWidth,
                                child: VGlass(
                                  radius: VRadius.card,
                                  material: VMaterial.resting,
                                  padding: const EdgeInsets.all(VSpace.sm),
                                  child: rows,
                                ),
                              ),
                              // The focused card carries its own composer, so the global one steps aside.
                              SizedBox(
                                height: openItem != null ? 0 : 56,
                                child: openItem != null
                                    ? const SizedBox.shrink()
                                    : Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child: ConstrainedBox(
                                          constraints: BoxConstraints(maxWidth: windowMaxWidth),
                                          child: FloatingPrompt(
                                            summoned: _isComposerSummoned,
                                            busy: _busy,
                                            mode: _mode,
                                            incognito: _incognito,
                                            onMode: (m) => setState(() => _mode = m),
                                            onIncognito: (v) {
                                              setState(() => _incognito = v);
                                              _persistState();
                                            },
                                            onSubmitPrompt: (text, files) => _onSendPrompt(text, files),
                                            voice: _voiceChat ? _voicePhase : null,
                                            onVoiceChat: _setVoiceChat,
                                            onMic: _onMic,
                                            onSummon: () => setState(() {
                                              _closeAllPanes();
                                              _isComposerSummoned = true;
                                            }),
                                            onTuck: () => setState(() => _isComposerSummoned = false),
                                          ),
                                        ),
                                      ),
                              ),
                            ],
                          ),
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
              (_activeDrawer == 'smartgen' || _activeDrawer == 'market' || _activeDrawer == 'files' || _activeDrawer == 'documents'))
            const Positioned.fill(child: VScrim()),

          if (_mountedSurfaces.contains('smartgen') || _activeDrawer == 'smartgen')
            Positioned(
              left: desktopSurfaceLeft,
              right: 0,
              top: 0,
              bottom: 72,
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'smartgen',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen && _activeDrawer == 'smartgen' && _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: SmartGenMemexPane(
                      onClose: () => _requestSwitchSurface(null),
                      viewMode: _smartGenView,
                      onViewModeChanged: (v) => setState(() => _smartGenView = v),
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
                  enabled: !_browserOpen && _activeDrawer == 'market' && _activeOverlay == null,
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
                  enabled: !_browserOpen && _activeDrawer == 'files' && _activeOverlay == null,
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

          if (_mountedSurfaces.contains('documents') || _activeDrawer == 'documents')
            Positioned(
              left: desktopSurfaceLeft,
              right: 0,
              top: 0,
              bottom: 72,
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'documents',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen && _activeDrawer == 'documents' && _activeOverlay == null,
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
                  enabled: !_browserOpen && _activeDrawer == 'themes' && _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: WindowlessThemeScroller(
                      currentTheme: _currentTheme,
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

          if (_mountedSurfaces.contains('premium') || _activeDrawer == 'premium')
            Positioned.fill(
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'premium',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen && _activeDrawer == 'premium' && _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onVerticalDragEnd: (d) {
                        if ((d.primaryVelocity ?? 0) > 300) {
                          setState(() {
                            if (_locked(_currentTheme)) _currentTheme = _savedThemeBeforePreview;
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
                        onPreviewTheme: (theme) => setState(() {
                          _currentTheme = theme;
                        }),
                        onClose: () => setState(() {
                          if (_locked(_currentTheme)) {
                            _currentTheme = _savedThemeBeforePreview;
                          }
                          _activeDrawer = null;
                        }),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          if (_mountedSurfaces.contains('consensus') || _activeDrawer == 'consensus')
            Positioned.fill(
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'consensus',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen && _activeDrawer == 'consensus' && _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: ConsensusWebView(
                      job: _currentJobId == null ? null : _jobsById[_currentJobId],
                      onClose: () => setState(() => _activeDrawer = null),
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
                            final idx = _browserTabs.indexWhere((t) => t.id == updated.id);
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
              child: ModelProfileCard(
                model: _localHistoryModel!,
                record: _recordOf(_localHistoryModel!),
                stars: _ratings[_localHistoryModel!.id] ?? 0,
                onRate: (n) async {
                  final id = _localHistoryModel!.id;
                  setState(() => _ratings = {..._ratings, id: n});
                  final saved = await ColliderApi.instance.rate(id, n);
                  if (saved != null && mounted) setState(() => _ratings = saved);
                },
                sessions: _localHistoryModel!.isMedia
                    ? [
                        for (final c in _made)
                          if (c.model == _localHistoryModel!.id)
                            ConversationHistorySession(
                              id: c.id,
                              title: c.text,
                              targetModelId: c.model,
                              relativeTime: c.created == null ? '' : _ago(c.created!),
                              timestamp: c.created ?? DateTime.now(),
                              summary: c.status,
                              messages: const [],
                            ),
                      ]
                    : _localHistorySessions[_localHistoryModel!.id] ?? const [],
                onSelectSession: (sess) {
                  if (_localHistoryModel!.isMedia) {
                    final id = _localHistoryModel!.id;
                    setState(() {
                      _localHistoryModel = null;
                      _focusModelId = id;
                    });
                  } else {
                    _loadAndExpandSession(sess);
                  }
                },
                onClose: () => setState(() => _localHistoryModel = null),
              ),
            ),

          if (_zoomedMessage != null && _zoomedModelDef != null && _zoomedMessage!.sender == 'model' && _currentSources.isNotEmpty)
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
                onOpen: () => _openTextAsDocument(_zoomedModelDef!.label, _zoomedMessage!.text, _zoomedModelDef!.label),
              ),
            ),

          // ================= PLANE 4: LIGHTWEIGHT NON-TAKEOVER OVERLAYS (Exempt from hiding active layer per R60) =================
          // Overlays stack: the ones beneath stay mounted and visible behind
          // the top one, and closing the top restores them.
          for (final under in _overlayStack.reversed) _overlayPane(under),
          if (_activeOverlay != null && _activeOverlay != 'launch') _overlayPane(_activeOverlay!),

          // ================= PLANE 3: CONTEXTUAL SIDE NAV (Always anchored on left edge; never pushes ticker) =================
          if (isMobile) ...[
            if (_isMobileSideNavOpen && railVisible)
              Positioned.fill(
                child: VScrim(soft: true, onTap: () => setState(() => _isMobileSideNavOpen = false)),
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
          // Contextual visibility (R32/R95/R98): the audio control appears only when an
          // audio session exists (playing, or paused after playback) and never covers
          // the Premium Theme Market's full-bleed stage.
          if (_activeDrawer != 'premium')
            ListenableBuilder(
              listenable: MusicPlayer.instance,
              builder: (context, _) {
                final audio = MusicPlayer.instance;
                if (audio.index == null && !audio.playing) return const SizedBox.shrink();
                final size = MediaQuery.of(context).size;
                final pos = _musicPos ?? Offset((size.width - 308) / 2, 16);
                return Positioned(
                  left: pos.dx,
                  top: pos.dy,
                  child: GestureDetector(
                    onPanUpdate: (d) => setState(() {
                      final n = (_musicPos ?? pos) + d.delta;
                      _musicPos = Offset(n.dx.clamp(0.0, size.width - 120), n.dy.clamp(0.0, size.height - 60));
                    }),
                    child: MusicWidget(onOpenLibrary: _openMusic),
                  ),
                );
              },
            ),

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
                    if (_browserOpen || _activeOverlay != null || _activeDrawer != null) {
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

          // ================= THE LAUNCH CONFIGURATOR: above the dock, above everything =================
          if (_activeOverlay == 'launch') _overlayPane('launch'),
        ],
      ),
    );
  }
}
