import 'package:material_ui/material_ui.dart';

import '../../../core/vision/vision_kit.dart';
import '../entitlement_store.dart';

/// Plan & Quotas — Snap Submenu Popover (<= 1/4 screen size, anchored above PermanentNavBar).
/// Zero full-screen blur scrim so the sacred background stage stays crystal-clear.
///
/// A plan is bought here: the button runs the purchase, and the surface says
/// what the purchase did. Nothing on this screen changes the plan by itself.
class UpgradeScreen extends StatefulWidget {
  final VoidCallback onClose;

  const UpgradeScreen({super.key, required this.onClose});

  @override
  State<UpgradeScreen> createState() => _UpgradeScreenState();
}

class _UpgradeScreenState extends State<UpgradeScreen> {
  PlanTier _selected = PlanTier.free;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    EntitlementStore.instance.addListener(_onStore);
    EntitlementStore.instance.init().then((_) {
      if (mounted) setState(() => _selected = EntitlementStore.instance.plan);
    });
  }

  @override
  void dispose() {
    EntitlementStore.instance.removeListener(_onStore);
    super.dispose();
  }

  void _onStore() {
    if (mounted) setState(() {});
  }

  Future<void> _buy() async {
    if (_busy) return;
    setState(() => _busy = true);
    await EntitlementStore.instance.purchase(_selected);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _restore() async {
    if (_busy) return;
    setState(() => _busy = true);
    await EntitlementStore.instance.restore();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final store = EntitlementStore.instance;
    final size = MediaQuery.sizeOf(context);
    final current = store.plan;
    final isCurrent = current == _selected;
    final accent = switch (_selected) {
      PlanTier.elite => VColors.accentGold,
      PlanTier.pro => VColors.accentBlue,
      PlanTier.free => VColors.textSecondary,
    };
    final price = store.priceFor(_selected);
    final outcome = store.lastMessage;

    final popW = (size.width * 0.62).clamp(228.0, 248.0);
    final maxH = (size.height * 0.245).clamp(188.0, 210.0);

    return Stack(
      fit: StackFit.expand,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: widget.onClose,
          child: const SizedBox.expand(),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 68,
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: popW, maxHeight: maxH),
              child: GestureDetector(
                onTap: () {},
                child: Material(
                  type: MaterialType.transparency,
                  child: VGlass(
                  material: VMaterial.modal,
                  radius: VRadius.lg,
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 22,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Center(
                              child: Text(
                                'Plan & Quotas',
                                textAlign: TextAlign.center,
                                style: VType.callout(weight: FontWeight.w600).copyWith(fontSize: 11.5),
                              ),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: VCircleButton(icon: Icons.close_rounded, size: 22, tooltip: 'Close', onTap: widget.onClose),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          for (final tier in PlanTier.values) ...[
                            if (tier != PlanTier.free) const SizedBox(width: 5),
                            Expanded(
                              child: VPress(
                                onTap: () => setState(() => _selected = tier),
                                child: AnimatedContainer(
                                  duration: VMotion.fast,
                                  height: 24,
                                  alignment: Alignment.center,
                                  decoration: BoxDecoration(
                                    color: _selected == tier ? VColors.fillActive : VColors.fillCell,
                                    borderRadius: BorderRadius.circular(VRadius.full),
                                    border: Border.all(
                                      color: _selected == tier ? accent.withValues(alpha: 0.7) : VColors.borderSubtle,
                                      width: 0.6,
                                    ),
                                  ),
                                  child: Text(
                                    tier.tier,
                                    style: VType.caption(
                                      color: _selected == tier ? Colors.white : VColors.textSecondary,
                                      weight: _selected == tier ? FontWeight.w700 : FontWeight.w500,
                                    ).copyWith(fontSize: 10.0),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final p in _selected.perks)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 3),
                                child: Row(
                                  children: [
                                    Icon(Icons.check_rounded, size: 12, color: accent),
                                    const SizedBox(width: 5),
                                    Expanded(
                                      child: Text(
                                        p,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: VType.caption(color: VColors.textSecondary).copyWith(fontSize: 9.8),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: 2),
                            Text(
                              _selected.quota,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VType.metaCaption(color: VColors.textTertiary),
                            ),
                            if (outcome != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 3),
                                child: Text(
                                  outcome,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: VType.metaCaption(
                                    color: store.lastOutcome == PurchaseOutcome.purchased
                                        ? VColors.accentGreen
                                        : VColors.accentOrange,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      VPress(
                        onTap: isCurrent || _busy ? null : _buy,
                        child: Container(
                          height: 28,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isCurrent ? VColors.fillActive : accent,
                            borderRadius: BorderRadius.circular(VRadius.full),
                            border: Border.all(
                              color: isCurrent ? VColors.borderHeavy : accent,
                              width: 0.6,
                            ),
                          ),
                          child: Text(
                            isCurrent
                                ? 'Current Plan · $price'
                                : _busy
                                    ? 'Working…'
                                    : 'Buy ${_selected.tier} · $price',
                            style: VType.caption(color: Colors.white, weight: FontWeight.w600).copyWith(fontSize: 10.5),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            current == PlanTier.free ? 'On the Free plan' : 'On the ${current.tier} plan',
                            style: VType.metaCaption(color: VColors.textTertiary),
                          ),
                          VPress(
                            onTap: _busy ? null : _restore,
                            child: Text(
                              'Restore purchases',
                              style: VType.metaCaption(color: VColors.textSecondary, weight: FontWeight.w600),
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
          ),
        ),
      ],
    );
  }
}
