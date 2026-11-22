import 'package:material_ui/material_ui.dart';
import '../../core/vision/vision_kit.dart';

/// REQ-12 Permanent 3-Icon Bottom Dock — unified visionOS optical glass capsule ornament
/// sharing the exact same compact spacing, material, elevation, and Light Emittance physics as SideNavRail.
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

  Widget _item(String iconKey, IconData icon, String tooltip, bool selected, VoidCallback onTap) {
    return Semantics(
      button: true,
      label: tooltip,
      child: VPress(
        onTap: onTap,
        tooltip: tooltip,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          child: Stack(
            alignment: Alignment.center,
            children: [
              VOsAppIcon(
                iconKey: iconKey,
                fallbackIcon: icon,
                size: 36,
                selected: selected,
              ),
              Opacity(
                opacity: 0.0,
                child: Icon(icon, size: 36),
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
    return VGlass(
      material: VMaterial.elevated,
      radius: VRadius.full,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _item('compose', Icons.edit_note_rounded, 'Home / Compose', homeActive, onHome),
          const SizedBox(width: 10),
          _item('settings', Icons.tune_rounded, 'Settings & Account', activeDrawer == 'settings', onSettings),
          const SizedBox(width: 10),
          _item('apps', Icons.apps_rounded, 'Apps', activeDrawer == 'apps', onApps),
        ],
      ),
    );
  }
}
