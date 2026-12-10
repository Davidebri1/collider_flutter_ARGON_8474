// Smart Gen's complete PRD 5 store: Polymorphic entities, 10 physical-metaphor boards,
// 10 spatial canvases, custom field schemas, bidirectional graph edges, 3D card flip back-notes,
// 1-second tabular countdowns, autonomous deadline toasts, and AppFlowy controller sync.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/api/collider_api.dart';
import '../../core/ui/failure_bus.dart';

/// R92: ComponentKind is mandatory and cannot be cleared.
enum ComponentKind { card, canvas, board }

/// R07 / R08 / R22 / R26: Subscription Tier gating for Smart Genie & Coding Agent.
enum UserTier { free, pro, elite }

/// R84: Strongly typed extensible custom field schema defined per card type.
enum SgFieldType { string, number, boolean, date, time, datetime }

class SgCustomFieldDef {
  final String name;
  final SgFieldType fieldType;

  const SgCustomFieldDef({required this.name, required this.fieldType});

  Map<String, dynamic> toJson() => {'name': name, 'fieldType': fieldType.name};

  factory SgCustomFieldDef.fromJson(Map<String, dynamic> j) => SgCustomFieldDef(
        name: (j['name'] as String?) ?? 'Field',
        fieldType: SgFieldType.values.firstWhere(
          (e) => e.name == j['fieldType'],
          orElse: () => SgFieldType.string,
        ),
      );
}

class SgAttachment {
  final String id;
  final String name;
  final String mimeType; // 'image/*', 'video/*', 'application/pdf', etc. (R86)
  final String dataUrl;

  const SgAttachment({
    required this.id,
    required this.name,
    required this.mimeType,
    required this.dataUrl,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mimeType': mimeType,
        'dataUrl': dataUrl,
      };

  factory SgAttachment.fromJson(Map<String, dynamic> j) => SgAttachment(
        id: (j['id'] as String?) ?? '',
        name: (j['name'] as String?) ?? 'Attachment',
        mimeType: (j['mimeType'] as String?) ?? 'application/octet-stream',
        dataUrl: (j['dataUrl'] as String?) ?? '',
      );
}

class SgGenieMessage {
  final String id;
  final String sender; // 'user' | 'genie' | 'coding_agent'
  final String text;
  final DateTime timestamp;
  final List<String> attachments;

  const SgGenieMessage({
    required this.id,
    required this.sender,
    required this.text,
    required this.timestamp,
    this.attachments = const [],
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'sender': sender,
        'text': text,
        'timestamp': timestamp.toIso8601String(),
        'attachments': attachments,
      };

  factory SgGenieMessage.fromJson(Map<String, dynamic> j) => SgGenieMessage(
        id: (j['id'] as String?) ?? '',
        sender: (j['sender'] as String?) ?? 'genie',
        text: (j['text'] as String?) ?? '',
        timestamp: DateTime.tryParse((j['timestamp'] as String?) ?? '') ?? DateTime.now(),
        attachments: ((j['attachments'] as List?) ?? const []).map((e) => e.toString()).toList(),
      );
}

class SgCanvasPlacement {
  final String cardId;
  double x;
  double y;
  double scale;

  SgCanvasPlacement({
    required this.cardId,
    this.x = 60.0,
    this.y = 60.0,
    this.scale = 1.0,
  });

  Map<String, dynamic> toJson() => {'cardId': cardId, 'x': x, 'y': y, 'scale': scale};

  factory SgCanvasPlacement.fromJson(Map<String, dynamic> j) => SgCanvasPlacement(
        cardId: (j['cardId'] as String?) ?? '',
        x: ((j['x'] as num?) ?? 60.0).toDouble(),
        y: ((j['y'] as num?) ?? 60.0).toDouble(),
        scale: ((j['scale'] as num?) ?? 1.0).toDouble(),
      );
}

/// R91: Canvas system (max 10 per board, swipeable or chip-selected, custom name/color/type).
class SgCanvas {
  final String id;
  String name;
  String canvasType; // Glass, Mirror, Swimlane V, Swimlane H, Portfolio, Notebook, etc.
  String colorHue;
  String backdropVariant;
  final List<SgCanvasPlacement> placements;

  SgCanvas({
    required this.id,
    required this.name,
    this.canvasType = 'Glass',
    this.colorHue = 'cobalt',
    this.backdropVariant = 'Translucent Glass',
    List<SgCanvasPlacement>? placements,
  }) : placements = placements ?? [];

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'canvasType': canvasType,
        'colorHue': colorHue,
        'backdropVariant': backdropVariant,
        'placements': placements.map((p) => p.toJson()).toList(),
      };

  factory SgCanvas.fromJson(Map<String, dynamic> j) => SgCanvas(
        id: (j['id'] as String?) ?? 'canvas_1',
        name: (j['name'] as String?) ?? 'Canvas 1',
        canvasType: (j['canvasType'] as String?) ?? 'Glass',
        colorHue: (j['colorHue'] as String?) ?? 'cobalt',
        backdropVariant: (j['backdropVariant'] as String?) ?? 'Translucent Glass',
        placements: ((j['placements'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(SgCanvasPlacement.fromJson)
            .toList(),
      );
}

/// R22-R27, R70-R93: Complete Smart Gen Card entity.
class SgCard {
  final String id;
  final ComponentKind componentKind; // R92: mandatory, never cleared
  String title;
  String subtitle; // description
  String type;     // Task, Reminder, Artifact, Memory, Project, Job, Note, Journal, List
  String color;    // Hue ID from VCardHues (full-surface card tint per R70/R89)
  String column;   // Backlog, In Progress, Review, Done (or custom column)
  String status;   // Backlog, Doing, Review, Done (or custom status)
  String assignee;
  String dueDate;  // Display date or ISO string
  DateTime? dueDateTime;
  String priority; // P0 Critical, P1 High, P2 Medium, P3 Low
  bool urgent;
  String tag;
  List<String> tags;
  String coverAsset;
  bool done;
  bool inheritColumnStatus; // R82
  String privateNotes;      // R74: back-of-card private notes revealed on 180° 3D flip
  List<String> hiddenFields; // R72/R92: hidden fields grayed & moved to card back
  List<SgAttachment> attachments; // R86
  Map<String, dynamic> customFields; // R84: JSON custom fields preserved across conversions
  List<String> embeddedCardIds; // R55/R83: bidirectional relational graph references
  List<String> notebookPages;   // R72/R78: pages split by ---
  String triggers;              // R85: comma-separated rules e.g. 'mark_done_final,hourly_progress'
  String project;               // Project scope for R23/R54 deduplication
  String sourceModel;           // Generating model for R23/R62
  String stateCode;             // US State code (e.g. 'TX', 'CA', 'NY') for R78 US Map
  String countryCode;           // Country code (e.g. 'US', 'JP', 'GB') for R78 World Map

  // Job card specialized fields (R72 & R78 Portfolio Desk)
  String company;
  String position;
  String startDate;
  String endDate;
  String responsibilities;
  String achievements;

  SgCard({
    required this.id,
    this.componentKind = ComponentKind.card,
    required this.title,
    this.subtitle = '',
    this.type = 'Task',
    this.color = 'cobalt',
    this.column = 'Backlog',
    this.status = 'Backlog',
    this.assignee = 'Sarah',
    this.dueDate = 'Nov 06',
    this.dueDateTime,
    this.priority = 'P1 High',
    this.urgent = false,
    this.tag = 'Workspace',
    List<String>? tags,
    this.coverAsset = 'assets/wallpapers/1.webp',
    this.done = false,
    this.inheritColumnStatus = true,
    this.privateNotes = '',
    List<String>? hiddenFields,
    List<SgAttachment>? attachments,
    Map<String, dynamic>? customFields,
    List<String>? embeddedCardIds,
    List<String>? notebookPages,
    this.triggers = 'mark_done_final',
    this.project = 'VisionOS Launch',
    this.sourceModel = 'Claude 3.7 Sonnet',
    this.stateCode = 'TX',
    this.countryCode = 'US',
    this.company = '',
    this.position = '',
    this.startDate = '',
    this.endDate = '',
    this.responsibilities = '',
    this.achievements = '',
  })  : tags = tags ?? [tag],
        hiddenFields = hiddenFields ?? [],
        attachments = attachments ?? [],
        customFields = customFields ?? {},
        embeddedCardIds = embeddedCardIds ?? [],
        notebookPages = notebookPages ??
            (subtitle.isNotEmpty ? subtitle.split('---').map((s) => s.trim()).toList() : ['Page 1 Notes']);

  String get description => subtitle;
  set description(String val) => subtitle = val;

  /// R75: Live countdown formatting (HH:MM:SS or OVERDUE).
  String formatCountdown(DateTime now) {
    final target = dueDateTime;
    if (target == null) return dueDate;
    final diff = target.difference(now);
    if (diff.isNegative) return 'OVERDUE';
    final hours = diff.inHours.toString().padLeft(2, '0');
    final mins = (diff.inMinutes % 60).toString().padLeft(2, '0');
    final secs = (diff.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$mins:$secs';
  }

  bool isOverdue(DateTime now) =>
      !done && dueDateTime != null && dueDateTime!.isBefore(now);

  bool isDueUnderOneHour(DateTime now) {
    if (done || dueDateTime == null) return false;
    final diff = dueDateTime!.difference(now);
    return !diff.isNegative && diff.inSeconds <= 3600;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'componentKind': componentKind.name,
        'title': title,
        'subtitle': subtitle,
        'type': type,
        'color': color,
        'column': column,
        'status': status,
        'assignee': assignee,
        'dueDate': dueDate,
        if (dueDateTime != null) 'dueDateTime': dueDateTime!.toIso8601String(),
        'priority': priority,
        'urgent': urgent,
        'tag': tag,
        'tags': tags,
        'coverAsset': coverAsset,
        'done': done,
        'inheritColumnStatus': inheritColumnStatus,
        'privateNotes': privateNotes,
        'hiddenFields': hiddenFields,
        'attachments': attachments.map((a) => a.toJson()).toList(),
        'customFields': customFields,
        'embeddedCardIds': embeddedCardIds,
        'notebookPages': notebookPages,
        'triggers': triggers,
        'project': project,
        'sourceModel': sourceModel,
        'stateCode': stateCode,
        'countryCode': countryCode,
        'company': company,
        'position': position,
        'startDate': startDate,
        'endDate': endDate,
        'responsibilities': responsibilities,
        'achievements': achievements,
      };

  factory SgCard.fromJson(Map<String, dynamic> j) => SgCard(
        id: (j['id'] as String?) ?? '',
        title: (j['title'] as String?) ?? '',
        subtitle: (j['subtitle'] as String?) ?? '',
        type: (j['type'] as String?) ?? 'Task',
        color: (j['color'] as String?) ?? 'cobalt',
        column: (j['column'] as String?) ?? 'Backlog',
        status: (j['status'] as String?) ?? 'Backlog',
        assignee: (j['assignee'] as String?) ?? 'Sarah',
        dueDate: (j['dueDate'] as String?) ?? 'Nov 06',
        dueDateTime: j['dueDateTime'] != null ? DateTime.tryParse(j['dueDateTime'] as String) : null,
        priority: (j['priority'] as String?) ?? 'P1 High',
        urgent: j['urgent'] == true,
        tag: (j['tag'] as String?) ?? 'Workspace',
        tags: ((j['tags'] as List?) ?? const []).map((e) => e.toString()).toList(),
        coverAsset: (j['coverAsset'] as String?) ?? 'assets/wallpapers/1.webp',
        done: j['done'] == true,
        inheritColumnStatus: j['inheritColumnStatus'] != false,
        privateNotes: (j['privateNotes'] as String?) ?? '',
        hiddenFields: ((j['hiddenFields'] as List?) ?? const []).map((e) => e.toString()).toList(),
        attachments: ((j['attachments'] as List?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(SgAttachment.fromJson)
            .toList(),
        customFields: Map<String, dynamic>.from((j['customFields'] as Map?) ?? const {}),
        embeddedCardIds: ((j['embeddedCardIds'] as List?) ?? const []).map((e) => e.toString()).toList(),
        notebookPages: ((j['notebookPages'] as List?) ?? const []).map((e) => e.toString()).toList(),
        triggers: (j['triggers'] as String?) ?? 'mark_done_final',
        project: (j['project'] as String?) ?? 'VisionOS Launch',
        sourceModel: (j['sourceModel'] as String?) ?? 'Claude 3.7 Sonnet',
        stateCode: (j['stateCode'] as String?) ?? 'TX',
        countryCode: (j['countryCode'] as String?) ?? 'US',
        company: (j['company'] as String?) ?? '',
        position: (j['position'] as String?) ?? '',
        startDate: (j['startDate'] as String?) ?? '',
        endDate: (j['endDate'] as String?) ?? '',
        responsibilities: (j['responsibilities'] as String?) ?? '',
        achievements: (j['achievements'] as String?) ?? '',
      );
}

class SgToastAlert {
  final String id;
  final String cardId;
  final String message;
  final bool isOverdueRedAlert; // R61/R76: true = persistent red alert, false = <1hr amber toast
  final DateTime createdAt;

  const SgToastAlert({
    required this.id,
    required this.cardId,
    required this.message,
    required this.isOverdueRedAlert,
    required this.createdAt,
  });
}

class SmartGenStore extends ChangeNotifier {
  SmartGenStore._();
  static final SmartGenStore instance = SmartGenStore._();

  static const int maxCardsLimit = 999; // R87: hard 999 card capacity limit
  static const int maxCanvasesLimit = 10; // R91: hard 10 canvas limit per board
  static int _seq = 0;
  static String nextId(String prefix) => '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${++_seq}';

  static const _key = 'smartgen_prd5_v5';
  static const _dismissedKey = 'smartgen_dismissed_v5';

  final Map<String, List<SgCard>> _lists = {};
  final Set<String> _dismissedIds = {};
  final List<String> _cardTypes = [
    'Task',
    'Reminder',
    'Artifact',
    'Memory',
    'Project',
    'Job',
    'Note',
    'Journal',
    'List',
  ];
  final List<String> _statuses = ['Backlog', 'In Progress', 'Review', 'Done'];
  final List<String> _valueHistory = ['Sarah', 'David', 'Elena', 'Marcus', 'P0 Critical', 'P1 High'];
  final Map<String, List<SgCustomFieldDef>> _typeCustomFields = {
    'Task': [
      const SgCustomFieldDef(name: 'Story Points', fieldType: SgFieldType.number),
      const SgCustomFieldDef(name: 'Figma Node', fieldType: SgFieldType.string),
    ],
    'Artifact': [
      const SgCustomFieldDef(name: 'Citation Count', fieldType: SgFieldType.number),
      const SgCustomFieldDef(name: 'Research Tier', fieldType: SgFieldType.string),
    ],
    'Job': [
      const SgCustomFieldDef(name: 'Compensation Band', fieldType: SgFieldType.string),
    ],
  };

  final List<SgCanvas> _canvases = [];
  int _activeCanvasIndex = 0;

  final List<SgGenieMessage> _genieMessages = [];
  final List<SgToastAlert> _activeToasts = [];
  final Set<String> _notifiedUnderHourIds = {};
  final Set<String> _notifiedOverdueIds = {};

  UserTier _activeTier = UserTier.pro; // defaults to Pro for rich features; switchable
  bool _codingAgentAttached = false;
  String? _lastCapacityNotice;

  // Global conversation auto-extraction controls (R23 / R54)
  bool autoCreateFromChat = true;
  bool autoUpdateFromChat = true;
  bool autoFilterComplete = false;
  bool autoSortByPriority = false;
  bool inheritColumnStatus = true; // R82
  bool urgentAutoCalendar = true; // R88

  bool _loaded = false;
  Timer? _secondTicker;
  DateTime _now = DateTime.now();

  DateTime get now => _now;
  bool get isLoaded => _loaded;
  UserTier get activeTier => _activeTier;
  set activeTier(UserTier tier) {
    _activeTier = tier;
    notifyListeners();
  }
  bool get codingAgentAttached => _codingAgentAttached;
  String? get lastCapacityNotice => _lastCapacityNotice;
  List<SgToastAlert> get activeToasts => List.unmodifiable(_activeToasts);
  List<SgCanvas> get canvases => List.unmodifiable(_canvases);
  int get activeCanvasIndex => _activeCanvasIndex;
  SgCanvas get activeCanvas {
    if (_canvases.isEmpty) {
      _seedCanvases();
    }
    return _canvases[_activeCanvasIndex.clamp(0, _canvases.length - 1)];
  }
  List<String> get cardTypes => List.unmodifiable(_cardTypes);
  List<String> get statuses => List.unmodifiable(_statuses);
  List<String> get valueHistory => List.unmodifiable(_valueHistory);
  List<SgGenieMessage> get genieMessages => List.unmodifiable(_genieMessages);

  List<String> get columnKeys => List.unmodifiable(_lists.keys.toList());

  int get totalCardCount {
    int sum = 0;
    for (final l in _lists.values) {
      sum += l.length;
    }
    return sum;
  }

  List<SgCard> get allCards {
    final out = <SgCard>[];
    for (final k in columnKeys) {
      final list = _lists[k] ?? const [];
      for (final c in list) {
        if (autoFilterComplete && c.done) continue;
        out.add(c);
      }
    }
    if (autoSortByPriority) {
      out.sort((a, b) => a.priority.compareTo(b.priority));
    }
    return out;
  }

  List<SgCard> cardsFor(String column) {
    final raw = List<SgCard>.from(_lists[column] ?? const []);
    final filtered = autoFilterComplete ? raw.where((c) => !c.done).toList() : raw;
    if (autoSortByPriority) {
      filtered.sort((a, b) => a.priority.compareTo(b.priority));
    }
    return List.unmodifiable(filtered);
  }

  /// Backward-compatibility alias for baseline callers.
  List<SgCard> list(String column) => cardsFor(column);

  SgCard? findCardById(String id) {
    for (final list in _lists.values) {
      for (final c in list) {
        if (c.id == id) return c;
      }
    }
    return null;
  }

  List<SgCustomFieldDef> customFieldsForType(String type) =>
      List.unmodifiable(_typeCustomFields[type] ?? const []);

  Future<void> init() async {
    if (_loaded) return;
    _now = DateTime.now();
    await _loadFromPrefs();

    if (_lists.isEmpty) {
      _seedDefaults();
    }
    if (_canvases.isEmpty) {
      _seedCanvases();
    }
    if (_genieMessages.isEmpty) {
      _seedGenie();
    }

    _loaded = true;
    checkDeadlines(); // R61/R76 check on data load
    _startSecondTicker();
    notifyListeners();
  }

  /// Reads the saved boards from disk. A read failure leaves the app on its seeded
  /// defaults and is reported so the loss of saved work is visible.
  Future<void> _loadFromPrefs() async {
    try {
      final pref = await SharedPreferences.getInstance();
      final rawDismissed = pref.getStringList(_dismissedKey) ?? const [];
      _dismissedIds.addAll(rawDismissed);
      final str = pref.getString(_key);
      if (str != null && str.isNotEmpty) {
        final decoded = jsonDecode(str) as Map<String, dynamic>;
        final cols = decoded['columns'] as Map<String, dynamic>?;
        if (cols != null) {
          cols.forEach((colKey, listData) {
            if (listData is List) {
              _lists[colKey] = listData
                  .whereType<Map<String, dynamic>>()
                  .map(SgCard.fromJson)
                  .where((c) => !_dismissedIds.contains(c.id))
                  .toList();
            }
          });
        }
        final rawCanvases = decoded['canvases'] as List?;
        if (rawCanvases != null && rawCanvases.isNotEmpty) {
          _canvases
            ..clear()
            ..addAll(rawCanvases.whereType<Map<String, dynamic>>().map(SgCanvas.fromJson));
        }
        final rawGenie = decoded['genie'] as List?;
        if (rawGenie != null && rawGenie.isNotEmpty) {
          _genieMessages
            ..clear()
            ..addAll(rawGenie.whereType<Map<String, dynamic>>().map(SgGenieMessage.fromJson));
        }
      }
    } catch (e) {
      debugPrint('SmartGenStore init warning: $e');
      // The app still starts on seeded defaults, but the saved cards are missing and the
      // user has to be told so - otherwise the board just looks empty.
      FailureBus.instance.report(
        id: 'smartgen_store.load',
        title: 'Saved cards could not be loaded',
        detail: _shortDetail(e),
        source: 'Smart Gen store',
        onRetry: () {
          _loadFromPrefs();
        },
      );
    }
  }

  /// Backward-compatibility alias for main.dart
  Future<void> load() => init();

  void reset() {
    _secondTicker?.cancel();
    _secondTicker = null;
    _loaded = false;
    _lists.clear();
    _dismissedIds.clear();
    _canvases.clear();
    _genieMessages.clear();
    _activeToasts.clear();
    _notifiedUnderHourIds.clear();
    _notifiedOverdueIds.clear();
    _activeCanvasIndex = 0;
    _activeTier = UserTier.pro;
    _codingAgentAttached = false;
    _seedDefaults();
    _seedCanvases();
    _seedGenie();
    notifyListeners();
  }

  void _startSecondTicker() {
    _secondTicker?.cancel();
    _secondTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      _now = DateTime.now();
      checkDeadlines();
      notifyListeners();
    });
  }

  void stopTicker() {
    _secondTicker?.cancel();
    _secondTicker = null;
  }

  /// Called when Smart Gen becomes the owning work surface again. The timer
  /// carries no state of its own; [checkDeadlines] reads the persisted store.
  void resumeTicker() => _startSecondTicker();

  @override
  void dispose() {
    _secondTicker?.cancel();
    super.dispose();
  }

  void _seedDefaults() {
    final now = DateTime.now();
    _lists['Backlog'] = [
      SgCard(
        id: 'sg_tk_104',
        title: 'AppFlowy Smart Gen Engine & Component Suite',
        subtitle: 'Integrate AppFlowyBoard, AppFlowyEditor, 10 counterpart views, and R74 3D card flip into visionOS glass chassis.',
        type: 'Task',
        color: 'cobalt',
        column: 'Backlog',
        status: 'Backlog',
        assignee: 'David',
        dueDate: 'Nov 07',
        dueDateTime: now.add(const Duration(hours: 36)),
        priority: 'P0 Critical',
        urgent: false,
        tag: 'Engineering',
        tags: ['Engineering', 'AppFlowy', 'PRD 5'],
        coverAsset: 'assets/wallpapers/1.webp',
        privateNotes: 'Backside notes: Ensure perspective entry is set to 0.0012 with 180° Y-rotation per R74.',
        hiddenFields: ['Internal Build Hash: 8474', 'Hardware Safe Mode: Active'],
        customFields: {'Story Points': 8, 'Figma Node': '1:71'},
        stateCode: 'CA',
        countryCode: 'US',
      ),
      SgCard(
        id: 'sg_rem_402',
        title: 'Marketing Kickoff — Conference Room B',
        subtitle: 'Scheduled at 3:00 PM for spatial launch review with product team.',
        type: 'Reminder',
        color: 'amber',
        column: 'Backlog',
        status: 'Backlog',
        assignee: 'Sarah',
        dueDate: 'Today 15:00',
        dueDateTime: now.add(const Duration(minutes: 45)), // triggers < 1 hr amber alert
        priority: 'P1 High',
        urgent: true,
        tag: 'Executive',
        tags: ['Executive', 'Launch'],
        coverAsset: 'assets/wallpapers/2.webp',
        privateNotes: 'Private agenda: Confirm cloudflarePages live domain collider-8474.pages.dev and port 8488.',
        stateCode: 'NY',
        countryCode: 'GB',
      ),
    ];

    _lists['In Progress'] = [
      SgCard(
        id: 'sg_art_808',
        title: 'Thermal Runaway Suppression in Solid-State Electrolytes',
        subtitle: 'Executive Summary: Sulfide-ceramic hybrid separators suppress lithium dendrite propagation up to 240°C.---Section 2: Comparative matrix across 42 peer-reviewed citations.---Section 3: Industrial roll-to-roll synthesis limits.',
        type: 'Artifact',
        color: 'violet',
        column: 'In Progress',
        status: 'In Progress',
        assignee: 'Elena',
        dueDate: 'Nov 08',
        dueDateTime: now.add(const Duration(hours: 52)),
        priority: 'P1 High',
        urgent: false,
        tag: 'Deep Research',
        tags: ['Deep Research', 'Energy Storage', '42 Citations'],
        coverAsset: 'assets/wallpapers/3.webp',
        customFields: {'Citation Count': 42, 'Research Tier': 'Deep Research (Level 3)'},
        embeddedCardIds: ['sg_tk_104'],
        stateCode: 'TX',
        countryCode: 'JP',
      ),
      SgCard(
        id: 'sg_job_301',
        title: 'Principal Spatial Systems Architect',
        subtitle: 'Lead Flutter Impeller shader pipeline & AppFlowy workspace architecture.',
        type: 'Job',
        color: 'emerald',
        column: 'In Progress',
        status: 'In Progress',
        assignee: 'Marcus',
        dueDate: 'Nov 12',
        dueDateTime: now.add(const Duration(days: 7)),
        priority: 'P2 Medium',
        urgent: false,
        tag: 'Portfolio Desk',
        tags: ['Engineering', 'Spatial OS'],
        coverAsset: 'assets/wallpapers/4.webp',
        company: 'Collider Spatial Labs',
        position: 'Principal Systems Architect',
        startDate: '2025-02',
        endDate: 'Present',
        responsibilities: 'Own Plane 0-5 optical rendering, AppFlowy Smart Gen engine, and 9-model parallel streaming.',
        achievements: 'Reduced frame raster time to 4.2ms at 120fps across iOS and visionOS.',
        customFields: {'Compensation Band': 'L8 Principal'},
        stateCode: 'WA',
        countryCode: 'DE',
      ),
    ];

    _lists['Review'] = [
      SgCard(
        id: 'sg_mem_12',
        title: 'Customer Interview Synthesis — Audio Ducking & HRTF',
        subtitle: 'Users love the 5-track ambient soundscape loop when it ducks smoothly during voice dictation.---Page 2: Corner volume single-tap mute and long-press drawer verified.',
        type: 'Memory',
        color: 'cyan',
        column: 'Review',
        status: 'Review',
        assignee: 'Sarah',
        dueDate: 'Nov 07',
        dueDateTime: now.add(const Duration(hours: 28)),
        priority: 'P2 Medium',
        urgent: false,
        tag: 'User Research',
        tags: ['User Research', 'Audio'],
        coverAsset: 'assets/wallpapers/5.webp',
        stateCode: 'FL',
        countryCode: 'FR',
      ),
    ];

    _lists['Done'] = [
      SgCard(
        id: 'sg_prj_01',
        title: 'ARGON 8474 Baseline & Multi-Model Consensus Galaxy',
        subtitle: 'Verified 3-icon permanent dock, headcount ratio (5/7), and AppFlowy board integration.',
        type: 'Project',
        color: 'indigo',
        column: 'Done',
        status: 'Done',
        assignee: 'David',
        dueDate: 'Nov 04',
        priority: 'P1 High',
        urgent: false,
        tag: 'Milestone',
        tags: ['Milestone', 'Baseline'],
        coverAsset: 'assets/wallpapers/6.webp',
        done: true,
        stateCode: 'IL',
        countryCode: 'CA',
      ),
    ];
  }

  void _seedCanvases() {
    _canvases.addAll([
      SgCanvas(
        id: 'canvas_1',
        name: '01 · Spatial Launch Board',
        canvasType: 'Glass',
        colorHue: 'cobalt',
        backdropVariant: 'Translucent Glass',
        placements: [
          SgCanvasPlacement(cardId: 'sg_tk_104', x: 36, y: 42, scale: 1.0),
          SgCanvasPlacement(cardId: 'sg_art_808', x: 360, y: 48, scale: 1.0),
          SgCanvasPlacement(cardId: 'sg_rem_402', x: 680, y: 44, scale: 1.0),
          SgCanvasPlacement(cardId: 'sg_job_301', x: 180, y: 270, scale: 1.0),
        ],
      ),
      SgCanvas(
        id: 'canvas_2',
        name: '02 · Theme Gallery Moodboard',
        canvasType: 'Gallery',
        colorHue: 'violet',
        backdropVariant: 'Subtle Obsidian',
        placements: [
          SgCanvasPlacement(cardId: 'sg_mem_12', x: 80, y: 60, scale: 1.0),
          SgCanvasPlacement(cardId: 'sg_prj_01', x: 420, y: 80, scale: 1.0),
        ],
      ),
      SgCanvas(
        id: 'canvas_3',
        name: '03 · Research & Citations',
        canvasType: 'Notebook',
        colorHue: 'emerald',
        backdropVariant: 'Warm Parchment Tint',
        placements: [
          SgCanvasPlacement(cardId: 'sg_art_808', x: 120, y: 60, scale: 1.05),
        ],
      ),
    ]);
  }

  void _seedGenie() {
    _genieMessages.addAll([
      SgGenieMessage(
        id: 'gm_1',
        sender: 'genie',
        text: 'Smart Genie online (Scoped to VisionOS Launch). Ask me to batch-update card fields, refactor card types, or filter overdue items. App chrome styling is immutable per PRD R26.',
        timestamp: DateTime.now().subtract(const Duration(minutes: 10)),
      ),
    ]);
  }

  /// R61 & R76: Autonomous Due Date (<1h) and Overdue Notification Engine (de-duplicated).
  void checkDeadlines() {
    final now = _now;
    for (final list in _lists.values) {
      for (final card in list) {
        if (!card.urgent || card.done || card.dueDateTime == null) continue;
        if (card.isOverdue(now)) {
          if (!_notifiedOverdueIds.contains(card.id)) {
            _notifiedOverdueIds.add(card.id);
            _activeToasts.removeWhere((t) => t.cardId == card.id);
            _activeToasts.insert(
              0,
              SgToastAlert(
                id: 'toast_overdue_${card.id}',
                cardId: card.id,
                message: 'OVERDUE ALERT: "${card.title}" passed its deadline (${card.assignee}).',
                isOverdueRedAlert: true,
                createdAt: now,
              ),
            );
          }
        } else if (card.isDueUnderOneHour(now)) {
          if (!_notifiedUnderHourIds.contains(card.id)) {
            _notifiedUnderHourIds.add(card.id);
            _activeToasts.insert(
              0,
              SgToastAlert(
                id: 'toast_1hr_${card.id}',
                cardId: card.id,
                message: 'Urgent Deadline < 1 Hr: "${card.title}" due in ${card.formatCountdown(now)}.',
                isOverdueRedAlert: false,
                createdAt: now,
              ),
            );
          }
        }
      }
    }
  }

  void dismissToast(String toastId) {
    _activeToasts.removeWhere((t) => t.id == toastId);
    notifyListeners();
  }

  void setTier(UserTier tier) {
    _activeTier = tier;
    if (tier != UserTier.elite) {
      _codingAgentAttached = false;
    }
    notifyListeners();
  }

  /// R71: Tapping a type in the "New" picker instantly creates a default card at the top of the first column.
  SgCard? createDefaultCardOfType(String type, {String? customColor, String? column}) {
    if (totalCardCount >= maxCardsLimit) {
      _lastCapacityNotice = 'Maximum capacity of 999 cards reached (PRD R87).';
      notifyListeners();
      return null;
    }
    _lastCapacityNotice = null;
    final targetCol = column ?? (columnKeys.isNotEmpty ? columnKeys.first : 'Backlog');
    final colorMap = {
      'Task': 'cobalt',
      'Reminder': 'amber',
      'Artifact': 'violet',
      'Memory': 'cyan',
      'Project': 'indigo',
      'Job': 'emerald',
      'Note': 'rose',
      'Journal': 'amber',
      'List': 'cobalt',
    };
    final newCard = SgCard(
      id: nextId('sg'),
      title: 'New $type Item',
      subtitle: 'Tap any field on this card to edit inline (PRD R27 / R72).',
      type: type,
      color: customColor ?? (colorMap[type] ?? 'cobalt'),
      column: targetCol,
      status: targetCol,
      assignee: 'Sarah',
      dueDate: 'Nov 08',
      dueDateTime: DateTime.now().add(const Duration(hours: 24)),
      priority: 'P2 Medium',
      urgent: type == 'Reminder',
      tag: type,
      company: type == 'Job' ? 'Collider Spatial' : '',
      position: type == 'Job' ? 'Lead Engineer' : '',
    );
    final list = _lists.putIfAbsent(targetCol, () => []);
    list.insert(0, newCard);
    if (_canvases.isNotEmpty) {
      activeCanvas.placements.add(
        SgCanvasPlacement(
          cardId: newCard.id,
          x: 60.0 + (activeCanvas.placements.length * 36) % 420,
          y: 60.0 + (activeCanvas.placements.length * 28) % 240,
        ),
      );
    }
    _save();
    notifyListeners();
    return newCard;
  }

  void add(String column, String title) {
    final card = createDefaultCardOfType('Task', column: column);
    if (card != null) {
      card.title = title;
      _save();
      notifyListeners();
    }
  }

  /// R23 & R54: Proactive Conversational Entity Extraction, De-duplication & Auto-Update Engine.
  SgCard? ingestFromConversation({
    required String title,
    required String subtitle,
    required String type,
    required String project,
    required String sourceModel,
    String? updatedDueDate,
    DateTime? updatedDueDateTime,
  }) {
    // Check fuzzy / signature match on (title, project, type)
    for (final list in _lists.values) {
      for (final existing in list) {
        final sameScope = existing.project.toLowerCase() == project.toLowerCase() &&
            existing.type.toLowerCase() == type.toLowerCase();
        final sim = _similarity(existing.title, title);
        if ((sameScope && sim >= 0.65) || sim >= 0.85) {
          if (autoUpdateFromChat) {
            existing.subtitle = subtitle;
            if (updatedDueDate != null) existing.dueDate = updatedDueDate;
            if (updatedDueDateTime != null) existing.dueDateTime = updatedDueDateTime;
            _save();
            notifyListeners();
          }
          return existing; // De-duplicated: never create a second conflicting item
        }
      }
    }
    if (!autoCreateFromChat) return null;
    if (totalCardCount >= maxCardsLimit) {
      _lastCapacityNotice = 'Maximum capacity of 999 cards reached (PRD R87).';
      notifyListeners();
      return null;
    }
    final firstCol = columnKeys.isNotEmpty ? columnKeys.first : 'Backlog';
    final created = SgCard(
      id: nextId('sg_auto'),
      title: title,
      subtitle: subtitle,
      type: type,
      column: firstCol,
      status: firstCol,
      project: project,
      sourceModel: sourceModel,
      dueDate: updatedDueDate ?? 'Nov 07',
      dueDateTime: updatedDueDateTime,
      urgent: type == 'Reminder',
    );
    _lists.putIfAbsent(firstCol, () => []).insert(0, created);
    _save();
    notifyListeners();
    return created;
  }

  double _similarity(String a, String b) {
    final s1 = a.trim().toLowerCase();
    final s2 = b.trim().toLowerCase();
    if (s1 == s2) return 1.0;
    if (s1.contains(s2) || s2.contains(s1)) return 0.90;
    final w1 = s1.split(RegExp(r'\s+')).toSet();
    final w2 = s2.split(RegExp(r'\s+')).toSet();
    final inter = w1.intersection(w2).length;
    final union = math.max(1, w1.union(w2).length);
    return inter / union;
  }

  /// R82: Move card between columns (called by AppFlowyBoard drag-and-drop & Kanban views).
  /// Updates card.status to destination column name when inheritColumnStatus is active.
  void moveCard(String fromCol, String toCol, String cardId, {int? toIndex}) {
    final source = _lists[fromCol];
    if (source == null) return;
    final idx = source.indexWhere((c) => c.id == cardId);
    if (idx == -1) return;

    final card = source.removeAt(idx);
    card.column = toCol;
    if (inheritColumnStatus && card.inheritColumnStatus) {
      card.status = toCol;
    }
    if (toCol == 'Done' || card.triggers.contains('mark_done_final') && card.done) {
      card.done = toCol == 'Done';
    }
    final dest = _lists.putIfAbsent(toCol, () => []);
    if (toIndex != null && toIndex >= 0 && toIndex <= dest.length) {
      dest.insert(toIndex, card);
    } else {
      dest.add(card);
    }
    _save();
    notifyListeners();
  }

  void move(SgCard card, String toCol, int? toIndex) =>
      moveCard(card.column, toCol, card.id, toIndex: toIndex);

  /// Reorder within the same column (AppFlowyBoard onMoveGroupItem).
  void reorderCardInColumn(String column, int fromIndex, int toIndex) {
    final list = _lists[column];
    if (list == null || fromIndex < 0 || fromIndex >= list.length) return;
    final item = list.removeAt(fromIndex);
    final clamped = toIndex.clamp(0, list.length);
    list.insert(clamped, item);
    _save();
    notifyListeners();
  }

  /// R24 & Smart Gen Agent Framework R6: Lossless type conversion preserving customFields.
  void convertCardType(String cardId, String newType) {
    final card = findCardById(cardId);
    if (card == null) return;
    card.type = newType;
    card.customFields = Map<String, dynamic>.from(card.customFields); // deep preserve
    for (final def in customFieldsForType(newType)) {
      card.customFields.putIfAbsent(def.name, () => def.fieldType == SgFieldType.number ? 0 : '');
    }
    _save();
    notifyListeners();
  }

  /// R73: Inline creation of a new Type, Column, or Status option.
  void addInlineTaxonomyOption({required String category, required String newValue}) {
    final clean = newValue.trim();
    if (clean.isEmpty) return;
    if (!_valueHistory.contains(clean)) {
      _valueHistory.insert(0, clean);
    }
    if (category == 'type' && !_cardTypes.contains(clean)) {
      _cardTypes.add(clean);
    } else if (category == 'column' || category == 'status') {
      if (!_statuses.contains(clean)) _statuses.add(clean);
      _lists.putIfAbsent(clean, () => []);
    }
    _save();
    notifyListeners();
  }

  /// R84: Define a new custom field on a card type.
  void addCustomFieldDefinition(String cardType, String fieldName, SgFieldType fieldType) {
    final list = _typeCustomFields.putIfAbsent(cardType, () => []);
    if (!list.any((f) => f.name.toLowerCase() == fieldName.toLowerCase())) {
      list.add(SgCustomFieldDef(name: fieldName, fieldType: fieldType));
      for (final col in _lists.values) {
        for (final c in col) {
          if (c.type == cardType) {
            c.customFields.putIfAbsent(fieldName, () => fieldType == SgFieldType.number ? 0 : '');
          }
        }
      }
      _save();
      notifyListeners();
    }
  }

  /// R55 & R83: Symmetric bidirectional relational graph embedding.
  /// Attaching or detaching updates both cards atomically so no orphan links remain.
  void linkCardsBidirectional(String cardAId, String cardBId) {
    if (cardAId == cardBId) return;
    final a = findCardById(cardAId);
    final b = findCardById(cardBId);
    if (a == null || b == null) return;
    if (!a.embeddedCardIds.contains(cardBId)) a.embeddedCardIds.add(cardBId);
    if (!b.embeddedCardIds.contains(cardAId)) b.embeddedCardIds.add(cardAId);
    _save();
    notifyListeners();
  }

  void unlinkCardsBidirectional(String cardAId, String cardBId) {
    final a = findCardById(cardAId);
    final b = findCardById(cardBId);
    a?.embeddedCardIds.remove(cardBId);
    b?.embeddedCardIds.remove(cardAId);
    _save();
    notifyListeners();
  }

  /// R85: Execute automated card triggers ("mark_done_final", "hourly_progress").
  void toggleCardDone(String column, String cardId) {
    final card = findCardById(cardId);
    if (card == null) return;
    card.done = !card.done;
    if (card.done && card.triggers.contains('mark_done_final')) {
      final finalCol = columnKeys.last;
      if (card.column != finalCol) {
        moveCard(card.column, finalCol, card.id);
        return;
      }
    }
    _save();
    notifyListeners();
  }

  void triggerHourlyProgressTick() {
    final keys = columnKeys;
    for (int i = keys.length - 2; i >= 0; i--) {
      final col = keys[i];
      final nextCol = keys[i + 1];
      final cards = List<SgCard>.from(_lists[col] ?? const []);
      for (final c in cards) {
        if (c.triggers.contains('hourly_progress') && !c.done) {
          moveCard(col, nextCol, c.id);
        }
      }
    }
  }

  /// R79: Confirmed bulk deletion for multi-select toolbar.
  void bulkDeleteCards(Set<String> cardIds) {
    _dismissedIds.addAll(cardIds);
    for (final list in _lists.values) {
      list.removeWhere((c) => cardIds.contains(c.id));
      for (final remaining in list) {
        remaining.embeddedCardIds.removeWhere((id) => cardIds.contains(id));
      }
    }
    for (final canvas in _canvases) {
      canvas.placements.removeWhere((p) => cardIds.contains(p.cardId));
    }
    _save();
    notifyListeners();
  }

  void dismissCard(String cardId) => bulkDeleteCards({cardId});

  /// R91: Create a new spatial canvas (enforces 10-canvas maximum ceiling).
  bool addCanvas({required String name, String canvasType = 'Glass', String colorHue = 'cobalt'}) {
    if (_canvases.length >= maxCanvasesLimit) {
      _lastCapacityNotice = 'Maximum limit of 10 canvases per board reached (PRD R91).';
      notifyListeners();
      return false;
    }
    _lastCapacityNotice = null;
    final idx = _canvases.length + 1;
    _canvases.add(
      SgCanvas(
        id: 'canvas_${DateTime.now().millisecondsSinceEpoch}',
        name: '${idx.toString().padLeft(2, '0')} · $name',
        canvasType: canvasType,
        colorHue: colorHue,
      ),
    );
    _activeCanvasIndex = _canvases.length - 1;
    _save();
    notifyListeners();
    return true;
  }

  void selectCanvas(int index) {
    if (index >= 0 && index < _canvases.length) {
      _activeCanvasIndex = index;
      notifyListeners();
    }
  }

  void updateCanvasPlacement(String cardId, double x, double y) {
    final placements = activeCanvas.placements;
    final existing = placements.where((p) => p.cardId == cardId).toList();
    if (existing.isNotEmpty) {
      existing.first.x = x.clamp(8.0, 920.0);
      existing.first.y = y.clamp(8.0, 520.0);
    } else {
      placements.add(SgCanvasPlacement(cardId: cardId, x: x, y: y));
    }
    _save();
    notifyListeners();
  }

  /// R26 & R90: Genie conversational workspace automation (sandboxed: cannot restyle app chrome).
  Future<String> callAiApi(String userInstruction, {List<String> attachments = const []}) async {
    if (_activeTier == UserTier.free) {
      return 'Smart Genie requires Pro (\$19.99) or Elite (\$49.99). Cards, Boards, and Canvas remain free.';
    }
    _genieMessages.add(
      SgGenieMessage(
        id: nextId('gm_u'),
        sender: 'user',
        text: userInstruction,
        timestamp: DateTime.now(),
        attachments: attachments,
      ),
    );

    final lower = userInstruction.toLowerCase();
    String reply;

    // Enforce R26 / R90 strict UI style immutability guardrail
    if (lower.contains('restyle') ||
        lower.contains('change app theme') ||
        lower.contains('change chrome') ||
        lower.contains('css')) {
      reply = 'Guardrail (PRD R26 / R90): Genie is sandboxed to card field mutations and type refactoring only. App chrome and spatial glass styling cannot be altered by Genie.';
    } else if (lower.contains('overdue') && (lower.contains('p0') || lower.contains('p1') || lower.contains('priority'))) {
      final targetPriority = lower.contains('p0') ? 'P0 Critical' : 'P1 Critical';
      int count = 0;
      for (final list in _lists.values) {
        for (final c in list) {
          if (c.isOverdue(_now) || c.urgent) {
            c.priority = targetPriority;
            count++;
          }
        }
      }
      reply = 'Batch Update Complete: Updated priority to "$targetPriority" across $count urgent/overdue cards in VisionOS Launch.';
    } else if (lower.contains('refactor') || lower.contains('convert')) {
      int count = 0;
      for (final c in _lists['Backlog'] ?? const []) {
        c.type = 'Artifact';
        count++;
      }
      reply = 'Refactored $count Backlog cards to type "Artifact" with lossless metadata preservation.';
    } else if (lower.contains('regression') || lower.contains('python') || lower.contains('coding agent')) {
      if (_activeTier != UserTier.elite) {
        reply = 'Coding Agent attachment requires Elite Tier (\$49.99/mo per PRD R26/R90). Upgrade to mount Python 3.12 interpreter.';
      } else {
        _codingAgentAttached = true;
        createDefaultCardOfType('Artifact', customColor: 'emerald')
          ?.title = 'Credit Consumption Regression Model (#ART-912)';
        final art = _lists['Backlog']?.last;
        art?.subtitle = 'Python 3.12 Sandbox Output: y = 12.4x + 4.2 (R² = 0.984) across multimodal credit pools.';
        reply = 'Elite Tier Verified: Attached Python 3.12 Coding Agent (#COD-01) and filed Artifact "Credit Consumption Regression Model" into Backlog.';
      }
    } else {
      int total = totalCardCount;
      reply = 'Processed across $total active Smart Gen cards. You can ask me to batch-set priority on overdue items, refactor card types, or (on Elite) attach a coding agent.';
    }

    _genieMessages.add(
      SgGenieMessage(
        id: nextId('gm_a'),
        sender: _codingAgentAttached ? 'coding_agent' : 'genie',
        text: reply,
        timestamp: DateTime.now(),
      ),
    );
    _save();
    notifyListeners();
    return reply;
  }

  void startNewGenieConversation() {
    _genieMessages
      ..clear()
      ..add(
        SgGenieMessage(
          id: nextId('gm_fresh'),
          sender: 'genie',
          text: 'Archived prior Genie thread. Started fresh Smart Genie conversation (${DateTime.now().toIso8601String().substring(0, 16)}).',
          timestamp: DateTime.now(),
        ),
      );
    _save();
    notifyListeners();
  }

  void updateCardInPlace(SgCard card) {
    _save();
    notifyListeners();
  }

  Future<void> syncFromConsensus(ColliderApi api) async {
    try {
      final jobs = await api.history();
      for (final job in jobs) {
        if (_isTrivialCard(job.prompt)) continue;
        if (job.consensus.hasConsensus) {
          final summaryText = job.consensus.line.isNotEmpty ? job.consensus.line : job.consensus.summary;
          ingestFromConversation(
            title: job.prompt,
            subtitle: '${job.consensus.score.isNotEmpty ? job.consensus.score : "Consensus"}: $summaryText',
            type: 'Artifact',
            project: 'VisionOS Launch',
            sourceModel: 'Consensus (${job.consensus.chains.length})',
          );
        }
      }
    } catch (e) {
      debugPrint('syncFromConsensus error: $e');
      // Nothing was synced. The board stays as it was, but the reason it did not
      // fill up is now visible instead of looking like an empty result.
      FailureBus.instance.report(
        id: 'smartgen_store.sync_consensus',
        title: 'Consensus results could not be synced',
        detail: _shortDetail(e),
        source: 'Smart Gen store',
        onRetry: () {
          syncFromConsensus(api);
        },
      );
    }
  }

  static bool _isTrivialCard(String title) {
    final t = title.trim().toLowerCase();
    return t.isEmpty ||
        t.length < 5 ||
        t == 'ok then' ||
        t == 'four' ||
        t == '4' ||
        t == 'hi' ||
        t == 'hello' ||
        t == 'test' ||
        t.startsWith('i am glm') ||
        t.startsWith('nemotron 3 super by') ||
        t.startsWith('i am nemotron') ||
        t.contains('what model are you') ||
        t.contains('who are you') ||
        t.contains('2+2');
  }

    /// Syncs autonomous cards extracted from real Convene conversation history (/api/smartgen).
  Future<void> syncAutonomousCards() async {
    try {
      final remote = await ColliderApi.instance.smartgenCards();
      if (remote.isEmpty) return;
      final existingIds = <String>{
        ..._dismissedIds,
        for (final l in _lists.values)
          for (final c in l) c.id,
      };
      final existingTitles = <String>{
        for (final l in _lists.values)
          for (final c in l) c.title.toLowerCase().trim(),
      };
      var added = false;
      for (final item in remote) {
        final id = '${item['id'] ?? ''}'.trim();
        final listName = '${item['list'] ?? 'Backlog'}'.trim();
        final title = '${item['title'] ?? ''}'.trim();
        final content = '${item['content'] ?? ''}'.trim();
        if (id.isEmpty || title.isEmpty || _isTrivialCard(title)) continue;
        if (existingIds.contains(id)) {
          for (final l in _lists.values) {
            for (final c in l) {
              if (c.id == id && (c.title != title || c.subtitle != content)) {
                c.title = title;
                c.subtitle = content;
                added = true;
              }
            }
          }
          continue;
        }
        if (existingTitles.contains(title.toLowerCase())) continue;
        final colKey = columnKeys.contains(listName)
            ? listName
            : (columnKeys.isNotEmpty ? columnKeys.first : 'Backlog');
        final newCard = SgCard(
          id: id,
          title: title,
          subtitle: content,
          column: colKey,
          status: colKey,
          tag: 'Synced',
          dueDate: 'Synced',
          done: item['done'] == true,
        );
        _lists.putIfAbsent(colKey, () => []).add(newCard);
        existingIds.add(id);
        existingTitles.add(title.toLowerCase());
        added = true;
      }
      if (added) {
        _save();
        notifyListeners();
      }
    } catch (e) {
      debugPrint('syncAutonomousCards warning: $e');
      // The sync failed, so no cards arrived. Reported so the empty board has a reason.
      FailureBus.instance.report(
        id: 'smartgen_store.sync_cards',
        title: 'Synced cards could not be loaded',
        detail: _shortDetail(e),
        source: 'Smart Gen store',
        onRetry: () {
          syncAutonomousCards();
        },
      );
    }
  }

  Future<void> _save() async {
    try {
      final pref = await SharedPreferences.getInstance();
      await pref.setStringList(_dismissedKey, _dismissedIds.toList());
      final cols = <String, dynamic>{};
      _lists.forEach((k, v) {
        cols[k] = v.map((c) => c.toJson()).toList();
      });
      final payload = {
        'columns': cols,
        'canvases': _canvases.map((c) => c.toJson()).toList(),
        'genie': _genieMessages.map((m) => m.toJson()).toList(),
      };
      await pref.setString(_key, jsonEncode(payload));
    } catch (e) {
      // The in-memory board is still correct and usable; what failed is writing it
      // to disk, so the work is lost on the next launch. Say so.
      FailureBus.instance.report(
        id: 'smartgen_store.save',
        title: 'Saved cards could not be written',
        detail: _shortDetail(e),
        source: 'Smart Gen store',
        onRetry: () {
          _save();
        },
      );
    }
  }
}

/// The exception message, trimmed to a readable length for a failure notice.
String _shortDetail(Object e) {
  final s = e.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  return s.length <= 200 ? s : '${s.substring(0, 197)}...';
}
