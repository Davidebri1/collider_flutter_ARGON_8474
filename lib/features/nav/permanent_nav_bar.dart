import 'package:flutter/cupertino.dart' as cu;
import 'package:material_ui/material_ui.dart';
import '../../core/vision/vision_kit.dart';

/// The permanent bottom bar.
///
/// Three filled icons in one glass capsule, in the order a bar should read: Home
/// (the conversation), Apps, then Settings. Settings is the door out of the app,
/// so it belongs at the end, never in the middle of the path.
///
/// The bar is exactly as wide as its three 44pt targets need, every icon is the
/// same colour and the same filled weight, and the active one is marked with
/// light rather than a box around it (D81).
class PermanentNavBar extends StatelessWidget {
  final bool isComposerSummoned;
  final VoidCallback onToggleComposer;
  final VoidCallback onHome;
  final VoidCallback onApps;
  final VoidCallback onSettings;
  final String? activeDrawer;

  const PermanentNavBar({
    super.key,
    required this.isComposerSummoned,
    required this.onToggleComposer,
    required this.onHome,
    required this.onApps,
    required this.onSettings,
    this.activeDrawer,
  });

  /// 44pt: the smallest target a finger may reliably hit.
  static const double _target = 44;
  static const double _gap = 4;
  static const double _padX = 7;
  static const double _padY = 4;

  Widget _icon(IconData icon, String label, bool selected, VoidCallback onTap) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: VPress(
        onTap: onTap,
        tooltip: label,
        child: SizedBox(
          width: _target,
          height: _target,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 22,
                color: selected ? Colors.white : VColors.accentBlue.withValues(alpha: 0.95),
                shadows: selected
                    ? [Shadow(color: VColors.accentBlue.withValues(alpha: 0.9), blurRadius: 14)]
                    : null,
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: VMotion.fast,
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? VColors.accentBlue : const Color(0x00FFFFFF),
                  boxShadow: selected
                      ? [BoxShadow(color: VColors.accentBlue.withValues(alpha: 0.8), blurRadius: 6)]
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final homeActive = activeDrawer == null;
    final width = _target * 3 + _gap * 2 + _padX * 2;
    return VGlass(
      material: VMaterial.elevated,
      radius: VRadius.full,
      padding: const EdgeInsets.symmetric(horizontal: _padX, vertical: _padY),
      child: SizedBox(
        width: width,
        height: _target + _padY * 2,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _icon(cu.CupertinoIcons.chat_bubble_fill, 'Home / Compose', homeActive, onHome),
            _icon(cu.CupertinoIcons.square_grid_2x2_fill, 'Apps', activeDrawer == 'apps', onApps),
            _icon(cu.CupertinoIcons.gear_alt_fill, 'Settings & Account', activeDrawer == 'settings', onSettings),
          ],
        ),
      ),
    );
  }
}
