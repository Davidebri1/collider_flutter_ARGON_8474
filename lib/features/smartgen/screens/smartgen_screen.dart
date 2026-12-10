// Complete PRD 5 Smart Gen Manager Screen with AppFlowy Integration (AppFlowyBoard & AppFlowyEditor).
// Implements:
// - 4 Core Hub Modes (Full Words, Title Case, Zero Icons on Mode Pills per Master Spec & R45):
//   Smart Cards · Smart Boards · Smart Canvas · Smart Genie
// - 10 Physical-Metaphor Board Views (R25, R78, R93):
//   Kanban (AppFlowyBoard), Calendar, Notebook (AppFlowyEditor), Photo Album, Storyboard,
//   Vision Board, Swimlane, Portfolio Desk, US Map (50 States), World Map (20 Countries) + Smart Table
// - Inline Direct-Manipulation Card Inspector, Cover Swatch Sheet (R70/R89), 3D 180° Card Flip (R74),
//   Live Tabular HH:MM:SS Countdown (R75), <1hr & Overdue Toast Alerts (R61/R76),
//   Inline "+ Add new…" Taxonomy Dropdowns (R73), Multi-Select Bulk Toolbar (R79),
//   Statistics Panel (R81), Scoped Search with Zero-Empty-Box Rule (R21/R80),
//   Up to 10 Spatial Canvases (R91), Non-overlapping 2D CanvasPlane with 24.0 dot step (5_ARGON_6420 / R71),
//   and Tier-Gated Smart Genie Slide-Out (R22/R26/R90).
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import '../../../core/drafts.dart';
import '../../../core/lifecycle/surface_lifecycle.dart';
import '../../../core/theme/edge_fade.dart';
import '../../../core/ui/failure_notice.dart';
import '../../../core/vision/vision_kit.dart' show VScrim;
import '../widgets/smartgen_tokens.dart';
import '../controllers/appflowy_smartgen_bridge.dart';
import '../smartgen_store.dart';
import '../widgets/counterpart_boards.dart';
import '../widgets/smart_table_widget.dart';

class SmartGenScreen extends StatefulWidget {
  final VoidCallback? onClose;
  final String viewMode;
  final ValueChanged<String>? onViewModeChanged;
  final int newCardTrigger;
  final ValueNotifier<int>? newCardTriggerNotifier;

  const SmartGenScreen({
    super.key,
    this.onClose,
    this.viewMode = 'boards',
    this.onViewModeChanged,
    this.newCardTrigger = 0,
    this.newCardTriggerNotifier,
  });

  @override
  State<SmartGenScreen> createState() => _SmartGenScreenState();
}

class _SmartGenScreenState extends State<SmartGenScreen> {
  final SmartGenStore _store = SmartGenStore.instance;
  late final AppFlowySmartGenBridge _bridge;
  late final TextEditingController _searchCtrl;
  late final TextEditingController _genieCtrl;

  String _q = '';
  late String _mode; // 'cards', 'boards', 'canvas', 'genie'
  int _boardTab = 0;
  bool _canvasFlowMode = false;

  static const List<String> _boardTabs = [
    'Kanban',
    'Calendar',
    'Notebook',
    'Photo Album',
    'Storyboard',
    'Vision Board',
    'Swimlane',
    'Portfolio Desk',
    'US Map',
    'World Map',
    'Smart Table',
  ];

  bool _showNewTypePicker = false;
  bool _showStatsPanel = false;
  bool _showGenieSlideOut = false;
  bool _multiSelectMode = false;
  final Set<String> _selectedCardIds = {};
  final Set<String> _flippedCardIds = {};
  SgCard? _activeEditCard;
  Timer? _deadlineTimer;
  final Set<String> _alertedCardIds = {};

  /// Set when a deadline alert had nowhere to go. The surface says so and
  /// offers the retry, so an undelivered alert is never a silent one.
  String? _deadlineDeliveryFailure;

  /// R61 & R76: the deadline clock. Every urgent card that is inside its last
  /// hour, or already past its deadline, raises one alert - once.
  void _checkAutonomousDeadlines() {
    if (!mounted) return;
    final now = DateTime.now();
    final toaster = ShadToaster.maybeOf(context);
    var undelivered = 0;

    for (final card in _store.allCards) {
      if (!card.urgent ||
          card.dueDateTime == null ||
          card.done ||
          _alertedCardIds.contains(card.id)) {
        continue;
      }
      final diff = card.dueDateTime!.difference(now);
      final overdue = diff.isNegative;
      if (!overdue && diff.inMinutes >= 60) continue;

      if (toaster == null) {
        // The alert has nowhere to go. It stays pending and the surface says
        // so; it is never dropped on the floor.
        undelivered++;
        continue;
      }

      toaster.show(
        overdue
            ? ShadToast.destructive(
                title: const Text('OVERDUE ALERT'),
                description: Text(
                  'Urgent card "${card.title}" is past its deadline (${card.assignee}).',
                ),
              )
            : ShadToast(
                title: const Text('Urgent Deadline < 1 Hour'),
                description: Text(
                  '"${card.title}" is due in ${diff.inMinutes}m (${card.formatCountdown(now)}).',
                ),
              ),
      );
      _alertedCardIds.add(card.id);
    }

    final failure = undelivered > 0
        ? '$undelivered urgent deadline alert${undelivered == 1 ? '' : 's'} could not be shown in this view.'
        : null;
    if (failure != _deadlineDeliveryFailure) {
      _deadlineDeliveryFailure = failure;
      if (mounted) setState(() {});
    }
  }

  /// The in-surface notice for an alert that could not be delivered.
  Widget _buildDeadlineDeliveryFailure() {
    final message = _deadlineDeliveryFailure;
    if (message == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FailureNotice(
        report: FailureReport(
          id: 'smartgen.deadline.delivery',
          title: 'Deadline alerts are not being delivered',
          detail: message,
          source: 'Smart Gen',
          at: DateTime.now(),
        ),
        onRetry: _checkAutonomousDeadlines,
        onDismiss: () => setState(() => _deadlineDeliveryFailure = null),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    SurfaceLifecycle.active.addListener(_onSurfaceChanged);
    _mode = widget.viewMode;
    _searchCtrl = Drafts.text('smartgen.search');
    _genieCtrl = Drafts.text('smartgen.genie');
    _q = _searchCtrl.text;
    _bridge = AppFlowySmartGenBridge(store: _store);
    _store.addListener(_onStoreChanged);
    widget.newCardTriggerNotifier?.addListener(_onExternalNewCard);
    // A surface that has just appeared looks at its deadlines once, right
    // away: the user is looking at it, and a card that is already due should
    // say so now rather than at some later tick.
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkAutonomousDeadlines());
    // The clock itself only runs while Smart Gen owns the screen. The screen
    // stays mounted while other surfaces are open, so a timer started here
    // would keep the surface's work running behind the user's back.
    if (SurfaceLifecycle.active.value == 'smartgen') {
      _deadlineTimer = Timer.periodic(const Duration(seconds: 1), (_) => _checkAutonomousDeadlines());
    }
  }

  @override
  void didUpdateWidget(covariant SmartGenScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.viewMode != oldWidget.viewMode) {
      setState(() => _mode = widget.viewMode);
    }
    if (widget.newCardTrigger != oldWidget.newCardTrigger) {
      _onExternalNewCard();
    }
  }

  void _onStoreChanged() {
    if (mounted) {
      setState(() {});
      _checkAutonomousDeadlines();
    }
  }

  void _onExternalNewCard() {
    if (mounted) {
      setState(() => _showNewTypePicker = true);
    }
  }

  void _onSurfaceChanged() {
    final active = SurfaceLifecycle.active.value == 'smartgen';
    if (active) {
      _store.resumeTicker();
      _deadlineTimer ??= Timer.periodic(const Duration(seconds: 1), (_) => _checkAutonomousDeadlines());
    } else {
      _store.stopTicker();
      _deadlineTimer?.cancel();
      _deadlineTimer = null;
    }
  }

  @override
  void dispose() {
    SurfaceLifecycle.active.removeListener(_onSurfaceChanged);
    _store.stopTicker();
    _deadlineTimer?.cancel();
    widget.newCardTriggerNotifier?.removeListener(_onExternalNewCard);
    _store.removeListener(_onStoreChanged);
    _bridge.dispose();
    super.dispose();
  }

  void _setMode(String m) {
    setState(() {
      _mode = m;
      if (m == 'genie') _showGenieSlideOut = true;
    });
    widget.onViewModeChanged?.call(m);
  }

  void _toggleFlip(SgCard card) {
    setState(() {
      if (_flippedCardIds.contains(card.id)) {
        _flippedCardIds.remove(card.id);
      } else {
        _flippedCardIds.add(card.id);
      }
    });
  }

  void _handleCardTap(SgCard card) {
    if (_multiSelectMode) {
      setState(() {
        if (_selectedCardIds.contains(card.id)) {
          _selectedCardIds.remove(card.id);
        } else {
          _selectedCardIds.add(card.id);
        }
      });
    } else {
      setState(() => _activeEditCard = card);
    }
  }

  @override
  Widget build(BuildContext context) {
    return VWorkSurface(
      title: 'Smart Gen',
      onClose: widget.onClose ?? () {},
      search: VSearchCapsule(
        controller: _searchCtrl,
        hintText: 'Search Smart Gen Items...',
        onChanged: (val) {
          setState(() => _q = val);
          _bridge.syncStoreToAppFlowyBoard(query: val);
        },
      ),
      toolbarActions: [
        // R71: "New" opens labeled thumbnail picker for each card type
        VCircleIconButton(
          icon: Icons.add_rounded,
          tooltip: 'New Smart Gen Item',
          selected: _showNewTypePicker,
          onTap: () => setState(() => _showNewTypePicker = !_showNewTypePicker),
        ),
        const SizedBox(width: 6),
        // R79: Multi-Select toggle
        VCircleIconButton(
          icon: Icons.checklist_rounded,
          tooltip: 'Multi-Select Cards',
          selected: _multiSelectMode,
          onTap: () => setState(() {
            _multiSelectMode = !_multiSelectMode;
            if (!_multiSelectMode) _selectedCardIds.clear();
          }),
        ),
        const SizedBox(width: 6),
        // R81: Statistics floating panel toggle
        VCircleIconButton(
          icon: Icons.bar_chart_rounded,
          tooltip: 'Workspace Statistics',
          selected: _showStatsPanel,
          onTap: () => setState(() => _showStatsPanel = !_showStatsPanel),
        ),
        const SizedBox(width: 6),
        // R90: Slide-out Genie assistant toggle
        VCircleIconButton(
          icon: Icons.chat_bubble_outline_rounded,
          tooltip: 'Toggle Smart Genie Assistant',
          selected: _showGenieSlideOut,
          onTap: () => setState(() => _showGenieSlideOut = !_showGenieSlideOut),
        ),
      ],
      subHeader: _buildSubHeader(),
      tabs: _mode == 'boards' ? _boardTabs : const [],
      activeTab: _boardTab,
      onTab: (idx) => setState(() => _boardTab = idx),
      child: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildToastStack(),
              _buildDeadlineDeliveryFailure(),
              if (_store.lastCapacityNotice != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: VColors.accentRed.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(VRadius.sm),
                    border: Border.all(color: VColors.accentRed),
                  ),
                  child: Text(_store.lastCapacityNotice!, style: VType.caption.copyWith(color: VColors.textPrimary)),
                ),
              // R80 / R21: Live Scoped Search Results Tray (Zero Empty Box Rule when nothing matches)
              if (_q.trim().isNotEmpty) _buildScopedSearchOverlay(),
              Expanded(child: _buildModeBody()),
              if (_multiSelectMode && _selectedCardIds.isNotEmpty) _buildMultiSelectFloatingToolbar(),
            ],
          ),
          if (_showNewTypePicker) ...[
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _showNewTypePicker = false),
                child: const SizedBox.expand(),
              ),
            ),
            _buildNewCardTypePicker(),
          ],
          if (_showStatsPanel) ...[
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _showStatsPanel = false),
                child: const SizedBox.expand(),
              ),
            ),
            _buildStatisticsFloatingPanel(),
          ],
          if (_activeEditCard != null) ...[
            Positioned.fill(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(VRadius.md),
                child: VScrim(
                  blur: true,
                  onTap: () => setState(() => _activeEditCard = null),
                ),
              ),
            ),
            _buildInlineCardInspector(_activeEditCard!),
          ],
          if (_showGenieSlideOut) ...[
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _showGenieSlideOut = false),
                child: const SizedBox.expand(),
              ),
            ),
            _buildGenieSlideOutDrawer(),
          ],
        ],
      ),
    );
  }

  /// Master Spec Sec 6: Smart Gen hub labels (full words, no icons):
  /// Smart Cards · Smart Boards · Smart Canvas · Smart Genie + Inline Board Behaviors (R88)
  Widget _buildSubHeader() {
    // At the phone width the four modes and the six behaviour toggles cannot
    // share one line. They get a line each, each scrolling on its own, so
    // nothing is cut off and nothing is hidden behind a divider.
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 560) {
          // At the phone width every mode and every behaviour has to be
          // reachable without a sideways swipe, so they wrap onto lines
          // instead of running off the edge.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildModeSwitch(wrap: true),
              const SizedBox(height: 6),
              _buildBehaviorToggles(wrap: true),
            ],
          );
        }
        return Row(
          children: [
            _buildModeSwitch(),
            const SizedBox(width: 12),
            Expanded(child: _buildBehaviorToggles()),
          ],
        );
      },
    );
  }

  /// The four Smart Gen modes as one segmented switch. On a narrow window
  /// the switch wraps so that no mode falls off the edge.
  Widget _buildModeSwitch({bool wrap = false}) {
    final pills = <Widget>[
      VTabPill(
        label: 'Smart Cards',
        selected: _mode == 'cards',
        onTap: () => _setMode('cards'),
      ),
      VTabPill(
        label: 'Smart Boards',
        selected: _mode == 'boards',
        onTap: () => _setMode('boards'),
      ),
      VTabPill(
        label: 'Smart Canvas',
        selected: _mode == 'canvas',
        onTap: () => _setMode('canvas'),
      ),
      VTabPill(
        label: 'Smart Genie',
        selected: _mode == 'genie',
        onTap: () => _setMode('genie'),
      ),
    ];
    // No Row wrapper: a Row hands its child an unbounded width, which stops
    // the switch from wrapping when the window is narrow.
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: VColors.fillRecessed,
        borderRadius: BorderRadius.circular(wrap ? VRadius.md : VRadius.pill),
        border: Border.all(color: VColors.glassBorder, width: 0.8),
      ),
      child: wrap
          ? Wrap(spacing: 2, runSpacing: 2, children: pills)
          : Row(mainAxisSize: MainAxisSize.min, children: pills),
    );
  }

  /// R88: Inline Board Behavior toggles (no separate settings screen).
  /// On a narrow window they wrap, so every behaviour stays visible.
  Widget _buildBehaviorToggles({bool wrap = false}) {
    final chips = <Widget>[
                _buildBehaviorChip(
                  'Inherit Column Status',
                  _store.inheritColumnStatus,
                  (v) => setState(() => _store.inheritColumnStatus = v),
                ),
                _buildBehaviorChip(
                  'Urgent → Auto Calendar',
                  _store.urgentAutoCalendar,
                  (v) => setState(() => _store.urgentAutoCalendar = v),
                ),
                _buildBehaviorChip(
                  'Auto Sort Priority',
                  _store.autoSortByPriority,
                  (v) => setState(() => _store.autoSortByPriority = v),
                ),
                _buildBehaviorChip(
                  'Filter Complete',
                  _store.autoFilterComplete,
                  (v) => setState(() => _store.autoFilterComplete = v),
                ),
                _buildBehaviorChip(
                  'Auto-Create',
                  _store.autoCreateFromChat,
                  (v) => setState(() => _store.autoCreateFromChat = v),
                ),
                _buildBehaviorChip(
                  'Auto-Update',
                  _store.autoUpdateFromChat,
                  (v) => setState(() => _store.autoUpdateFromChat = v),
                ),
    ];
    if (wrap) {
      return Wrap(spacing: 6, runSpacing: 6, children: chips);
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: chips),
    );
  }

  Widget _buildBehaviorChip(String label, bool active, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: GestureDetector(
        onTap: () => onChanged(!active),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: active ? VColors.accentBlue.withValues(alpha: 0.25) : VColors.fillCell,
            borderRadius: BorderRadius.circular(VRadius.pill),
            border: Border.all(
              color: active ? VColors.accentBlue : VColors.glassBorder,
              width: 0.8,
            ),
          ),
          child: Text(
            label,
            style: VType.caption.copyWith(
              color: active ? VColors.textPrimary : VColors.textSecondary,
              fontWeight: active ? FontWeight.w600 : FontWeight.w400,
            ),
          ),
        ),
      ),
    );
  }

  /// R61 & R76: Autonomous Due Date (<1hr Amber) and Persistent Overdue (Red Alert) Toast Banner
  Widget _buildToastStack() {
    final toasts = _store.activeToasts;
    if (toasts.isEmpty) return const SizedBox.shrink();
    final topToast = toasts.first;
    final color = topToast.isOverdueRedAlert ? VColors.accentRed : VColors.accentOrange;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.26),
        borderRadius: BorderRadius.circular(VRadius.md),
        border: Border.all(color: color, width: 1.0),
      ),
      child: Row(
        children: [
          Icon(
            topToast.isOverdueRedAlert ? Icons.warning_amber_rounded : Icons.schedule_rounded,
            size: 16,
            color: VColors.textPrimary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              topToast.message,
              style: VType.caption.copyWith(color: VColors.textPrimary, fontWeight: FontWeight.w600),
            ),
          ),
          VCircleIconButton(
            icon: Icons.close_rounded,
            tooltip: 'Dismiss Alert Toast',
            size: 24,
            onTap: () => _store.dismissToast(topToast.id),
          ),
        ],
      ),
    );
  }

  /// R21 & R80: Scoped Live Search Results Tray.
  /// Strictly renders ONLY when matches exist; zero empty "No results found" box on a miss.
  Widget _buildScopedSearchOverlay() {
    final q = _q.trim().toLowerCase();
    final matches = _store.allCards.where((c) {
      return c.title.toLowerCase().contains(q) ||
          c.subtitle.toLowerCase().contains(q) ||
          c.assignee.toLowerCase().contains(q) ||
          c.company.toLowerCase().contains(q) ||
          c.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();

    if (matches.isEmpty) {
      // R21 / GAP-F01: Suppress completely when unmatched; never render an empty-state box.
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: VColors.fillRecessed,
        borderRadius: BorderRadius.circular(VRadius.md),
        border: Border.all(color: VColors.glassBorder),
      ),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          for (final m in matches)
            GestureDetector(
              onTap: () => setState(() => _activeEditCard = m),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: VColors.fillActive,
                  borderRadius: BorderRadius.circular(VRadius.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: VCardHues.byId(m.color).primary,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text('${m.title} (${m.type} · ${m.column})', style: VType.caption.copyWith(color: VColors.textPrimary)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildModeBody() {
    switch (_mode) {
      case 'cards':
        return _buildCardsGridView();
      case 'canvas':
        return _buildSpatialCanvasView();
      case 'genie':
        return _buildFullGenieView();
      case 'boards':
      default:
        return _buildBoardTabBody();
    }
  }

  Widget _buildBoardTabBody() {
    switch (_boardTab) {
      case 0: // Kanban (AppFlowyBoard)
        return AppFlowyKanbanBoardView(
          store: _store,
          bridge: _bridge,
          selectedCardIds: _selectedCardIds,
          multiSelectMode: _multiSelectMode,
          onTapCard: _handleCardTap,
          onFlipCard: _toggleFlip,
          flippedCardIds: _flippedCardIds,
        );
      case 1: // Calendar (R78)
        return _buildCalendarBoardView();
      case 2: // Notebook (AppFlowyEditor, R78/R93)
        return NotebookCounterpartBoard(store: _store, bridge: _bridge);
      case 3: // Photo Album (R78)
        return _buildPhotoAlbumBoardView();
      case 4: // Storyboard (R78)
        return _buildStoryboardBoardView();
      case 5: // Vision Board (R78)
        return _buildVisionBoardMasonryView();
      case 6: // Swimlane (R78)
        return _buildSwimlaneBoardView();
      case 7: // Portfolio Desk (R78/R93)
        return PortfolioDeskCounterpartBoard(store: _store, onTapCard: _handleCardTap);
      case 8: // US Map (50 States + Capitals, R78)
        return GeoMapCounterpartBoard(store: _store, isWorldMap: false, onTapCard: _handleCardTap);
      case 9: // World Map (20 Countries, R78)
        return GeoMapCounterpartBoard(store: _store, isWorldMap: true, onTapCard: _handleCardTap);
      case 10: // Smart Table (REQ-18 / R24)
      default:
        return SmartTableWidget(store: _store, query: _q, onSelectCard: _handleCardTap);
    }
  }

  Widget _buildCardsGridView() {
    final cards = _store.allCards;
    return EdgeFade(
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 310,
          mainAxisExtent: 200,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
        ),
        itemCount: cards.length,
        itemBuilder: (context, idx) {
          final card = cards[idx];
          return SmartGenPhysicalCardTile(
            card: card,
            store: _store,
            isSelected: _selectedCardIds.contains(card.id),
            isFlipped: _flippedCardIds.contains(card.id),
            multiSelectMode: _multiSelectMode,
            onTap: () => _handleCardTap(card),
            onFlip: () => _toggleFlip(card),
          );
        },
      ),
    );
  }

  /// R78 Calendar Counterpart Board: Monthly grid by due date, month nav, urgent auto onto today.
  Widget _buildCalendarBoardView() {
    final cards = _store.allCards;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('November 2026 · Calendar Counterpart', style: VType.callout.copyWith(fontWeight: FontWeight.w700)),
            const Spacer(),
            Text(
              _store.urgentAutoCalendar ? 'Urgent → Auto-Pinned to Today (Nov 5)' : 'Standard Due Date Placement',
              style: VType.caption,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              crossAxisSpacing: 6,
              mainAxisSpacing: 6,
              childAspectRatio: 1.25,
            ),
            itemCount: 30,
            itemBuilder: (context, index) {
              final day = index + 1;
              final isToday = day == 5;
              final dayCards = cards.where((c) {
                if (isToday && _store.urgentAutoCalendar && c.urgent) return true;
                return c.dueDate.contains(day.toString().padLeft(2, '0'));
              }).toList();

              return Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: isToday ? VColors.accentBlue.withValues(alpha: 0.22) : VColors.fillCell,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: isToday ? VColors.accentBlue : VColors.glassBorder,
                    width: isToday ? 1.4 : 0.7,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isToday ? 'Nov $day · Today' : '$day',
                      style: VType.caption.copyWith(
                        color: isToday ? VColors.textPrimary : VColors.textSecondary,
                        fontWeight: isToday ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: ListView(
                        children: [
                          for (final c in dayCards)
                            GestureDetector(
                              onTap: () => _handleCardTap(c),
                              child: Container(
                                margin: const EdgeInsets.only(bottom: 3),
                                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                decoration: BoxDecoration(
                                  color: VCardHues.byId(c.color).primary.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  c.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: VType.caption.copyWith(fontSize: 10, color: VColors.textPrimary),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// R78 Photo Album Counterpart Board
  Widget _buildPhotoAlbumBoardView() {
    final cards = _store.allCards;
    return GridView.builder(
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 260,
        mainAxisExtent: 220,
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
      ),
      itemCount: cards.length,
      itemBuilder: (context, idx) {
        final c = cards[idx];
        final hue = VCardHues.byId(c.color);
        return GestureDetector(
          onTap: () => _handleCardTap(c),
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: VColors.fillCell,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: VColors.glassHighlight),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: hue.surfaceGradient(opacity: 0.55),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(Icons.photo_library_rounded, size: 36, color: VColors.textPrimary),
                  ),
                ),
                const SizedBox(height: 8),
                Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.callout),
                Text('${c.type} · ${c.coverAsset.split('/').last}', style: VType.caption),
              ],
            ),
          ),
        );
      },
    );
  }

  /// R78 Storyboard Counterpart Board (Horizontal numbered scenes with color top-bar)
  Widget _buildStoryboardBoardView() {
    final cards = _store.allCards;
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      itemCount: cards.length,
      separatorBuilder: (_, __) => const SizedBox(width: 14),
      itemBuilder: (context, idx) {
        final c = cards[idx];
        final hue = VCardHues.byId(c.color);
        final sceneNum = (idx + 1).toString().padLeft(2, '0');
        return GestureDetector(
          onTap: () => _handleCardTap(c),
          child: Container(
            width: 280,
            decoration: BoxDecoration(
              color: VColors.fillCell,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: VColors.glassBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  height: 10,
                  decoration: BoxDecoration(
                    color: hue.primary,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('SCENE $sceneNum · ${c.type.toUpperCase()}', style: VType.caption.copyWith(color: hue.primary, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text(c.title, style: VType.heading),
                      const SizedBox(height: 8),
                      Text(c.subtitle, maxLines: 5, overflow: TextOverflow.ellipsis, style: VType.footnote),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// R78 Vision Board Counterpart (Masonry alternating tall/short cards)
  Widget _buildVisionBoardMasonryView() {
    final cards = _store.allCards;
    return SingleChildScrollView(
      child: Wrap(
        spacing: 14,
        runSpacing: 14,
        children: [
          for (int i = 0; i < cards.length; i++)
            GestureDetector(
              onTap: () => _handleCardTap(cards[i]),
              child: Container(
                width: 260,
                height: i.isEven ? 240 : 170,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  gradient: VCardHues.byId(cards[i].color).surfaceGradient(opacity: 0.45),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: VColors.glassHighlight),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(cards[i].type, style: VType.caption.copyWith(color: VColors.textPrimary)),
                    const SizedBox(height: 4),
                    Text(cards[i].title, style: VType.heading),
                    const SizedBox(height: 4),
                    Text(cards[i].subtitle, maxLines: 2, overflow: TextOverflow.ellipsis, style: VType.footnote),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// R78 Swimlane Counterpart Board (Rows by Type × Columns by Status)
  Widget _buildSwimlaneBoardView() {
    final types = _store.cardTypes.where((t) => _store.allCards.any((c) => c.type == t)).toList();
    final cols = _store.columnKeys;

    return ListView.separated(
      itemCount: types.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, idx) {
        final t = types[idx];
        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: VColors.fillCell,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: VColors.glassBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Swimlane · $t', style: VType.callout.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final col in cols)
                      Container(
                        width: 240,
                        margin: const EdgeInsets.only(right: 10),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: VColors.fillRecessed,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(col, style: VType.caption.copyWith(color: VColors.textSecondary, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 6),
                            for (final c in _store.cardsFor(col).where((c) => c.type == t))
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: SmartGenPhysicalCardTile(
                                  card: c,
                                  store: _store,
                                  isSelected: _selectedCardIds.contains(c.id),
                                  isFlipped: _flippedCardIds.contains(c.id),
                                  multiSelectMode: _multiSelectMode,
                                  onTap: () => _handleCardTap(c),
                                  onFlip: () => _toggleFlip(c),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// R25, R71, R87, R91: Smart Canvas View with Non-Overlapping 2D CanvasPlane (5_ARGON_6420)
  /// Features 24.0 dot step CustomPaint, max 10 canvases ceiling, max 999 cards,
  /// and seamless switching between Non-Overlapping Wrap Flow Layout and Freeform Drag & Drop.
  Widget _buildSpatialCanvasView() {
    final canvas = _store.activeCanvas;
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
                    for (int i = 0; i < _store.canvases.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: VTabPill(
                          label: _store.canvases[i].name,
                          selected: i == _store.activeCanvasIndex,
                          onTap: () => _store.selectCanvas(i),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            // 2D Non-Overlapping CanvasPlane layout toggle (5_ARGON_6420)
            VTabPill(
              label: _canvasFlowMode ? '2D Non-Overlapping Plane' : 'Spatial Freeform Plane',
              selected: true,
              leading: Icon(_canvasFlowMode ? Icons.grid_view_rounded : Icons.open_with_rounded, size: 14, color: VColors.textPrimary),
              onTap: () => setState(() => _canvasFlowMode = !_canvasFlowMode),
            ),
            const SizedBox(width: 8),
            Text('${_store.canvases.length} / 10 Canvases', style: VType.caption),
            const SizedBox(width: 8),
            VCircleIconButton(
              icon: Icons.add_box_rounded,
              tooltip: 'Add Named Canvas (Max 10)',
              onTap: () {
                _store.addCanvas(
                  name: 'Spatial Scene ${_store.canvases.length + 1}',
                  canvasType: 'Glass',
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              gradient: VCardHues.byId(canvas.colorHue).surfaceGradient(opacity: 0.14),
              borderRadius: BorderRadius.circular(VRadius.lg),
              border: Border.all(color: VColors.glassBorder),
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 5_ARGON_6420 / R71: 24.0 dot step dot grid painter
                const Positioned.fill(
                  child: CustomPaint(
                    painter: CanvasGridPainter(step: 24.0),
                  ),
                ),
                Positioned(
                  right: 14,
                  top: 10,
                  child: Text(
                    '${canvas.name} · Type: ${canvas.canvasType} · ${_canvasFlowMode ? 'Non-Overlapping Flow (R71)' : 'Freeform Drag & Drop (R91)'}',
                    style: VType.caption,
                  ),
                ),
                if (_canvasFlowMode)
                  // 5_ARGON_6420 Non-Overlapping 2D Canvas Flow Layout
                  EdgeFade(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 36, 16, 16),
                      child: Wrap(
                        spacing: 14,
                        runSpacing: 14,
                        children: [
                          for (final (idx, card) in _store.allCards.indexed)
                            Transform.rotate(
                              angle: (idx.isEven ? -0.012 : 0.012),
                              child: SizedBox(
                                width: 260,
                                child: SmartGenPhysicalCardTile(
                                  card: card,
                                  store: _store,
                                  isSelected: _selectedCardIds.contains(card.id),
                                  isFlipped: _flippedCardIds.contains(card.id),
                                  multiSelectMode: _multiSelectMode,
                                  onTap: () => _handleCardTap(card),
                                  onFlip: () => _toggleFlip(card),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  )
                else
                  // Spatial Drag & Drop Placement Mode (R91)
                  Stack(
                    children: [
                      for (final placement in canvas.placements)
                        Builder(
                          builder: (context) {
                            final card = _store.findCardById(placement.cardId);
                            if (card == null) return const SizedBox.shrink();
                            return Positioned(
                              left: placement.x,
                              top: placement.y,
                              width: 265,
                              child: GestureDetector(
                                onPanUpdate: (details) {
                                  _store.updateCanvasPlacement(
                                    card.id,
                                    placement.x + details.delta.dx,
                                    placement.y + details.delta.dy,
                                  );
                                },
                                child: SmartGenPhysicalCardTile(
                                  card: card,
                                  store: _store,
                                  isSelected: _selectedCardIds.contains(card.id),
                                  isFlipped: _flippedCardIds.contains(card.id),
                                  multiSelectMode: _multiSelectMode,
                                  onTap: () => _handleCardTap(card),
                                  onFlip: () => _toggleFlip(card),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// R22, R26, R90: Full & Slide-Out Smart Genie Automation View (Pro/Elite Gating + Elite Coding Agent)
  Widget _buildFullGenieView() => _buildGenieCore(isSlideOut: false);

  Widget _buildGenieSlideOutDrawer() {
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        width: 380,
        margin: const EdgeInsets.only(left: 16),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xD9101218),
          borderRadius: BorderRadius.circular(VRadius.card),
          border: Border.all(color: VColors.glassHighlight),
        ),
        child: _buildGenieCore(isSlideOut: true),
      ),
    );
  }

  Widget _buildGenieCore({required bool isSlideOut}) {
    final isLocked = _store.activeTier == UserTier.free;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Text('Smart Genie', style: VType.heading),
            const SizedBox(width: 8),
            // Tier Switcher for verifying Free Lock vs Pro vs Elite Coding Agent (R22/R26/R90)
            for (final tier in UserTier.values)
              Padding(
                padding: const EdgeInsets.only(right: 4),
                child: GestureDetector(
                  onTap: () => _store.setTier(tier),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _store.activeTier == tier ? VColors.accentBlue : VColors.fillCell,
                      borderRadius: BorderRadius.circular(VRadius.pill),
                    ),
                    child: Text(
                      tier.name.toUpperCase(),
                      style: VType.caption.copyWith(color: VColors.textPrimary, fontSize: 10, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            const Spacer(),
            VCircleIconButton(
              icon: Icons.add_comment_rounded,
              tooltip: 'New Genie Conversation',
              size: 28,
              onTap: _store.startNewGenieConversation,
            ),
            if (isSlideOut) ...[
              const SizedBox(width: 6),
              VCircleIconButton(
                icon: Icons.close_rounded,
                tooltip: 'Close Slide-Out',
                size: 28,
                onTap: () => setState(() => _showGenieSlideOut = false),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: VColors.fillRecessed,
            borderRadius: BorderRadius.circular(VRadius.sm),
          ),
          child: Text(
            isLocked
                ? 'Free Tier: Genie workspace automation is locked. Upgrade to Pro (\$19.99) or Elite (\$49.99).'
                : (_store.codingAgentAttached
                    ? 'Elite Tier: Python 3.12 Coding Agent (#COD-01) active. Sandboxed to card fields.'
                    : 'Pro Tier: Genie active. Ask to batch-update card priority, refactor types, or link items.'),
            style: VType.caption.copyWith(color: isLocked ? VColors.accentOrange : VColors.textPrimary),
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ListView.separated(
            itemCount: _store.genieMessages.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final msg = _store.genieMessages[idx];
              final isUser = msg.sender == 'user';
              final isCoding = msg.sender == 'coding_agent';
              return Align(
                alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 320),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isUser
                        ? VColors.accentBlue.withValues(alpha: 0.35)
                        : (isCoding ? VColors.accentGreen.withValues(alpha: 0.28) : VColors.fillCell),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isUser
                          ? VColors.accentBlue
                          : (isCoding ? VColors.accentGreen : VColors.glassBorder),
                      width: 0.8,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isUser ? Icons.person_rounded : (isCoding ? Icons.terminal_rounded : Icons.auto_awesome_rounded),
                            size: 13,
                            color: isUser ? VColors.accentBlue : (isCoding ? VColors.accentGreen : VColors.accentPurple),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isUser ? 'You' : (isCoding ? 'Coding Agent (Elite)' : 'Smart Genie'),
                            style: VType.caption.copyWith(fontWeight: FontWeight.w700, fontSize: 10),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(msg.text, style: VType.body.copyWith(fontSize: 13)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        // Genie instruction prompt field
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _genieCtrl,
                enabled: !isLocked,
                style: VType.callout,
                decoration: InputDecoration(
                  hintText: isLocked ? 'Genie is locked on Free Tier...' : 'Instruct Smart Genie...',
                  hintStyle: VType.caption,
                  filled: true,
                  fillColor: VColors.fillRecessed,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(VRadius.pill),
                    borderSide: const BorderSide(color: VColors.glassBorder),
                  ),
                ),
                onSubmitted: (txt) async {
                  if (txt.trim().isEmpty) return;
                  _genieCtrl.clear();
                  await _store.callAiApi(txt.trim());
                },
              ),
            ),
            const SizedBox(width: 6),
            VCircleIconButton(
              icon: Icons.arrow_upward_rounded,
              tooltip: 'Send Instruction to Genie',
              selected: !isLocked,
              onTap: () async {
                final txt = _genieCtrl.text.trim();
                if (txt.isEmpty) return;
                _genieCtrl.clear();
                await _store.callAiApi(txt);
              },
            ),
          ],
        ),
      ],
    );
  }

  /// R71: New Card Type Picker Platter
  Widget _buildNewCardTypePicker() {
    return Align(
      alignment: Alignment.topRight,
      child: Container(
        width: 300,
        margin: const EdgeInsets.only(top: 48, right: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xE6141620),
          borderRadius: BorderRadius.circular(VRadius.card),
          border: Border.all(color: VColors.glassHighlight),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('New Card Type', style: VType.callout.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                VCircleIconButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Close Type Picker',
                  size: 26,
                  onTap: () => setState(() => _showNewTypePicker = false),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (int i = 0; i < _store.cardTypes.length; i++)
                  GestureDetector(
                    onTap: () {
                      final created = _store.createDefaultCardOfType(_store.cardTypes[i]);
                      setState(() {
                        _showNewTypePicker = false;
                        _activeEditCard = created;
                      });
                    },
                    child: Container(
                      width: 132,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: VColors.fillCell,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: VColors.glassBorder),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: VCardHues.palette[(i + 1) % VCardHues.palette.length].primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(_store.cardTypes[i], style: VType.callout),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// R81: Statistics Floating Panel (Total, Priority, Urgent, With Deadline + Breakdown by Column and Type)
  Widget _buildStatisticsFloatingPanel() {
    final cards = _store.allCards;
    final urgentCount = cards.where((c) => c.urgent).length;
    final priorityCount = cards.where((c) => c.priority.contains('P0') || c.priority.contains('P1')).length;
    final deadlineCount = cards.where((c) => c.dueDate.isNotEmpty).length;

    return Align(
      alignment: Alignment.topRight,
      child: Container(
        width: 340,
        margin: const EdgeInsets.only(top: 48, right: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xE612141C),
          borderRadius: BorderRadius.circular(VRadius.card),
          border: Border.all(color: VColors.glassHighlight),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Workspace Statistics', style: VType.callout.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                VCircleIconButton(
                  icon: Icons.close_rounded,
                  tooltip: 'Close Statistics Panel',
                  size: 26,
                  onTap: () => setState(() => _showStatsPanel = false),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _statMetric('Total', '${cards.length}'),
                _statMetric('Priority', '$priorityCount'),
                _statMetric('Urgent', '$urgentCount'),
                _statMetric('Deadlines', '$deadlineCount'),
              ],
            ),
            const Divider(color: VColors.glassBorder, height: 18),
            Text('By Column', style: VType.caption.copyWith(color: VColors.textPrimary, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            for (final col in _store.columnKeys)
              Text('$col: ${_store.cardsFor(col).length}', style: VType.caption),
            const SizedBox(height: 8),
            Text('By Type', style: VType.caption.copyWith(color: VColors.textPrimary, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            for (final t in _store.cardTypes)
              if (cards.any((c) => c.type == t))
                Text('$t: ${cards.where((c) => c.type == t).length}', style: VType.caption),
          ],
        ),
      ),
    );
  }

  Widget _statMetric(String label, String val) {
    return Column(
      children: [
        Text(val, style: VType.title2),
        Text(label, style: VType.caption),
      ],
    );
  }

  /// R79: Multi-Select Floating Batch Action Toolbar
  Widget _buildMultiSelectFloatingToolbar() {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Center(
        child: VFloatingOrnament(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Text('${_selectedCardIds.length} Selected', style: VType.callout),
              ),
              VTabPill(
                label: 'Mark Urgent',
                onTap: () {
                  for (final id in _selectedCardIds) {
                    final c = _store.findCardById(id);
                    if (c != null) c.urgent = true;
                  }
                  _store.checkDeadlines();
                  setState(() {});
                },
              ),
              VTabPill(
                label: 'Confirm Bulk Delete',
                onTap: () {
                  _store.bulkDeleteCards(Set<String>.from(_selectedCardIds));
                  setState(() {
                    _selectedCardIds.clear();
                    _multiSelectMode = false;
                  });
                },
              ),
              VTabPill(
                label: 'Cancel',
                onTap: () => setState(() {
                  _selectedCardIds.clear();
                  _multiSelectMode = false;
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// R27, R72, R73, R83, R84, R89: In-Place Card Attribute Inspector & Cover Swatch Sheet
  Widget _buildInlineCardInspector(SgCard card) {
    final otherCards = _store.allCards.where((c) => c.id != card.id).toList();
    return Align(
      alignment: Alignment.centerRight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: Container(
          width: 390,
          margin: const EdgeInsets.only(left: 16),
          decoration: BoxDecoration(
            color: const Color(0xEB101218),
            borderRadius: BorderRadius.circular(VRadius.card),
            border: Border.all(color: VColors.glassHighlight),
          ),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: VCardHues.byId(card.color).surfaceGradient(opacity: 0.28),
              borderRadius: BorderRadius.circular(VRadius.card),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text('Inline Card Inspector', style: VType.heading),
                      const Spacer(),
                      VCircleIconButton(
                        icon: Icons.delete_outline_rounded,
                        tooltip: 'Delete Card',
                        size: 28,
                        onTap: () {
                          _store.dismissCard(card.id);
                          setState(() => _activeEditCard = null);
                        },
                      ),
                      const SizedBox(width: 6),
                      VCircleIconButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Close Inspector',
                        size: 28,
                        onTap: () => setState(() => _activeEditCard = null),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    initialValue: card.title,
                    style: VType.title2,
                    decoration: const InputDecoration(labelText: 'Title', isDense: true),
                    onChanged: (v) {
                      card.title = v;
                      _store.updateCardInPlace(card);
                    },
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    initialValue: card.subtitle,
                    maxLines: 3,
                    style: VType.body,
                    decoration: const InputDecoration(labelText: 'Description (Use --- to split Notebook pages)', isDense: true),
                    onChanged: (v) {
                      card.subtitle = v;
                      card.notebookPages = v.split('---').map((s) => s.trim()).toList();
                      _store.updateCardInPlace(card);
                    },
                  ),
                  const SizedBox(height: 10),
                  // R89: Cover Swatch Sheet (Full-Card Surface Tint)
                  Text('Cover & Full-Surface Tint (PRD R70 / R89)', style: VType.caption.copyWith(color: VColors.textPrimary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final hue in VCardHues.palette)
                        GestureDetector(
                          onTap: () {
                            card.color = hue.id;
                            _store.updateCardInPlace(card);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: hue.primary.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(VRadius.pill),
                              border: Border.all(
                                color: card.color == hue.id ? VColors.textPrimary : VColors.glassBorder,
                                width: card.color == hue.id ? 1.5 : 0.8,
                              ),
                            ),
                            child: Text(hue.label, style: VType.caption.copyWith(color: VColors.textPrimary, fontSize: 10)),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // R74: Private Notes on Back of Card
                  TextFormField(
                    initialValue: card.privateNotes,
                    style: VType.callout,
                    decoration: const InputDecoration(labelText: 'Private Notes (Revealed on 180° 3D Flip)', isDense: true),
                    onChanged: (v) {
                      card.privateNotes = v;
                      _store.updateCardInPlace(card);
                    },
                  ),
                  const SizedBox(height: 10),
                  // R83: Bidirectional Relational Graph Embedding
                  Text('Bidirectional Embedded Cards (PRD R55 / R83)', style: VType.caption.copyWith(color: VColors.textPrimary)),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final other in otherCards)
                        GestureDetector(
                          onTap: () {
                            if (card.embeddedCardIds.contains(other.id)) {
                              _store.unlinkCardsBidirectional(card.id, other.id);
                            } else {
                              _store.linkCardsBidirectional(card.id, other.id);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: card.embeddedCardIds.contains(other.id) ? VColors.accentBlue : VColors.fillCell,
                              borderRadius: BorderRadius.circular(VRadius.pill),
                            ),
                            child: Text(
                              '⇄ ${other.title}',
                              style: VType.caption.copyWith(color: VColors.textPrimary, fontSize: 10),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
