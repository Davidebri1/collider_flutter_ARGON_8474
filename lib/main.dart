import 'dart:ui' show PointerDeviceKind;
import 'package:material_ui/material_ui.dart' hide GlobalMaterialLocalizations, ThemeMode;
import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter/services.dart';
import 'core/vision/app_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'core/thinking/thinking_settings.dart';
import 'core/ui/failure_notice.dart';
import 'core/ui/overlay_reveal.dart';
import 'features/split_view/models/synced_split_controller.dart';
import 'features/split_view/screens/synced_split_control_room.dart';
import 'core/theme/spatial_theme.dart';
import 'features/browser/models/browser_model.dart';

import 'core/vision/vision_kit.dart' hide GlobalCupertinoLocalizations;
import 'core/lifecycle/surface_lifecycle.dart';
import 'core/api/collider_api.dart';
import 'features/music/music_widget.dart';
import 'core/audio/music_player.dart';
import 'models/model_def.dart';
import 'models/theme_def.dart';
import 'models/ticker_item.dart';
import 'features/ticker/widgets/model_pill.dart';
import 'features/ticker/widgets/consensus_row.dart';
import 'features/ticker/widgets/conversation_view.dart';
import 'features/ticker/widgets/message_zoom_overlay.dart';
import 'features/ticker/widgets/research_outputs.dart';
import 'features/ticker/widgets/local_history_pane.dart';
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
import 'core/media/theme_blur_layer.dart';
import 'core/media/premium_theme_market.dart';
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
  PremiumThemeMarket.instance.init();
  await MediaBlur.load();
  ConsensusWebView.preload();
  SmartGenStore.instance.load();
  await AccountStore.load();
  await Drafts.load();
  runApp(const ConveneApp());
}

class NoScrollbarsScrollBehavior extends MaterialScrollBehavior {
  const NoScrollbarsScrollBehavior();

  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) => child;

  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch,
        PointerDeviceKind.mouse,
        PointerDeviceKind.stylus,
        PointerDeviceKind.trackpad,
      };
}

class ConveneApp extends StatelessWidget {
  const ConveneApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ShadApp.custom(
      themeMode: ThemeMode.dark,
      darkTheme: SpatialShadTheme.buildShadTheme(),
      appBuilder: (context) => MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
        title: 'Convene',
        debugShowCheckedModeBanner: false,
        scrollBehavior: const NoScrollbarsScrollBehavior(),
        theme: ThemeData.dark(useMaterial3: true).copyWith(
          scaffoldBackgroundColor: const Color(0xFF07080B),
          textTheme: ThemeData.dark().textTheme.apply(fontFamily: AppFonts.instrumentSans),
          scrollbarTheme: const ScrollbarThemeData(
            thumbVisibility: WidgetStatePropertyAll(false),
            trackVisibility: WidgetStatePropertyAll(false),
            thickness: WidgetStatePropertyAll(0),
            radius: Radius.zero,
          ),
        ),
        builder: (context, child) => MaterialUiCompatibilityBridge(
          child: DefaultAssetBundle(
            bundle: ThemeMediaAssetBundle.instance,
            child: ShadToaster(
              child: ScrollConfiguration(
                behavior: const NoScrollbarsScrollBehavior(),
                child: child!,
              ),
            ),
          ),
        ),
        home: const ConveneHomeScreen(),
      ),
    );
  }
}

class ConveneHomeScreen extends StatefulWidget {
  const ConveneHomeScreen({super.key});

  @override
  State<ConveneHomeScreen> createState() => _ConveneHomeScreenState();
}

typedef ColliderApp = ConveneApp;
typedef ColliderHomeScreen = ConveneHomeScreen;

class _ConveneHomeScreenState extends State<ConveneHomeScreen> with WidgetsBindingObserver {
  WallpaperTheme _currentTheme = WallpaperCatalog.defaultTheme;
  WallpaperTheme _savedThemeBeforePreview = WallpaperCatalog.defaultTheme;

  final List<String> _selectedModelIds = [
    'nvidia/nemotron-3.5-lightning-30b-a3b',
    'nvidia/nemotron-3-ultra-550b-a55b',
    'nvidia/nemotron-3-super-120b-a12b',
    'z-ai/glm-5.3',
    'google/gemma-4-31b-it',
    'Cloudflare:@cf/black-forest-labs/flux-2-dev',
  ];

  ModelCategory _activeCategory = ModelCategory.general;
  String _aspect = '9:16';
  int _count = 4;
  bool _mediaExpanded = false;
  int _mediaRefresh = 0;

  String? _activeDrawer;
  String? _activeOverlay;
  bool _isSplitView = false;

  /// The control room stays mounted through its exit, so it never teleports away.
  bool _exitingSplit = false;
  bool _historyAutoFocusSearch = false;
  final Set<String> _mountedSurfaces = {};
  ModelDef? _localHistoryModel;
  TickerMessage? _zoomedMessage;
  ModelDef? _zoomedModelDef;
  final Set<String> _expandedModelIds = {};
  bool _isComposerSummoned = true;
  bool _isMobileSideNavOpen = false;
  String _currentPrompt = '';

  String _consensusRatio = 'Consensus';
  String _consensusSummary = '';
  List<List<String>> _consensusGroups = const [];
  Map<String, String> _consensusEssences = const {};
  bool _isConsensusGenerating = false;

  AskMode _mode = AskMode.chat;
  bool _incognito = false;
  bool _autosave = true;
  bool _busy = false;
  DateTime? _promptTime;
  final Map<String, JobState> _jobsById = {};
  String? _currentJobId;
  Offset? _musicPos;
  bool _draggingMusic = false;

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

  /// Auto-generates a clean, concise 4-7 word conversation title from a prompt.
  static String _autoTitle(String rawPrompt) {
    final cleaned = rawPrompt
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .replaceAll(RegExp(r'[#*_`~>\[\]]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return 'New Conversation';
    final words = cleaned.split(' ');
    if (words.length <= 6 && cleaned.length <= 44) {
      return cleaned[0].toUpperCase() + cleaned.substring(1);
    }
    final short = words.take(6).join(' ').replaceAll(RegExp(r'[,:;.\-!?]+$'), '');
    return short.isEmpty ? 'New Conversation' : '${short[0].toUpperCase()}${short.substring(1)}';
  }

  /// The rail ornament shows on the resting canvas and durable work surfaces.
  bool get _railVisible {
    if (_localHistoryModel != null || _zoomedMessage != null || _browserOpen) return false;
    if (_activeOverlay == 'settings' || _activeOverlay == 'upgrade' || _activeOverlay == 'apps') return false;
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
    WidgetsBinding.instance.addObserver(this);
    final launchDrawer = Uri.base.queryParameters['drawer'] ??
        const String.fromEnvironment('COLLIDER_SCREEN').trim();
    if (launchDrawer.isNotEmpty) {
      _openSurfaceByName(launchDrawer, Uri.base.queryParameters['sub']);
    }
    if (Uri.base.queryParameters['composer'] == '1') _isComposerSummoned = true;
    if (Uri.base.queryParameters['rail'] == '1') _isMobileSideNavOpen = true;
    if (Uri.base.queryParameters['view'] != null) _smartGenView = Uri.base.queryParameters['view']!;
    _initializeTickerItems();
    _initializeHistorySessions();
    _initializeBrowserTabs();
    // Every model reasons at high until the reader says otherwise.
    ThinkingSettings.instance.load();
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
      if (_tickerItems.isNotEmpty) _expandedModelIds.add(_tickerItems.first.modelDef.id);
    }
    if (qp['browser'] == '1') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openBrowserForTab('user_default'));
    }
    if (qp['split'] == '1') _isSplitView = true;
  }

  /// Opens a named surface straight away, so a test can land on one screen
  /// without walking there by hand. The web build reaches this through the URL
  /// query (?drawer=market); a native build through --dart-define=COLLIDER_SCREEN=market.
  void _openSurfaceByName(String name, String? sub) {
    if (name == 'browser') {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openBrowserForTab('user_default'));
      return;
    }
    if (name == 'split') {
      _isSplitView = true;
      return;
    }
    if (name == 'premium' || (name == 'market' && sub == 'themes')) {
      _activeDrawer = 'premium';
      _mountedSurfaces.add('premium');
    } else if (name == 'music') {
      _activeDrawer = 'files';
      _filesPlace = 'music';
      _mountedSurfaces.add('files');
    } else if (const {'apps', 'settings', 'history', 'upgrade'}.contains(name)) {
      _activeOverlay = name;
    } else {
      _activeDrawer = name;
      _mountedSurfaces.add(name);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    SurfaceLifecycle.setAppFocused(state == AppLifecycleState.resumed);
  }

  void _initializeTickerItems() {
    _tickerItems = [];
  }

  String _ago(DateTime t) {
    final cleanT = t.year < 2020
        ? (t.millisecondsSinceEpoch > 1000000000
            ? DateTime.fromMillisecondsSinceEpoch(t.millisecondsSinceEpoch * 1000)
            : DateTime.now())
        : t;
    final d = DateTime.now().difference(cleanT);
    if (d.inMinutes < 1) return 'just now';
    if (d.inHours < 1) return '${d.inMinutes}m ago';
    if (d.inDays < 1) return '${d.inHours}h ago';
    if (d.inDays == 1) return 'Yesterday';
    if (d.inDays > 365) return 'just now';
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
    // The market is not part of the boot. The roster and everything else start at once; the saved
    // wallpaper is applied from whatever the market already has, and again when it answers.
    void applySavedTheme() {
      final savedThemeId = prefs.getString(_kThemeId);
      final saved = savedThemeId == null
          ? null
          : WallpaperCatalog.allThemes.where((t) => t.id == savedThemeId).firstOrNull;
      // The saved wallpaper is gone (the bucket was emptied) or there never was one. Once the
      // market has answered, the app opens on the first wallpaper it holds rather than on nothing.
      final theme = saved ?? (PremiumThemeMarket.instance.loaded ? WallpaperCatalog.defaultTheme : null);
      if (theme != null && theme.id != _currentTheme.id && mounted) {
        setState(() {
          _currentTheme = theme;
          _savedThemeBeforePreview = theme;
        });
      }
      if (PremiumThemeMarket.instance.loaded || PremiumThemeMarket.instance.failed) {
        PremiumThemeMarket.instance.removeListener(applySavedTheme);
      }
    }

    PremiumThemeMarket.instance.addListener(applySavedTheme);
    applySavedTheme();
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
    final savedModels = prefs.getStringList(_kSelectedModels);
    final validRosterIds = {for (final m in ModelRoster.allModels) m.id};
    final seen = <String>{};
    final live = <String>[
      for (final m in ModelRoster.allModels.where((m) => !m.isMedia))
        if (seen.add(m.desc)) m.id,
    ];
    final validSaved = savedModels?.where((id) => validRosterIds.contains(id)).toList() ?? const <String>[];
    setState(() {
      if (validSaved.isNotEmpty) {
        _selectedModelIds
          ..clear()
          ..addAll(validSaved.take(8));
      } else {
        _selectedModelIds
          ..clear()
          ..addAll(live.take(5))
          ..addAll(ModelRoster.forCategory(ModelCategory.image).take(1).map((m) => m.id));
      }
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
        if (qp['expand'] == '1') _expandedModelIds.add(_tickerItems.first.modelDef.id);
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
            title: _autoTitle(j.prompt),
            targetModelId: mid,
            relativeTime: _ago(j.created),
            timestamp: j.created,
            summary: r.line.isNotEmpty ? r.line : r.essence,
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
      title: _autoTitle(j.prompt),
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
      final rawSummary = r.status == 'error'
          ? ''
          : (r.line.isNotEmpty
              ? r.line
              : (r.essence.isNotEmpty ? _plain(r.essence) : _firstSentence(r.text)));
      final prevSummary = prev.isNotEmpty && prev.first.summary.trim().isNotEmpty ? prev.first.summary : '';
      final histSummary = _localHistorySessions[mid]?.firstOrNull?.summary ?? '';
      final summaryText = rawSummary.trim().isNotEmpty
          ? rawSummary.trim()
          : (prevSummary.isNotEmpty
              ? prevSummary
              : (histSummary.trim().isNotEmpty ? histSummary.trim() : def.desc));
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
          .where((e) => e.value.status == 'done' && e.value.text.isNotEmpty && ModelRoster.byId(e.key) != null)
          .map((e) => e.key)
          .toList();
      if (answeredIds.isNotEmpty) {
        final mediaIds = _selectedModelIds.where((id) => ModelRoster.byId(id)?.isMedia ?? false).toList();
        _selectedModelIds
          ..clear()
          ..addAll(answeredIds)
          ..addAll(mediaIds);
      }
    }
    final c = j.consensus;
    _isConsensusGenerating = !j.done && !restored;
    final answeredCount = j.results.values.where((r) => r.status == 'done' && r.text.isNotEmpty).length;
    _consensusRatio = c.score.isNotEmpty
        ? c.score
        : ((j.done || restored) && answeredCount > 0 ? '$answeredCount/$answeredCount' : 'Consensus');
    _consensusSummary = c.line.isNotEmpty ? c.line : c.summary;
    _consensusGroups = c.groups;
    _consensusEssences = c.essences;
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

  static const _kLightweightOverlays = {'apps', 'settings', 'history', 'upgrade'};

  void _closeAllPanes() {
    if (_isSplitView) _exitingSplit = true;
    _isSplitView = false;
    _activeDrawer = null;
    _activeOverlay = null;
    _historyAutoFocusSearch = false;
    _browserOpen = false;
    _localHistoryModel = null;
    _zoomedMessage = null;
    _zoomedModelDef = null;
    _isMobileSideNavOpen = false;
  }

  void _toggleSplitView() {
    if (_isSplitView) {
      _closeSplitView();
      return;
    }
    setState(() {
      _exitingSplit = false;
      _isSplitView = true;
      _browserOpen = false;
      _activeOverlay = null;
      _activeDrawer = null;
    });
  }

  /// Closes the split control room with motion. The window stays mounted
  /// through its exit, so nothing teleports out of view.
  void _closeSplitView() {
    if (!_isSplitView) return;
    setState(() {
      _exitingSplit = true;
      _isSplitView = false;
    });
  }

  /// A split tab hands its content to the real surface. The control room never
  /// mounts another surface itself.
  void _openSplitFullSurface(SplitContentKind kind) {
    switch (kind) {
      case SplitContentKind.webBrowser:
        _closeSplitView();
        _openBrowserForTab('user_default');
        break;
      case SplitContentKind.fileManager:
        _closeSplitView();
        _openDrawer('files');
        break;
      case SplitContentKind.docProcessor:
        _closeSplitView();
        _openDocument();
        break;
      case SplitContentKind.smartGenBoard:
        _closeSplitView();
        _requestSwitchSurface('smartgen');
        break;
      case SplitContentKind.mediaPlayer:
        _closeSplitView();
        _openMusic();
        break;
      case SplitContentKind.newsApp:
        _closeSplitView();
        _requestSwitchSurface(null);
        break;
      case SplitContentKind.blankChooser:
        break;
    }
  }

  void _requestSwitchSurface(String? targetDrawer) {
    _proceedSwitchSurface(targetDrawer);
  }

  void _proceedSwitchSurface(String? targetDrawer) {
    if (targetDrawer != null && _kLightweightOverlays.contains(targetDrawer)) {
      setState(() {
        _activeOverlay = (_activeOverlay == targetDrawer) ? null : targetDrawer;
      });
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

  void _openDrawer(String drawer, {bool focusSearch = false}) {
    if (_kLightweightOverlays.contains(drawer)) {
      setState(() {
        if (_activeOverlay == drawer && _historyAutoFocusSearch == focusSearch) {
          _activeOverlay = null;
          _historyAutoFocusSearch = false;
        } else {
          _activeOverlay = drawer;
          _historyAutoFocusSearch = focusSearch;
        }
      });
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
      // Every wallpaper carries its own five songs; the market's own files may carry none.
      final withTracks = WallpaperCatalog.themes.where((t) => t.tracks.isNotEmpty).firstOrNull;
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

  void _openPurchasedMusic() {
    _ensureMusicQueue();
    _filesPlace = 'purchased';
    _requestSwitchSurface('files');
  }

  void _openHomeComposer() {
    setState(() {
      _closeAllPanes();
      _isComposerSummoned = true;
    });
  }

  void _toggleComposer() {
    setState(() {
      _closeAllPanes();
      _expandedModelIds.clear();
      _isComposerSummoned = !_isComposerSummoned;
    });
  }

  void _newConversation() {
    setState(() {
      _closeAllPanes();
      _expandedModelIds.clear();
      _currentJobId = null;
      _currentPrompt = '';
      _tickerItems = [];
      _consensusRatio = 'Consensus';
      _consensusSummary = '';
      _consensusGroups = const [];
      _consensusEssences = const {};
      _isConsensusGenerating = false;
      _isComposerSummoned = true;
    });
  }

  void _onTogglePill(String id) {
    final opening = !_expandedModelIds.contains(id);
    setState(() {
      _expandedModelIds.clear();
      if (opening) _expandedModelIds.add(id);
    });
    if (opening) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = _openKey.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
            alignment: 0.0,
          );
        }
      });
    }
  }

  final GlobalKey _openKey = GlobalKey();
  final ScrollController _tickerScrollController = ScrollController();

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
      _expandedModelIds.clear();
    });
    _openDocument(f.url, f.name);
  }

  Future<void> _onSendInlineReply(String modelId, String text, [List<String> files = const []]) async {
    final idx = _tickerItems.indexWhere((it) => it.modelDef.id == modelId);
    if (idx == -1 || text.trim().isEmpty) return;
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

  Future<void> _onSendImage(String prompt, [List<String> files = const []]) async {
    var models = _selectedModelIds.where((id) => ModelRoster.byId(id)?.categories.contains(ModelCategory.image) ?? false).toList();
    if (models.isEmpty) models = ModelRoster.forCategory(ModelCategory.image).take(1).map((m) => m.id).toList();
    if (models.isEmpty) return;
    final refs = [for (final f in files) f.contains('/') ? f : 'uploaded/$f'];
    setState(() => _isComposerSummoned = false);
    for (final m in models) {
      await ColliderApi.instance.make(prompt, 'image', model: m, references: refs, aspect: _aspect, count: _count);
    }
    if (mounted) setState(() => _mediaRefresh++);
  }

  void _toImageChat({String? text, String? reference}) {
    _requestSwitchSurface(null);
    setState(() {
      _activeCategory = ModelCategory.image;
      _isComposerSummoned = reference != null;
    });
    if (reference != null) FloatingPrompt.attach.value = reference;
    if (text != null) _onSendImage(text);
  }

  Future<void> _onSendPrompt(String prompt, [List<String> files = const []]) async {
    if (_activeCategory == ModelCategory.image) return _onSendImage(prompt, files);
    final models = _selectedModelIds.where((id) {
      final d = ModelRoster.byId(id);
      return d != null && !d.isMedia;
    }).toList();
    if (models.isEmpty) return;
    final now = DateTime.now();
    final continuingSessionId = (_tickerItems.isNotEmpty && _currentJobId != null) ? _currentJobId : null;
    final prevConvByModel = <String, List<TickerMessage>>{
      for (final t in _tickerItems) t.modelDef.id: List<TickerMessage>.from(t.conversation),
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
      _consensusGroups = const [];
      _consensusEssences = const {};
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
    // Do not commandeer the ticker scroll on send. The user's scroll position is
    // theirs; new replies appear in place and the newest reply anchors itself.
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
      _consensusGroups = const [];
      _consensusEssences = const {};
        _tickerItems = [for (final t in _tickerItems) t.copyWith(isStreaming: false, summary: '')];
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
        _expandedModelIds.clear();
        final targetId = session.targetModelId ?? (_tickerItems.isNotEmpty ? _tickerItems.first.modelDef.id : null);
        if (targetId != null) {
          final targetDef = ModelRoster.byId(targetId);
          if (targetDef != null && !targetDef.categories.contains(_activeCategory) && targetDef.categories.isNotEmpty) {
            _activeCategory = targetDef.categories.first;
          }
          _expandedModelIds.add(targetId);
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

      _expandedModelIds.clear();
      _expandedModelIds.add(targetId);
    });
  }

  bool _browserOpen = false;
  bool _browserEverOpened = false;
  String _browserInitialTabId = 'user_default';

  List<Map<String, dynamic>> get _currentSources => _jobsById[_currentJobId]?.sources ?? const [];

  /// The mode the current answer was asked in. Each searching mode has its own
  /// output window, so the mode decides what the reader sees.
  AskMode get _currentJobMode {
    final wire = _jobsById[_currentJobId]?.mode ?? AskMode.chat.wire;
    return AskMode.values.firstWhere((m) => m.wire == wire, orElse: () => AskMode.chat);
  }

  void _openBrowserForTab(String tabId) {
    setState(() {
      _activeOverlay = null;
      _browserInitialTabId = tabId;
      _browserEverOpened = true;
      _browserOpen = true;
    });
  }

  bool _locked(WallpaperTheme t) => ThemePackStore.instance.priceFor(t) != null && !ThemePackStore.instance.isUnlocked(t.id);

  Widget _buildSideNav({required bool isMobile}) {
    final surface = _currentActiveSurface;
    final String? railKey = switch (surface) {
      ActiveWorkSurface.chat => _activeOverlay == 'history'
          ? (_historyAutoFocusSearch ? 'search' : 'history')
          : (_isMobileSideNavOpen ? _chatSection : null),
      ActiveWorkSurface.smartgen => _smartGenView,
      ActiveWorkSurface.market => _marketCategory,
      ActiveWorkSurface.themes => _activeDrawer == 'premium' ? 'premium' : 'gallery',
      ActiveWorkSurface.browser => null,
      ActiveWorkSurface.files => _filesCategory,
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
                  _openDrawer('history', focusSearch: false);
                } else if (key == 'search') {
                  _openDrawer('history', focusSearch: true);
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
                if (key == 'music') {
                  _openMusic();
                } else {
                  setState(() {
                    _isMobileSideNavOpen = false;
                    _themeSection = key;
                    _activeDrawer = key == 'gallery' ? 'themes' : key;
                  });
                }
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
            activeCategory: _activeCategory,
            selectedModelIds: _selectedModelIds,
            localHistory: _localHistorySessions,
            globalHistory: _globalHistorySessions,
            consensusRatio: _consensusRatio,
            consensusSummary: _consensusSummary,
            expandedModelId: _expandedModelIds.isNotEmpty ? _expandedModelIds.first : null,
            chatSection: _chatSection,
            onClose: () => setState(() => _isMobileSideNavOpen = false),
            onSelectCategory: (cat) => setState(() => _activeCategory = cat),
            onToggleModel: (modelId) {
              setState(() {
                if (_selectedModelIds.contains(modelId)) {
                  if (_selectedModelIds.length > 1) {
                    _selectedModelIds.remove(modelId);
                  }
                } else {
                  if (_selectedModelIds.length < 9) {
                    _selectedModelIds.add(modelId);
                  }
                }
              });
            },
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

  /// Selects a model, or removes it (one stays selected; nine at most), and persists selection.
  void _toggleModel(String id) {
    final validIds = {for (final m in ModelRoster.allModels) m.id};
    setState(() {
      _selectedModelIds.removeWhere((x) => !validIds.contains(x));
      if (_selectedModelIds.contains(id)) {
        final activeInCurrentCat = _selectedModelIds
            .where((x) => ModelRoster.byId(x)?.categories.contains(_activeCategory) ?? false)
            .length;
        if (activeInCurrentCat > 1 || _selectedModelIds.length > 1) {
          _selectedModelIds.remove(id);
          _expandedModelIds.remove(id);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              duration: Duration(milliseconds: 1400),
              behavior: SnackBarBehavior.floating,
              content: Text('At least 1 model remains active'),
            ),
          );
        }
      } else {
        if (_selectedModelIds.length >= 9) {
          // Drop oldest model from another category or oldest non-pinned so activation never silently fails
          final removable = _selectedModelIds.firstWhere(
            (x) => !(ModelRoster.byId(x)?.categories.contains(_activeCategory) ?? false),
            orElse: () => _selectedModelIds.first,
          );
          _selectedModelIds.remove(removable);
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
    const cats = ModelCategory.values;
    final idx = cats.indexOf(_activeCategory);
    final next = cats[(idx + delta + cats.length) % cats.length];
    setState(() {
      _activeCategory = next;
      _expandedModelIds.clear();
    });
    _persistState();
  }

  @override
  Widget build(BuildContext context) {
    // One authority for surface ownership. Every route in and out of a work
    // surface ends in a setState, so deriving it here cannot miss a path.
    final nextSurface = _activeDrawer ?? (_browserOpen ? 'browser' : (_isSplitView ? 'split' : null));
    // The resting canvas is the only place the failure strip belongs: on a work
    // surface it would sit over that surface's own controls.
    final restingCanvas = !_browserOpen && !_isSplitView && _activeOverlay == null && _activeDrawer == null;
    // Wallpaper keeps playing (dimmed/obscured) on Home, the Theme Gallery, the preview
    // pane and the Premium Market � cinematic flair. It pauses + blurs only when a real
    // work surface (smartgen, discover, files, documents, consensus, browser, split) takes over.
    final wallpaperSurfaces = {'premium', 'themes'};
    final nextMediaPaused = nextSurface != null && !wallpaperSurfaces.contains(nextSurface);
    final nextOverlayCovering = _activeOverlay != null || _localHistoryModel != null || _zoomedMessage != null;
    if (SurfaceLifecycle.active.value != nextSurface) {
      WidgetsBinding.instance.addPostFrameCallback((_) => SurfaceLifecycle.setActive(nextSurface));
    }
    if (SurfaceLifecycle.mediaPaused.value != nextMediaPaused) {
      WidgetsBinding.instance.addPostFrameCallback((_) => SurfaceLifecycle.setMediaPaused(nextMediaPaused));
    }
    if (SurfaceLifecycle.overlayCovering.value != nextOverlayCovering) {
      WidgetsBinding.instance.addPostFrameCallback((_) => SurfaceLifecycle.setOverlayCovering(nextOverlayCovering));
    }
    TickerItem rowFor(ModelDef d) {
      final hit = _tickerItems.where((t) => t.modelDef.id == d.id).firstOrNull;
      final hist = _localHistorySessions[d.id]?.firstOrNull;
      final fallbackSummary = (hist != null && hist.summary.trim().isNotEmpty) ? hist.summary.trim() : d.desc;
      if (hit != null) {
        return hit.summary.trim().isNotEmpty ? hit : hit.copyWith(summary: fallbackSummary);
      }
      return TickerItem(
        modelDef: d,
        relativeTime: hist?.relativeTime ?? '',
        summary: fallbackSummary,
        conversation: hist?.messages ?? const [],
      );
    }
    final roster = ModelRoster.forCategory(_activeCategory);
    var activePills = [
      for (final id in _selectedModelIds)
        if (roster.where((m) => m.id == id).firstOrNull case final d?) rowFor(d),
    ];
    if (activePills.isEmpty && roster.isNotEmpty) {
      activePills = [rowFor(roster.first)];
    }
    final activeIdsInRoster = {for (final p in activePills) p.modelDef.id};
    final idlePills = [for (final m in roster) if (!activeIdsInRoster.contains(m.id)) rowFor(m)];

    final media = _activeCategory == ModelCategory.image;
    final isMobile = MediaQuery.of(context).size.width < 768;

    final openId = _expandedModelIds.isEmpty ? null : _expandedModelIds.first;
    final TickerItem? openItem = [...activePills, ...idlePills].where((p) => p.modelDef.id == openId).firstOrNull;
    final railVisible = _railVisible;
    final autoConversationTitle = _currentPrompt.trim().isNotEmpty ? _autoTitle(_currentPrompt) : null;

    final Widget conversation = openItem == null
        ? const SizedBox.shrink()
        : ConversationView(
            key: ValueKey('conv-${openItem.modelDef.id}'),
            item: openItem,
            conversationTitle: autoConversationTitle,
            fill: true,
            onClose: () => setState(() => _expandedModelIds.clear()),
            onSendReply: (reply, files) => _onSendInlineReply(openItem.modelDef.id, reply, files),
            onOpenBrowser: () {
              BrowserModel.instance.openForModelContext(
                openItem.modelDef.id,
                initialUrl: _browserTabs.length > 1 ? _browserTabs[1].url : null,
                modelName: openItem.modelDef.label,
              );
              _openBrowserForTab(BrowserModel.instance.currentTab.id);
            },
            onTapMessage: (msg) => setState(() {
              _zoomedMessage = msg;
              _zoomedModelDef = openItem.modelDef;
            }),
            onOpenLocalHistory: () => setState(() => _localHistoryModel = openItem.modelDef),
            onSend: () => _sendText(_conversationText(openItem)),
            onOpen: () => _openTextAsDocument(openItem.modelDef.label, _conversationText(openItem), openItem.modelDef.label),
          );

    // Dotless spatial category selector inside Ticker (General, Coding, Image, Video, Music)
    const orderedCats = [
      ModelCategory.general,
      ModelCategory.coding,
      ModelCategory.image,
      ModelCategory.video,
      ModelCategory.audio,
    ];
    final Widget categoryHeader = Padding(
      padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
      child: SizedBox(
        height: 28,
        child: EdgeFade(
          axis: Axis.horizontal,
          fadeHeight: 18,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (int i = 0; i < orderedCats.length; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Builder(builder: (context) {
                    final c = orderedCats[i];
                    final sel = c == _activeCategory;
                    return VPress(
                      onTap: () {
                        if (_activeCategory != c) {
                          setState(() {
                            _activeCategory = c;
                            _expandedModelIds.clear();
                          });
                          _persistState();
                        }
                      },
                      child: AnimatedContainer(
                        duration: VMotion.fast,
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
                        decoration: BoxDecoration(
                          color: sel ? const Color(0x38FFFFFF) : Colors.transparent,
                          borderRadius: BorderRadius.circular(VRadius.full),
                          border: Border.all(
                            color: sel ? const Color(0x66FFFFFF) : Colors.transparent,
                            width: 0.6,
                          ),
                        ),
                        child: Text(
                          _categoryLabel(c),
                          style: VType.caption(
                            color: sel ? Colors.white : VColors.textSecondary,
                            weight: sel ? FontWeight.w600 : FontWeight.w500,
                          ).copyWith(fontSize: 11.0, letterSpacing: -0.1),
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    // Pinned auto-named conversation header floating above the ticker window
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
                  mainAxisAlignment: MainAxisAlignment.center,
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
                        autoConversationTitle ?? _currentPrompt,
                        maxLines: 1,
                        textAlign: TextAlign.center,
                        overflow: TextOverflow.ellipsis,
                        style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );

    final showConsensus = _tickerItems.isNotEmpty && !media && _consensusSummary.trim().isNotEmpty;
    final Widget rows = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        categoryHeader,
        if (showConsensus) ...[
          ConsensusRow(
            agreementRatio: _consensusRatio,
            summary: _consensusSummary,
            isGenerating: _isConsensusGenerating,
            onTap: () => setState(() => _activeDrawer = 'consensus'),
          ),
          const TickerDivider(),
        ],
        Flexible(
          child: EdgeFade(
            axis: Axis.vertical,
            fadeHeight: 24,
            focus: FadeFocus.top,
            child: SingleChildScrollView(
              controller: _tickerScrollController,
              physics: const BouncingScrollPhysics(),
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_consensusGroups.isNotEmpty)
                  ..._consensusGroups.map((group) {
                    final activeInGroup = activePills.where((pp) => group.contains(pp.modelDef.id)).toList();
                    if (activeInGroup.isEmpty) return const SizedBox.shrink();
                    final headerText = (group.isNotEmpty && (_consensusEssences[group.first] ?? '').trim().isNotEmpty)
                        ? _consensusEssences[group.first]!
                        : (activeInGroup.first.summary.trim().isNotEmpty ? activeInGroup.first.summary : '');
                    final groupHasOpen = group.contains(openId);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (headerText.trim().isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: Text(
                                headerText,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w600),
                              ),
                            ),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final mid in group)
                                if (activePills.any((pp) => pp.modelDef.id == mid))
                                  VPress(
                                    onTap: () => _onTogglePill(mid),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: const Color(0x22FFFFFF),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(color: const Color(0x44FFFFFF), width: 0.6),
                                      ),
                                      child: Text(
                                        ModelRoster.byId(mid)?.label ?? mid,
                                        style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w600),
                                      ),
                                    ),
                                  ),
                            ],
                          ),
                          if (groupHasOpen) ...[
                            const SizedBox(height: 6),
                            conversation,
                          ],
                        ],
                      ),
                    );
                  })
                else
                  for (final p in activePills)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: ModelPill(
                        key: p.modelDef.id == openId ? _openKey : ValueKey('on-${p.modelDef.id}'),
                        item: p,
                        isActive: true,
                        isExpanded: p.modelDef.id == openId,
                        compact: false,
                        expandedChild: p.modelDef.id == openId ? conversation : null,
                        onToggleExpand: () => _onTogglePill(p.modelDef.id),
                        onDeactivate: () => _toggleModel(p.modelDef.id),
                      ),
                    ),
                if (idlePills.isNotEmpty) ...[
                  const TickerDivider(),
                  for (final p in idlePills)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: ModelPill(
                        key: p.modelDef.id == openId ? _openKey : ValueKey('off-${p.modelDef.id}'),
                        item: p,
                        isActive: false,
                        isExpanded: p.modelDef.id == openId,
                        compact: false,
                        expandedChild: p.modelDef.id == openId ? conversation : null,
                        onToggleExpand: () => _onTogglePill(p.modelDef.id),
                        onDeactivate: () => _toggleModel(p.modelDef.id),
                      ),
                    ),
                ],
                if (media) ...[
                  const TickerDivider(),
                  SizedBox(
                    height: _mediaExpanded ? 240 : 120,
                    child: GenerationsPane(
                      aspect: _aspect,
                      count: _count,
                      onAspect: (a) => setState(() => _aspect = a),
                      onCount: (n) => setState(() => _count = n),
                      expanded: _mediaExpanded,
                      onToggleExpanded: () => setState(() => _mediaExpanded = !_mediaExpanded),
                      onRemix: (ref) => _toImageChat(reference: ref),
                      refresh: _mediaRefresh,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        ),
      ],
    );

    final desktopSurfaceLeft = isMobile ? 0.0 : (_isMobileSideNavOpen ? 240.0 : 0.0);

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (_zoomedMessage != null) {
            setState(() => _zoomedMessage = null);
            return;
          }
          if (_localHistoryModel != null) {
            setState(() => _localHistoryModel = null);
            return;
          }
          if (_activeOverlay != null) {
            setState(() {
              _activeOverlay = null;
              _historyAutoFocusSearch = false;
            });
            return;
          }
          if (_isSplitView) {
            _closeSplitView();
            return;
          }
          if (_browserOpen) {
            setState(() => _browserOpen = false);
            return;
          }
          if (_isMobileSideNavOpen) {
            setState(() => _isMobileSideNavOpen = false);
            return;
          }
          if (_activeDrawer != null) {
            _requestSwitchSurface(null);
            return;
          }
          if (_expandedModelIds.isNotEmpty) {
            setState(() => _expandedModelIds.clear());
            return;
          }
        },
        const SingleActivator(LogicalKeyboardKey.keyS, alt: true): _toggleSplitView,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: Stack(
            fit: StackFit.expand,
            children: [
              // ================= PLANE 0: BACKGROUND WALLPAPER =================
              Positioned.fill(
                child: ThemeLivingBackdrop(
                  theme: _currentTheme,
                  preferVideo: true,
                ),
              ),

              // ================= PLANE 1: RESTING WORKSPACE =================
              Positioned.fill(
                bottom: 72,
                child: Builder(builder: (context) {
                  final restingVisible = !_browserOpen &&
                      !_isSplitView &&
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
              final windowMaxWidth = isMobile ? (media ? 316.0 : 314.0) : (media ? 520.0 : 440.0);
              final screenH = MediaQuery.of(context).size.height;
              final tickerFixedHeight = (screenH * (isMobile ? 0.34 : 0.38)).clamp(180.0, 380.0);
              final hPadLeft = isMobile ? 56.0 : 12.0;
              return Visibility(
                visible: restingVisible,
                maintainState: true,
                maintainAnimation: true,
                maintainSize: true,
                child: TickerMode(
                  enabled: restingEnabled,
                  child: IgnorePointer(
                    ignoring: !restingEnabled,
                    child: SafeArea(
                      bottom: false,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned(
                            left: hPadLeft,
                            right: 12,
                            bottom: 68,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  ConstrainedBox(
                                    constraints: BoxConstraints(maxWidth: windowMaxWidth),
                                    child: pinnedPrompt,
                                  ),
                                  GestureDetector(
                                    behavior: HitTestBehavior.translucent,
                                    onHorizontalDragEnd: (d) {
                                      final v = d.primaryVelocity ?? 0;
                                      if (v.abs() > 90) _cycleCategory(v < 0 ? 1 : -1);
                                    },
                                    child: ConstrainedBox(
                                      constraints: BoxConstraints(maxWidth: windowMaxWidth),
                                      child: SizedBox(
                                        width: windowMaxWidth,
                                        height: tickerFixedHeight,
                                        child: VGlass(
                                          radius: VRadius.card,
                                          material: VMaterial.resting,
                                          padding: const EdgeInsets.all(VSpace.sm),
                                          child: rows,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          Positioned(
                            left: hPadLeft,
                            right: 12,
                            bottom: 6,
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: isMobile ? 308.0 : 440.0),
                                child: FloatingPrompt(
                                  summoned: _isComposerSummoned,
                                  busy: _busy,
                                  mode: _mode,
                                  incognito: _incognito,
                                  onMode: (m) => setState(() => _mode = m),
                                  thinkingLevel: ThinkingSettings.instance.sharedLevel(_selectedModelIds),
                                  onThinking: (level) => setState(() {
                                    ThinkingSettings.instance.setLevelForAll(_selectedModelIds, level);
                                  }),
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
              );
            }),
          ),

          // ================= PLANE 2: DURABLE WORK SURFACES =================
          if (!_browserOpen &&
              (_activeDrawer == 'smartgen' || _activeDrawer == 'market' || _activeDrawer == 'files' || _activeDrawer == 'documents'))
            Positioned.fill(
              child: VScrim(
                blur: true,
                onTap: () => _requestSwitchSurface(null),
              ),
            ),

          if (_mountedSurfaces.contains('smartgen') || _activeDrawer == 'smartgen')
            Positioned(
              left: desktopSurfaceLeft,
              right: 0,
              top: 56,
              bottom: 68,
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'smartgen',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen && _activeDrawer == 'smartgen' && _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: CallbackShortcuts(
                      bindings: <ShortcutActivator, VoidCallback>{
                        const SingleActivator(LogicalKeyboardKey.escape): () {
                          _requestSwitchSurface(null);
                        },
                      },
                      child: Focus(
                        autofocus: true,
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
              ),
            ),

          if (_mountedSurfaces.contains('market') || _activeDrawer == 'market')
            Positioned(
              left: desktopSurfaceLeft,
              right: 0,
              top: 56,
              bottom: 68,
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
              top: 56,
              bottom: 68,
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
              top: 56,
              bottom: 68,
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
              top: 56,
              bottom: 68,
              child: Visibility(
                visible: !_browserOpen && _activeDrawer == 'themes',
                maintainState: true,
                child: TickerMode(
                  enabled: !_browserOpen && _activeDrawer == 'themes' && _activeOverlay == null,
                  child: IgnorePointer(
                    ignoring: _activeOverlay != null,
                    child: WindowlessThemeScroller(
                      currentTheme: _currentTheme,
                      onLivePreview: (_) {},
                      onConfirmTheme: (theme) {
                        setState(() {
                          _currentTheme = theme;
                          _savedThemeBeforePreview = theme;
                          _activeDrawer = null;
                        });
                        _persistState();
                      },
                      onCancel: () => setState(() {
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

          // ================= SINGLETON IN-APP BROWSER =================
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
                        child: MediaBlur.apply(
                          sigma: 28,
                          scrim: const Color(0x80000000),
                          child: ThemePicture(theme: _currentTheme, adaptiveStageFit: true),
                        ),
                      ),
                      IgnorePointer(
                        ignoring: _draggingMusic,
                        child: InAppBrowserSheet(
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
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // ================= SYNCED SPLIT-VIEW CONTROL ROOM =================
          if (_isSplitView || _exitingSplit)
            Positioned.fill(
              child: OverlayReveal(
                visible: _isSplitView,
                onExited: () {
                  if (!mounted) return;
                  setState(() => _exitingSplit = false);
                },
                child: SyncedSplitControlRoom(
                  animateEntrance: false,
                  onClose: _closeSplitView,
                  onOpenFullSurface: _openSplitFullSurface,
                ),
              ),
            ),

          // Pointer shield during MusicWidget drag so underlying WebViews/iframes never steal pointer capture
          if (_draggingMusic)
            const Positioned.fill(
              child: ColoredBox(color: Colors.transparent),
            ),

          // ================= PLANE 3: LOCAL MODEL HISTORY & MESSAGE ZOOM =================
          if (_localHistoryModel != null)
            Positioned.fill(
              child: LocalHistoryPane(
                modelDef: _localHistoryModel!,
                sessions: _localHistorySessions[_localHistoryModel!.id] ?? const [],
                onSelectSession: (sess) => _loadAndExpandSession(sess),
                onClose: () => setState(() => _localHistoryModel = null),
              ),
            ),

          if (_zoomedMessage != null && _zoomedModelDef != null && _zoomedMessage!.sender == 'model' && _currentSources.isNotEmpty)
            Positioned.fill(
              child: ResearchOutputModal(
                mode: _currentJobMode,
                question: _currentPrompt,
                modelName: _zoomedModelDef!.label,
                message: _zoomedMessage!,
                sources: _currentSources,
                modelCount: _tickerItems.length,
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

          // ================= PLANE 3: CONTEXTUAL SIDE NAV =================
          if (isMobile) ...[
            if (_isMobileSideNavOpen && railVisible)
              Positioned.fill(
                child: VScrim(soft: true, onTap: () => setState(() => _isMobileSideNavOpen = false)),
              ),
            if (railVisible)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.only(left: 6),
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

          // ================= PLANE 4: LIGHTWEIGHT NON-TAKEOVER OVERLAYS =================
          if (_activeOverlay == 'history')
            Positioned.fill(
              child: HistoryPane(
                sessions: _globalHistorySessions,
                job: (id) => _jobsById[id],
                autoFocusSearch: _historyAutoFocusSearch,
                onLoad: (sess) => _loadAndExpandSession(sess),
                onClose: () => setState(() {
                  _activeOverlay = null;
                  _historyAutoFocusSearch = false;
                }),
                onUpdated: () => _reloadHistory(forceRefresh: true),
              ),
            ),

          if (_activeOverlay == 'settings')
            Positioned.fill(
              child: SettingsDrawer(
                onClose: () => setState(() => _activeOverlay = null),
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
                onOpenUpgrade: () => setState(() => _activeOverlay = 'upgrade'),
              ),
            ),

          if (_activeOverlay == 'upgrade')
            Positioned.fill(
              child: UpgradeScreen(
                onClose: () => setState(() => _activeOverlay = null),
              ),
            ),

          if (_activeOverlay == 'apps')
            Positioned.fill(
              child: AppsPopupPane(
                onClose: () => setState(() => _activeOverlay = null),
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

          // ================= MUSIC WIDGET: smooth drag over browser & canvas =================
          if (_activeDrawer != 'premium')
            Builder(builder: (context) {
              final size = MediaQuery.of(context).size;
              final pos = _musicPos ?? Offset((size.width - 252) / 2, 12);
              return Positioned(
                left: pos.dx.clamp(8.0, (size.width - 252).clamp(8.0, size.width)),
                top: pos.dy.clamp(8.0, (size.height - 60).clamp(8.0, size.height)),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanStart: (_) => setState(() => _draggingMusic = true),
                  onPanUpdate: (d) => setState(() {
                    final n = (_musicPos ?? pos) + d.delta;
                    _musicPos = Offset(n.dx.clamp(8.0, size.width - 252), n.dy.clamp(8.0, size.height - 60));
                  }),
                  onPanEnd: (_) => setState(() => _draggingMusic = false),
                  onPanCancel: () => setState(() => _draggingMusic = false),
                  child: MusicWidget(
                    onOpenLibrary: _openMusic,
                    onOpenPurchased: _openPurchasedMusic,
                  ),
                ),
              );
            }),

          // Failures raised away from any surface still have to reach the reader.
          // The strip belongs to the resting canvas: on a work surface it would
          // sit over the surface's own controls.
          if (restingCanvas && !FailureBus.instance.isEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 76,
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: isMobile ? 320 : 460),
                    child: const FailureStrip(),
                  ),
                ),
              ),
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
                    if (_isSplitView || _browserOpen || _activeOverlay != null || _activeDrawer != null) {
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
    ),
  ),
);
  }
}
