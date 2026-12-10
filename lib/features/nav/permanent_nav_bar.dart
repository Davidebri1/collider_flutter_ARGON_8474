import 'package:flutter/cupertino.dart' as cu;
import 'package:material_ui/material_ui.dart';
import '../../core/vision/vision_kit.dart';

/// The permanent bottom bar.
///
/// Three Mac-dock app icons in one glass capsule, in the order a bar should read: Home
/// (the conversation), Apps, then Settings. Settings is the door out of the app,
/// so it belongs at the end, never in the middle of the path.
///
/// The bar is exactly as wide as its three 44pt targets need, every icon is the
/// size and weight, each in its own colour, and the active one carries the dock's dot
/// rather than a box around it (D81).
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

  /// A Mac-dock app icon: a continuous-corner tile lit from above, its own colour, a white glyph, resting on a soft
  /// shadow; the active app carries the dock's small dot beneath it.
  Widget _icon(IconData icon, String label, List<Color> tile, bool selected, VoidCallback onTap) {
    const side = 34.0;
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
              Container(
                width: side,
                height: side,
                decoration: ShapeDecoration(
                  shape: ContinuousRectangleBorder(borderRadius: BorderRadius.circular(side * 0.45)),
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: tile),
                  shadows: const [
                    BoxShadow(color: Color(0x59000000), blurRadius: 8, offset: Offset(0, 3)),
                    BoxShadow(color: Color(0x26000000), blurRadius: 1.5, offset: Offset(0, 0.5)),
                  ],
                ),
                child: Stack(fit: StackFit.expand, children: [
                  // the glossy top light every dock icon carries
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      shape: ContinuousRectangleBorder(borderRadius: BorderRadius.circular(side * 0.45)),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.center,
                        colors: [Color(0x47FFFFFF), Color(0x00FFFFFF)],
                      ),
                    ),
                  ),
                  Center(
                    child: Icon(icon, size: 19, color: Colors.white, shadows: const [Shadow(color: Color(0x40000000), blurRadius: 2, offset: Offset(0, 1))]),
                  ),
                ]),
              ),
              const SizedBox(height: 3),
              AnimatedContainer(
                duration: VMotion.fast,
                width: 4,
                height: 4,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? const Color(0xE6FFFFFF) : const Color(0x00FFFFFF),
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
            _icon(cu.CupertinoIcons.chat_bubble_fill, 'Home / Compose', const [Color(0xFF5CF07A), Color(0xFF14B83A)], homeActive, onHome),
            _icon(cu.CupertinoIcons.square_grid_2x2_fill, 'Apps', const [Color(0xFF7C95FF), Color(0xFF3B4FE0)], activeDrawer == 'apps', onApps),
            _icon(cu.CupertinoIcons.gear_alt_fill, 'Settings & Account', const [Color(0xFFA9AEB5), Color(0xFF5E636B)], activeDrawer == 'settings', onSettings),
          ],
        ),
      ),
    );
  }
}
