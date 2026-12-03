import 'package:material_ui/material_ui.dart';
import '../../../core/vision/vision_kit.dart';
import '../../../core/vision/work_surface.dart';
import '../models/synced_split_controller.dart';

/// Bounded visionOS split-view control room (2/3/4 panes, sparse tabs #1..#10).
/// Drop-in implementation adapted to Collider vision kit (no external UI deps).
class SyncedSplitControlRoom extends StatefulWidget {
  final VoidCallback onClose;
  const SyncedSplitControlRoom({super.key, required this.onClose});

  @override
  State<SyncedSplitControlRoom> createState() => _SyncedSplitControlRoomState();
}

class _SyncedSplitControlRoomState extends State<SyncedSplitControlRoom> {
  final SyncedSplitController _ctrl = SyncedSplitController.instance;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_rebuild);
  }

  void _rebuild() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _ctrl.removeListener(_rebuild);
    super.dispose();
  }

  Future<void> _promptCreateTab(SplitPaneState pane) async {
    final idx = await showDialog<int>(
      context: context,
      barrierColor: const Color(0x66000000),
      builder: (ctx) => Center(
        child: VGlass(
          material: VMaterial.modal,
          radius: VRadius.card,
          padding: const EdgeInsets.all(VSpace.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Add Sparse Tab Index (#1–#10)', style: VType.headline(color: VColors.textPrimary, weight: FontWeight.w600)),
                const SizedBox(height: VSpace.xs),
                Text('Pick any index. Intermediate tabs are not required (e.g. create #7 without #5/#6).',
                    style: VType.callout(color: VColors.textSecondary)),
                const SizedBox(height: VSpace.md),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (int i = 1; i <= 10; i++)
                      Builder(builder: (_) {
                        final exists = pane.tabs.containsKey(i);
                        return VPress(
                          onTap: () => Navigator.of(ctx).pop(i),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: exists ? VColors.fillCell : VColors.fillActive.withValues(alpha: 0.35),
                              borderRadius: BorderRadius.circular(VRadius.full),
                              border: Border.all(color: exists ? VColors.borderSubtle : VColors.accentBlue.withValues(alpha: 0.5), width: 0.8),
                            ),
                            child: Text(exists ? '#$i (open)' : '+ #$i', style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w600)),
                          ),
                        );
                      }),
                  ],
                ),
                const SizedBox(height: VSpace.sm),
                Align(
                  alignment: Alignment.centerRight,
                  child: VPress(onTap: () => Navigator.of(ctx).pop(), child: Text('Cancel', style: VType.callout(color: VColors.textSecondary))),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (idx == null) return;
    if (pane.tabs.containsKey(idx)) {
      _ctrl.selectTabInPane(pane.paneId, idx);
    } else {
      _ctrl.createSparseTab(pane.paneId, idx);
    }
  }

  Future<void> _showOpenInTabMenu(SplitPaneState currentPane, String itemName, SplitContentKind kind) async {
    final takeFocus = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x66000000),
      builder: (ctx) => Center(
        child: VGlass(
          material: VMaterial.modal,
          radius: VRadius.card,
          padding: const EdgeInsets.all(VSpace.md),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Open "$itemName"', style: VType.headline(color: VColors.textPrimary, weight: FontWeight.w600)),
                const SizedBox(height: VSpace.xs),
                Text('Open in new split tab with focus, or in background to keep current view.',
                    style: VType.callout(color: VColors.textSecondary)),
                const SizedBox(height: VSpace.md),
                Row(children: [
                  Expanded(
                    child: VPress(
                      onTap: () => Navigator.of(ctx).pop(false),
                      child: Container(
                        height: 36, alignment: Alignment.center,
                        decoration: BoxDecoration(color: VColors.fillCell, borderRadius: BorderRadius.circular(VRadius.full), border: Border.all(color: VColors.borderSubtle, width: 0.7)),
                        child: Text('Background Tab', style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w600)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: VPress(
                      onTap: () => Navigator.of(ctx).pop(true),
                      child: Container(
                        height: 36, alignment: Alignment.center,
                        decoration: BoxDecoration(color: VColors.fillActive, borderRadius: BorderRadius.circular(VRadius.full), border: Border.all(color: VColors.accentBlue.withValues(alpha: 0.45), width: 0.8)),
                        child: Text('Take Focus', style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w600)),
                      ),
                    ),
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
    if (takeFocus == null) return;
    _ctrl.openItemInNewSplitTab(targetPaneId: currentPane.paneId, title: itemName, kind: kind, subtitle: takeFocus ? 'Opened with immediate focus' : 'Opened in background split tab', takeFocus: takeFocus);
  }

  @override
  Widget build(BuildContext context) {
    final panes = _ctrl.activePanes;
    return VWorkSurface(
      title: 'Split View Control Room (${_ctrl.splitCount} Splits)',
      onClose: widget.onClose,
      toolbarActions: [
        _pill(_ctrl.globalSyncEnabled ? 'Synced: ON' : 'Synced: OFF', selected: _ctrl.globalSyncEnabled, onTap: () => _ctrl.toggleGlobalSync()),
        const SizedBox(width: 6),
        for (final n in const [2, 3, 4]) ...[
          _pill('$n', selected: _ctrl.splitCount == n, onTap: () => _ctrl.setSplitCount(n)),
          if (n != 4) const SizedBox(width: 4),
        ],
      ],
      child: Padding(
        padding: const EdgeInsets.all(VSpace.xs),
        child: _layout(panes),
      ),
    );
  }

  Widget _pill(String label, {required bool selected, required VoidCallback onTap}) {
    return VPress(
      onTap: onTap,
      child: AnimatedContainer(
        duration: VMotion.fast,
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? VColors.fillActive : VColors.fillCell,
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(color: selected ? VColors.accentBlue.withValues(alpha: 0.45) : VColors.borderSubtle, width: 0.7),
        ),
        child: Text(label, style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w600)),
      ),
    );
  }

  Widget _layout(List<SplitPaneState> panes) {
    if (_ctrl.splitCount == 2) {
      return Column(children: [Expanded(child: _paneCard(panes[0])), Expanded(child: _paneCard(panes[1]))]);
    }
    if (_ctrl.splitCount == 3) {
      return Row(children: [
        Expanded(child: Column(children: [Expanded(child: _paneCard(panes[0])), Expanded(child: _paneCard(panes[1]))])),
        Expanded(child: _paneCard(panes[2])),
      ]);
    }
    return Column(children: [
      Expanded(child: Row(children: [Expanded(child: _paneCard(panes[0])), Expanded(child: _paneCard(panes[1]))])),
      Expanded(child: Row(children: [Expanded(child: _paneCard(panes[2])), Expanded(child: _paneCard(panes[3]))])),
    ]);
  }

  Widget _paneCard(SplitPaneState pane) {
    final slot = pane.activeSlot;
    return DragTarget<String>(
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (d) => _ctrl.dropAssetIntoPane(pane.paneId, d.data),
      builder: (context, candidate, _) {
        final hover = candidate.isNotEmpty;
        return Container(
          margin: const EdgeInsets.all(4),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: hover ? VColors.fillActive.withValues(alpha: 0.55) : VColors.fillCell.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(VRadius.card),
            border: Border.all(color: hover ? VColors.accentBlue.withValues(alpha: 0.6) : (pane.isSynced ? VColors.accentTeal.withValues(alpha: 0.35) : VColors.borderSubtle), width: 0.8),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              _pill(pane.isSynced ? 'Synced' : 'Unlinked', selected: pane.isSynced, onTap: () => _ctrl.togglePaneSync(pane.paneId)),
              const SizedBox(width: 8),
              Expanded(child: _tabStrip(pane)),
              const SizedBox(width: 6),
              VCircleButton(icon: pane.isMinimized ? Icons.unfold_more_rounded : Icons.remove_rounded, size: 26, tooltip: pane.isMinimized ? 'Restore' : 'Minimize', onTap: () => setState(() => pane.isMinimized = !pane.isMinimized)),
              const SizedBox(width: 4),
              VCircleButton(icon: pane.isExpanded ? Icons.close_fullscreen_rounded : Icons.open_in_full_rounded, size: 26, tooltip: pane.isExpanded ? 'Restore size' : 'Expand', onTap: () => setState(() => pane.isExpanded = !pane.isExpanded)),
            ]),
            if (pane.pendingMissingSyncIndex != null)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(color: VColors.accentBlue.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(VRadius.row), border: Border.all(color: VColors.accentBlue.withValues(alpha: 0.35), width: 0.7)),
                child: Row(children: [
                  Expanded(child: Text('Synced Tab #${pane.pendingMissingSyncIndex} is missing in ${pane.paneLabel}. Create it?', style: VType.caption(color: VColors.textPrimary))),
                  VPress(onTap: () => _ctrl.createSparseTab(pane.paneId, pane.pendingMissingSyncIndex!), child: Text('Create', style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w700))),
                  const SizedBox(width: 10),
                  VPress(onTap: () => _ctrl.dismissMissingSyncPrompt(pane.paneId), child: Text('Dismiss', style: VType.caption(color: VColors.textSecondary))),
                ]),
              ),
            const SizedBox(height: 8),
            if (!pane.isMinimized)
              Expanded(
                child: slot == null || slot.kind == SplitContentKind.blankChooser
                    ? _blankChooser(pane, slot)
                    : _content(pane, slot),
              ),
          ]),
        );
      },
    );
  }

  Widget _tabStrip(SplitPaneState pane) {
    final keys = pane.tabs.keys.toList()..sort();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final k in keys)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: _tabChip(pane, pane.tabs[k]!),
          ),
        VCircleButton(icon: Icons.add_rounded, size: 26, tooltip: 'Add tab index', onTap: () => _promptCreateTab(pane)),
      ]),
    );
  }

  Widget _tabChip(SplitPaneState pane, SplitTabSlot slot) {
    final selected = pane.activeTabIndex == slot.index;
    return VPress(
      onTap: () => _ctrl.selectTabInPane(pane.paneId, slot.index),
      child: AnimatedContainer(
        duration: VMotion.fast,
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? VColors.fillActive : VColors.fillCell.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(color: selected ? VColors.accentBlue.withValues(alpha: 0.45) : VColors.borderSubtle, width: 0.7),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(color: selected ? VColors.accentBlue.withValues(alpha: 0.9) : VColors.fillCell, borderRadius: BorderRadius.circular(6)),
            child: Text('#${slot.index}', style: VType.metaCaption(color: VColors.textPrimary, weight: FontWeight.w700)),
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Text(slot.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.caption(color: selected ? VColors.textPrimary : VColors.textSecondary, weight: selected ? FontWeight.w600 : FontWeight.w500)),
          ),
          const SizedBox(width: 4),
          VPress(onTap: () => _ctrl.removeTab(pane.paneId, slot.index), child: const Icon(Icons.close_rounded, size: 12, color: VColors.textTertiary)),
        ]),
      ),
    );
  }

  Widget _blankChooser(SplitPaneState pane, SplitTabSlot? slot) {
    final s = slot ?? SplitTabSlot(index: pane.activeTabIndex, title: 'Blank', kind: SplitContentKind.blankChooser);
    const options = <(String, SplitContentKind, String)>[
      ('News Reader', SplitContentKind.newsApp, 'Live news & media stream'),
      ('Web Browser', SplitContentKind.webBrowser, 'Bounded in-app browser tab'),
      ('File Manager', SplitContentKind.fileManager, 'Preview and organize assets'),
      ('Document Processor', SplitContentKind.docProcessor, 'PDF/DOCX/notes workspace'),
      ('Smart Gen Board', SplitContentKind.smartGenBoard, 'Board, cards, and tasks'),
      ('Media Player', SplitContentKind.mediaPlayer, 'Playback and monitoring'),
    ];
    return Container(
      padding: const EdgeInsets.all(VSpace.sm),
      decoration: BoxDecoration(color: VColors.fillRecessed.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(VRadius.row)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Tab #${s.index} — Choose content', style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w600)),
        const SizedBox(height: 4),
        Text('Recent apps / app chooser (drop-in placeholder for system chooser).', style: VType.caption(color: VColors.textSecondary)),
        const SizedBox(height: VSpace.sm),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 220, mainAxisSpacing: 8, crossAxisSpacing: 8, childAspectRatio: 1.9),
            itemCount: options.length,
            itemBuilder: (_, i) {
              final o = options[i];
              return VPress(
                onTap: () => _ctrl.assignContentToTab(pane.paneId, s.index, title: o.$1, kind: o.$2, subtitle: o.$3),
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: VColors.fillCell.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(VRadius.row), border: Border.all(color: VColors.borderSubtle, width: 0.7)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                    Text(o.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(o.$3, maxLines: 2, overflow: TextOverflow.ellipsis, style: VType.caption(color: VColors.textSecondary)),
                  ]),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }

  Widget _content(SplitPaneState pane, SplitTabSlot slot) {
    return Container(
      padding: const EdgeInsets.all(VSpace.sm),
      decoration: BoxDecoration(color: VColors.fillRecessed.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(VRadius.row), border: Border.all(color: VColors.borderSubtle, width: 0.6)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('[Tab #${slot.index}] ${slot.title}', maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.callout(color: VColors.textPrimary, weight: FontWeight.w600))),
          Text(pane.paneLabel, style: VType.caption(color: VColors.textSecondary)),
        ]),
        const SizedBox(height: 2),
        Text(slot.subtitle, style: VType.caption(color: VColors.textSecondary)),
        const SizedBox(height: VSpace.sm),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final asset in slot.droppedAssets)
            LongPressDraggable<String>(
              data: asset,
              feedback: Material(color: Colors.transparent, child: _assetChip(asset, dragging: true)),
              childWhenDragging: Opacity(opacity: 0.35, child: _assetChip(asset)),
              child: VPress(
                onTap: () => _showOpenInTabMenu(pane, asset, SplitContentKind.fileManager),
                child: _assetChip(asset),
              ),
            ),
          if (slot.droppedAssets.isEmpty)
            Text('Long-press assets to open in new/background tab; drag assets between panes.', style: VType.caption(color: VColors.textTertiary)),
        ]),
        const Spacer(),
        Text('Content kind: ${slot.kind.name} • sparse index retained • sync applies by tab index.',
            style: VType.metaCaption(color: VColors.textTertiary)),
      ]),
    );
  }

  Widget _assetChip(String name, {bool dragging = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: dragging ? VColors.fillActive : VColors.fillCell.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(VRadius.full),
        border: Border.all(color: VColors.borderSubtle, width: 0.7),
      ),
      child: Text(name, style: VType.caption(color: VColors.textPrimary, weight: FontWeight.w500)),
    );
  }
}

