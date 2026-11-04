// E.D. — Collider — Signed: Gemini 4 Argon (2026-10-27)
import 'package:flutter/cupertino.dart' as cu;
import 'package:material_ui/material_ui.dart';
import '../../core/vision/vision_kit.dart';
import 'contextual_side_nav.dart';

/// One affordance on the side nav. [key] is what the surface acts on.
class SideRailEntry {
  final String key;
  final IconData icon;
  final String label;
  const SideRailEntry(this.key, this.icon, this.label);
}

/// Master Spec §6.2: the side nav reshapes to the active work surface.
/// Surfaces themselves are reached from the Apps overlay, never from here.
List<SideRailEntry> sideRailEntries(ActiveWorkSurface s) => switch (s) {
      ActiveWorkSurface.chat => const [
          SideRailEntry('new', cu.CupertinoIcons.square_pencil_fill, 'New'),
          SideRailEntry('history', cu.CupertinoIcons.clock_fill, 'History'),
        ],
      ActiveWorkSurface.smartgen => const [
          SideRailEntry('cards', cu.CupertinoIcons.rectangle_grid_2x2_fill, 'Cards'),
          SideRailEntry('boards', cu.CupertinoIcons.rectangle_grid_3x2_fill, 'Boards'),
          SideRailEntry('canvas', cu.CupertinoIcons.crop, 'Canvas'),
          SideRailEntry('genie', cu.CupertinoIcons.sparkles, 'Genie'),
          SideRailEntry('new', cu.CupertinoIcons.plus_circle_fill, 'New Card'),
        ],
      ActiveWorkSurface.market => const [
          SideRailEntry('all', cu.CupertinoIcons.square_grid_2x2_fill, 'All Categories'),
          SideRailEntry('cinematic', cu.CupertinoIcons.film_fill, 'Cinematic'),
          SideRailEntry('architecture', cu.CupertinoIcons.building_2_fill, 'Architecture'),
          SideRailEntry('glass', cu.CupertinoIcons.circle_grid_3x3_fill, '3D Glass'),
          SideRailEntry('bioluminescent', cu.CupertinoIcons.flame_fill, 'Bioluminescent'),
          SideRailEntry('editorial', cu.CupertinoIcons.paintbrush_fill, 'Editorial'),
          SideRailEntry('gallery', cu.CupertinoIcons.photo_fill_on_rectangle_fill, 'My Saved Gallery'),
        ],
      ActiveWorkSurface.themes => const [
          SideRailEntry('all', cu.CupertinoIcons.square_grid_2x2_fill, 'All Themes'),
          SideRailEntry('spatial', cu.CupertinoIcons.cube_box_fill, 'Spatial Rooms'),
          SideRailEntry('nature', cu.CupertinoIcons.drop_fill, 'Nature & Sea'),
          SideRailEntry('scifi', cu.CupertinoIcons.rocket_fill, 'Sci-Fi & Cosmos'),
          SideRailEntry('architecture', cu.CupertinoIcons.building_2_fill, 'Architecture'),
          SideRailEntry('installed', cu.CupertinoIcons.arrow_down_circle_fill, 'Installed Themes'),
        ],
      ActiveWorkSurface.browser => const [
          SideRailEntry('tabs', cu.CupertinoIcons.square_fill_on_square_fill, 'Tabs'),
          SideRailEntry('engine', cu.CupertinoIcons.search_circle_fill, 'Search Engine'),
        ],
      ActiveWorkSurface.files => const [
          SideRailEntry('all', cu.CupertinoIcons.folder_fill, 'All Files'),
          SideRailEntry('artifacts', cu.CupertinoIcons.doc_text_fill, 'Artifacts'),
          SideRailEntry('attachments', cu.CupertinoIcons.paperclip, 'Attachments'),
          SideRailEntry('outputs', cu.CupertinoIcons.arrow_down_doc_fill, 'Model Outputs'),
          SideRailEntry('system', cu.CupertinoIcons.gear_alt_fill, 'System'),
        ],
    };

/// Vertical tab-bar ornament on the left edge, as in every visionOS app.
class SideNavRail extends StatelessWidget {
  final ActiveWorkSurface surface;
  final String? activeKey;
  final ValueChanged<String> onSelect;
  final bool compact;

  const SideNavRail({
    super.key,
    required this.surface,
    required this.activeKey,
    required this.onSelect,
    this.compact = true,
  });

  @override
  Widget build(BuildContext context) {
    final entries = sideRailEntries(surface);
    return AnimatedSwitcher(
      duration: VMotion.base,
      child: VOrnamentRail(
        key: ValueKey(surface),
        size: compact ? 36 : 40,
        items: [for (final e in entries) VRailItem(e.icon, e.label)],
        active: entries.indexWhere((e) => e.key == activeKey),
        onSelect: (i) => onSelect(entries[i].key),
      ),
    );
  }
}
