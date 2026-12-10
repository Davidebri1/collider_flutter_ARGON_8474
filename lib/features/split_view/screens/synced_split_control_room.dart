import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../core/vision/vision_kit.dart';
import '../models/synced_split_controller.dart';

/// Synced multi-pane split view control room (2, 3 or 4 splits).
///
/// The control room renders one bounded window: it never stretches to the
/// screen edges, the environment stays visible on every side, and every state
/// change is animated with the repo motion tokens.
class SyncedSplitControlRoom extends StatefulWidget {
  /// Closes the control room. The host owns the flag that shows it.
  final VoidCallback onClose;

  /// Optional: opens the matching full surface for the content kind of a tab.
  /// The control room never mounts another surface itself.
  final void Function(SplitContentKind kind)? onOpenFullSurface;

  /// When the host already animates the reveal (the app's surface host), the
  /// control room must not run a second entrance animation on top of it.
  final bool animateEntrance;

  const SyncedSplitControlRoom({
    super.key,
    required this.onClose,
    this.onOpenFullSurface,
    this.animateEntrance = true,
  });

  @override
  State<SyncedSplitControlRoom> createState() => _SyncedSplitControlRoomState();
}

class _SyncedSplitControlRoomState extends State<SyncedSplitControlRoom> {
  final SyncedSplitController _ctrl = SyncedSplitController.instance;
  bool _entered = false;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_rebuild);
    if (!widget.animateEntrance) {
      _entered = true;
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _entered = true);
      });
    }
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctrl.removeListener(_rebuild);
    super.dispose();
  }

  // ---------------------------------------------------------------- dialogues

  void _promptSparseIndexCreation(SplitPaneState pane) {
    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: VGlass(
            material: VMaterial.modal,
            radius: VRadius.card,
            padding: const EdgeInsets.fromLTRB(VSpace.lg, VSpace.md, VSpace.lg, VSpace.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Add tab index',
                        style: VType.headline(weight: FontWeight.w700),
                      ),
                    ),
                    VCircleButton(
                      icon: Icons.close_rounded,
                      size: 24,
                      tooltip: 'Close',
                      onTap: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: VSpace.xxs),
                Text(pane.paneLabel, style: VType.caption()),
                const SizedBox(height: VSpace.xs),
                Text(
                  'Indexes run #1 to #10. Any index can be created on its own.',
                  style: VType.footnote(),
                ),
                const SizedBox(height: VSpace.md),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: List.generate(10, (i) {
                    final idx = i + 1;
                    final exists = pane.tabs.containsKey(idx);
                    return _SplitPill(
                      label: exists ? '#$idx' : '+ #$idx',
                      selected: !exists,
                      onTap: () {
                        Navigator.of(ctx).pop();
                        if (exists) {
                          _ctrl.selectTabInPane(pane.paneId, idx);
                        } else {
                          _ctrl.createSparseTab(pane.paneId, idx);
                        }
                      },
                    );
                  }),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showOpenInTabMenu(
    SplitPaneState pane,
    String itemName,
    SplitContentKind kind,
  ) {
    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      builder: (ctx) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 340),
          child: VGlass(
            material: VMaterial.modal,
            radius: VRadius.card,
            padding: const EdgeInsets.fromLTRB(VSpace.lg, VSpace.md, VSpace.lg, VSpace.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Open "$itemName" in a split tab',
                  style: VType.headline(weight: FontWeight.w700),
                ),
                const SizedBox(height: VSpace.xs),
                Text(
                  'The tab opens in the background, or takes focus immediately.',
                  style: VType.footnote(),
                ),
                const SizedBox(height: VSpace.md),
                Row(
                  children: [
                    Expanded(
                      child: VButton(
                        label: 'Background',
                        dense: true,
                        variant: VButtonVariant.secondary,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _ctrl.openItemInNewSplitTab(
                            targetPaneId: pane.paneId,
                            title: itemName,
                            kind: kind,
                            subtitle: 'Opened in a background split tab',
                            takeFocus: false,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: VSpace.xs),
                    Expanded(
                      child: VButton(
                        label: 'Take focus',
                        dense: true,
                        variant: VButtonVariant.secondary,
                        onTap: () {
                          Navigator.of(ctx).pop();
                          _ctrl.openItemInNewSplitTab(
                            targetPaneId: pane.paneId,
                            title: itemName,
                            kind: kind,
                            subtitle: 'Opened with immediate focus',
                            takeFocus: true,
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------------- pieces

  Widget _buildTabStrip(SplitPaneState pane) {
    final keys = pane.tabs.keys.toList()..sort();
    final signature =
        keys.map((k) => '$k:${pane.tabs[k]!.title}').join('|');
    final narrow = MediaQuery.sizeOf(context).width < 600;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          AnimatedSize(
            duration: VMotion.fast,
            curve: Curves.easeOutCubic,
            child: AnimatedSwitcher(
              duration: VMotion.fast,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeOutCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SizeTransition(
                  sizeFactor: animation,
                  axis: Axis.horizontal,
                  child: child,
                ),
              ),
              child: Row(
                key: ValueKey(signature),
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final idx in keys) ...[
                    if (idx != keys.first) const SizedBox(width: 6),
                    _TabChip(
                      slot: pane.tabs[idx]!,
                      isSelected: pane.activeTabIndex == idx,
                      maxTitleWidth: narrow ? 64 : 110,
                      onTap: () => _ctrl.selectTabInPane(pane.paneId, idx),
                      onRemove: () => _ctrl.removeTab(pane.paneId, idx),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),
          VCircleButton(
            icon: Icons.add_rounded,
            tooltip: 'Add tab index',
            size: 26,
            onTap: () => _promptSparseIndexCreation(pane),
          ),
        ],
      ),
    );
  }

  Widget _buildBlankChooser(SplitPaneState pane, SplitTabSlot slot) {
    const options = [
      ('In-App Browser', SplitContentKind.webBrowser, 'Web view, proxy pages, tab strip'),
      ('Files', SplitContentKind.fileManager, 'Preview and organize downloaded assets'),
      ('Documents', SplitContentKind.docProcessor, 'PDF, DOCX and markdown processor'),
      ('Smart Gen Board', SplitContentKind.smartGenBoard, 'Kanban boards, cards and tables'),
      ('Media & Audio', SplitContentKind.mediaPlayer, 'Playback and audio monitor'),
      ('Research Feed', SplitContentKind.newsApp, 'Ticker summaries and source documents'),
    ];

    return Padding(
      padding: const EdgeInsets.all(VSpace.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tab #${slot.index} — content source',
            style: VType.callout(weight: FontWeight.w600),
          ),
          const SizedBox(height: VSpace.xs),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 220,
                mainAxisSpacing: 6,
                crossAxisSpacing: 6,
                childAspectRatio: 2.4,
              ),
              itemCount: options.length,
              itemBuilder: (context, i) {
                final opt = options[i];
                return VPress(
                  onTap: () => _ctrl.assignContentToTab(
                    pane.paneId,
                    slot.index,
                    title: opt.$1,
                    kind: opt.$2,
                    subtitle: opt.$3,
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: VSpace.sm,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: VColors.fillCell,
                      borderRadius: BorderRadius.circular(VRadius.sm),
                      border: Border.all(color: VColors.borderLight, width: 0.8),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          opt.$1,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VType.callout(weight: FontWeight.w600),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          opt.$3,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: VType.caption(),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaneContent(SplitPaneState pane, SplitTabSlot? slot) {
    if (slot == null || slot.kind == SplitContentKind.blankChooser) {
      return _buildBlankChooser(
        pane,
        slot ??
            SplitTabSlot(
              index: pane.activeTabIndex,
              title: 'Blank',
              kind: SplitContentKind.blankChooser,
            ),
      );
    }

    final surface = _surfaceLabel(slot.kind);

    return Container(
      padding: const EdgeInsets.all(VSpace.md),
      decoration: BoxDecoration(
        color: VColors.fillRecessed,
        borderRadius: BorderRadius.circular(VRadius.md),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '[Tab #${slot.index}] ${slot.title}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VType.headline(weight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: VSpace.xs),
                Text(pane.paneLabel, style: VType.caption()),
              ],
            ),
            const SizedBox(height: 4),
            Text(slot.subtitle, style: VType.footnote()),
            const SizedBox(height: VSpace.sm),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final asset in slot.droppedAssets)
                  LongPressDraggable<String>(
                    data: asset,
                    feedback: Material(
                      color: Colors.transparent,
                      child: _SplitPill(label: asset, selected: true),
                    ),
                    child: VPress(
                      onTap: () => _showOpenInTabMenu(
                        pane,
                        asset,
                        SplitContentKind.fileManager,
                      ),
                      child: _SplitPill(label: asset, selected: true),
                    ),
                  ),
              ],
            ),
            if (surface != null && widget.onOpenFullSurface != null) ...[
              const SizedBox(height: VSpace.sm),
              Align(
                alignment: Alignment.centerRight,
                child: _SplitPill(
                  icon: Icons.open_in_new_rounded,
                  label: 'Open $surface',
                  selected: true,
                  onTap: () => widget.onOpenFullSurface!(slot.kind),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildPaneCard(SplitPaneState pane) {
    final slot = pane.activeSlot;

    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) {
        _ctrl.dropAssetIntoPane(pane.paneId, details.data);
      },
      builder: (context, candidates, _) {
        final hovering = candidates.isNotEmpty;
        return AnimatedContainer(
          duration: VMotion.fast,
          curve: Curves.easeOutCubic,
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: hovering ? VColors.fillActive : VColors.fillCell,
            borderRadius: BorderRadius.circular(VRadius.md),
            border: Border.all(
              color: hovering
                  ? VColors.accentCyan
                  : (pane.isSynced
                      ? VColors.accentCyan.withValues(alpha: 0.34)
                      : VColors.borderLight),
              width: hovering ? 1.4 : 0.8,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _SplitPill(
                    icon: pane.isSynced
                        ? Icons.link_rounded
                        : Icons.link_off_rounded,
                    label: pane.isSynced ? 'Synced' : 'Unlinked',
                    selected: pane.isSynced,
                    onTap: () => _ctrl.togglePaneSync(pane.paneId),
                  ),
                  const SizedBox(width: VSpace.xs),
                  Expanded(child: _buildTabStrip(pane)),
                  const SizedBox(width: VSpace.xxs),
                  VCircleButton(
                    icon: Icons.remove_rounded,
                    tooltip: 'Minimize pane',
                    size: 26,
                    onTap: () => _ctrl.togglePaneMinimized(pane.paneId),
                  ),
                  const SizedBox(width: 4),
                  VCircleButton(
                    icon: Icons.open_in_full_rounded,
                    tooltip: 'Expand pane',
                    size: 26,
                    onTap: () => _ctrl.togglePaneMaximized(pane.paneId),
                  ),
                ],
              ),
              AnimatedSize(
                duration: VMotion.fast,
                curve: Curves.easeOutCubic,
                alignment: Alignment.topCenter,
                child: pane.pendingMissingSyncIndex == null
                    ? const SizedBox(width: double.infinity)
                    : _MissingSyncBanner(
                        paneLabel: pane.paneLabel,
                        index: pane.pendingMissingSyncIndex!,
                        onCreate: () => _ctrl.createSparseTab(
                          pane.paneId,
                          pane.pendingMissingSyncIndex!,
                        ),
                        onDismiss: () =>
                            _ctrl.dismissMissingSyncPrompt(pane.paneId),
                      ),
              ),
              const SizedBox(height: VSpace.xs),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    AnimatedOpacity(
                      duration: VMotion.base,
                      curve: Curves.easeOutCubic,
                      opacity: pane.isMinimized ? 0 : 1,
                      child: IgnorePointer(
                        ignoring: pane.isMinimized,
                        child: _buildPaneContent(pane, slot),
                      ),
                    ),
                    IgnorePointer(
                      child: AnimatedOpacity(
                        duration: VMotion.base,
                        curve: Curves.easeOutCubic,
                        opacity: pane.isMinimized ? 1 : 0,
                        child: Center(
                          child: Text(
                            '${pane.paneLabel} — minimized',
                            style: VType.caption(),
                          ),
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
    );
  }

  // ------------------------------------------------------------------- layout

  SplitPaneState? _maximizedPane(List<SplitPaneState> panes) {
    for (final p in panes) {
      if (p.isMaximizedInWindow && !p.isMinimized) return p;
    }
    return null;
  }

  String _layoutSignature(List<SplitPaneState> panes) {
    final maximized = _maximizedPane(panes);
    return '${_ctrl.splitCount}|${maximized?.paneId ?? ''}';
  }

  Widget _buildPaneGrid(List<SplitPaneState> panes) {
    final maximized = _maximizedPane(panes);
    if (maximized != null) {
      return _buildPaneCard(maximized);
    }
    if (_ctrl.splitCount == 2) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _buildPaneCard(panes[0])),
          Expanded(child: _buildPaneCard(panes[1])),
        ],
      );
    }
    if (_ctrl.splitCount == 3) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _buildPaneCard(panes[0])),
                Expanded(child: _buildPaneCard(panes[1])),
              ],
            ),
          ),
          Expanded(child: _buildPaneCard(panes[2])),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildPaneCard(panes[0])),
              Expanded(child: _buildPaneCard(panes[1])),
            ],
          ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildPaneCard(panes[2])),
              Expanded(child: _buildPaneCard(panes[3])),
            ],
          ),
        ),
      ],
    );
  }

  /// The window names the pairing it is actually holding, so the header says
  /// what the user is looking at rather than a generic label.
  String get _workspaceLabel {
    var browser = false;
    var board = false;
    for (final pane in _ctrl.activePanes) {
      for (final slot in pane.tabs.values) {
        if (slot.kind == SplitContentKind.webBrowser) browser = true;
        if (slot.kind == SplitContentKind.smartGenBoard) board = true;
      }
    }
    if (browser && board) return 'Paired Workspace (Browser + Smart Gen)';
    if (browser) return 'Paired Workspace (Browser)';
    if (board) return 'Paired Workspace (Smart Gen)';
    return 'Paired Workspace';
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(VSpace.md, VSpace.sm, VSpace.md, VSpace.sm),
      child: Row(
        children: [
          VCircleButton(
            icon: Icons.close_rounded,
            tooltip: 'Close split view',
            onTap: widget.onClose,
          ),
          const SizedBox(width: VSpace.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Split View',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VType.headline(weight: FontWeight.w600),
                ),
                const SizedBox(height: 1),
                Text(
                  _workspaceLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VType.caption(color: VColors.textSecondary),
                ),
              ],
            ),
          ),
          _SplitPill(
            icon: _ctrl.globalSyncEnabled
                ? Icons.link_rounded
                : Icons.link_off_rounded,
            label: _ctrl.globalSyncEnabled ? 'Sync on' : 'Sync off',
            selected: _ctrl.globalSyncEnabled,
            onTap: () => _ctrl.toggleGlobalSync(),
          ),
        ],
      ),
    );
  }

  Widget _splitCountRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(VSpace.md, VSpace.xs, VSpace.md, VSpace.xs),
      child: Row(
        children: [
          for (final count in const [2, 3, 4]) ...[
            if (count > 2) const SizedBox(width: 6),
            _SplitPill(
              label: '$count splits',
              selected: _ctrl.splitCount == count,
              onTap: () => _ctrl.setSplitCount(count),
            ),
          ],
        ],
      ),
    );
  }

  String? _surfaceLabel(SplitContentKind kind) => switch (kind) {
        SplitContentKind.webBrowser => 'In-App Browser',
        SplitContentKind.fileManager => 'Files',
        SplitContentKind.docProcessor => 'Documents',
        SplitContentKind.smartGenBoard => 'Smart Gen',
        SplitContentKind.mediaPlayer => 'Media & Audio',
        SplitContentKind.newsApp || SplitContentKind.blankChooser => null,
      };

  @override
  Widget build(BuildContext context) {
    final panes = _ctrl.activePanes;
    final reduced = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final entrance = reduced ? Duration.zero : VMotion.base;

    final window = LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.hasBoundedWidth ? constraints.maxWidth : 1180.0;
        final maxH = constraints.hasBoundedHeight ? constraints.maxHeight : 780.0;
        final width =
            math.min(maxW - 32, 1180.0).clamp(320.0, 1180.0).toDouble();
        final height =
            math.min(maxH - 24, 780.0).clamp(360.0, 780.0).toDouble();

        return Center(
          child: SizedBox(
            width: width,
            height: height,
            child: VGlass(
              material: VMaterial.work,
              radius: VRadius.xl,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _header(),
                  const Divider(
                    height: 1,
                    thickness: 0.5,
                    color: VColors.borderLight,
                  ),
                  _splitCountRow(),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: VMotion.base,
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeOutCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: child,
                      ),
                      child: KeyedSubtree(
                        key: ValueKey(_layoutSignature(panes)),
                        child: _buildPaneGrid(panes),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );

    return AnimatedOpacity(
      duration: entrance,
      curve: Curves.easeOutCubic,
      opacity: _entered ? 1 : 0,
      child: AnimatedSlide(
        duration: entrance,
        curve: Curves.easeOutCubic,
        offset: _entered ? Offset.zero : const Offset(0, 0.02),
        child: window,
      ),
    );
  }
}

/// Capsule control used across the control room: split counts, sync state,
/// tab index creation and the open-in-tab actions.
class _SplitPill extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  const _SplitPill({
    required this.label,
    this.icon,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: label,
      child: VPress(
        onTap: onTap,
        child: AnimatedContainer(
          duration: VMotion.fast,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: selected ? VColors.fillActive : VColors.fillRecessed,
            borderRadius: BorderRadius.circular(VRadius.full),
            border: Border.all(
              color: selected
                  ? VColors.accentCyan.withValues(alpha: 0.55)
                  : VColors.borderLight,
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 12,
                  color: selected ? VColors.accentCyan : VColors.textSecondary,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VType.caption(
                  color: selected ? VColors.textPrimary : VColors.textSecondary,
                  weight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One tab in a pane's thumbnail strip.
class _TabChip extends StatelessWidget {
  final SplitTabSlot slot;
  final bool isSelected;
  final double maxTitleWidth;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _TabChip({
    required this.slot,
    required this.isSelected,
    required this.maxTitleWidth,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      container: true,
      label: '#${slot.index} ${slot.title}',
      child: VPress(
        onTap: onTap,
        child: AnimatedContainer(
          duration: VMotion.fast,
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: isSelected ? VColors.fillActive : VColors.fillRecessed,
            borderRadius: BorderRadius.circular(VRadius.sm),
            border: Border.all(
              color: isSelected
                  ? VColors.accentCyan.withValues(alpha: 0.55)
                  : VColors.borderLight,
              width: isSelected ? 1.0 : 0.7,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: isSelected
                      ? VColors.accentCyan.withValues(alpha: 0.22)
                      : VColors.overlayLight,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  '#${slot.index}',
                  style: VType.caption(
                    color: VColors.textPrimary,
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxTitleWidth),
                child: Text(
                  slot.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VType.caption(
                    color:
                        isSelected ? VColors.textPrimary : VColors.textSecondary,
                    weight: isSelected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              VPress(
                onTap: onRemove,
                child: const Icon(
                  Icons.close_rounded,
                  size: 12,
                  color: VColors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Non-invasive notice shown when a synced pane selects an index this window
/// does not hold yet.
class _MissingSyncBanner extends StatelessWidget {
  final String paneLabel;
  final int index;
  final VoidCallback onCreate;
  final VoidCallback onDismiss;

  const _MissingSyncBanner({
    required this.paneLabel,
    required this.index,
    required this.onCreate,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(
        horizontal: VSpace.sm,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: VColors.accentCyan.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(VRadius.sm),
        border: Border.all(
          color: VColors.accentCyan.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Synced tab #$index is not present in $paneLabel.',
              style: VType.caption(color: VColors.textPrimary),
            ),
          ),
          const SizedBox(width: VSpace.xxs),
          _SplitPill(
            label: 'Create #$index',
            selected: true,
            onTap: onCreate,
          ),
          const SizedBox(width: 4),
          VPress(
            onTap: onDismiss,
            child: const Icon(
              Icons.close_rounded,
              size: 15,
              color: VColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
