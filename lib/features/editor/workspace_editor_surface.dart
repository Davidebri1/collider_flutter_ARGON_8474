// The writing surface for the workspace area.
//
// A bounded window over whatever was behind it: the wallpaper and the work
// stay visible around it, nothing here is wall to wall, and the geometry does
// not move while you type.

import 'dart:math' as math;

import 'package:appflowy_editor/appflowy_editor.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/vision/vision_kit.dart';
import 'rich_text_editor_panel.dart';

/// The Smart Gen writing surface: a titled window with the editor in it.
class WorkspaceEditorSurface extends StatefulWidget {
  /// What the surface is for, in one plain sentence.
  static const String defaultDescription =
      'Write and shape text for this workspace. Headings, lists, quotes and emphasis are one tap away.';

  /// The name of the window.
  final String title;

  /// What the surface is for, in one plain sentence.
  final String description;

  /// The document to edit. When null the surface starts with an empty page.
  final EditorState? editorState;

  /// Closes the surface.
  final VoidCallback onClose;

  const WorkspaceEditorSurface({
    super.key,
    this.title = 'Smart Gen',
    this.description = defaultDescription,
    this.editorState,
    required this.onClose,
  });

  @override
  State<WorkspaceEditorSurface> createState() => _WorkspaceEditorSurfaceState();
}

class _WorkspaceEditorSurfaceState extends State<WorkspaceEditorSurface> {
  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, box) {
          final compact = box.maxWidth < 768;
          final hPad = compact ? 12.0 : 56.0;
          final vPad = compact ? 26.0 : 44.0;
          final width = math.min(math.max(0.0, box.maxWidth - hPad * 2), 820.0);
          final height = math.min(math.max(0.0, box.maxHeight - vPad * 2), 660.0);
          return Padding(
            padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
            child: Center(
              child: SizedBox(
                width: width,
                height: height,
                child: VGlass(
                  material: VMaterial.work,
                  radius: VRadius.lg,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _titleBar(),
                      Expanded(child: RichTextEditorPanel(editorState: widget.editorState)),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _titleBar() {
    return Container(
      color: VColors.fillRow,
      padding: const EdgeInsets.fromLTRB(VSpace.lg, VSpace.md, VSpace.sm, VSpace.md),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.subject_rounded, size: 17, color: VColors.textSecondary),
          const SizedBox(width: VSpace.xs),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VType.headline(),
                ),
                const SizedBox(height: VSpace.xxs),
                Text(widget.description, style: VType.footnote()),
              ],
            ),
          ),
          const SizedBox(width: VSpace.xs),
          VCircleButton(icon: Icons.close_rounded, tooltip: 'Close', onTap: widget.onClose),
        ],
      ),
    );
  }
}

/// Opens the writing surface over the current screen, the way the document
/// viewer opens over Files.
Future<void> showWorkspaceEditor(
  BuildContext context, {
  String title = 'Smart Gen',
  String description = WorkspaceEditorSurface.defaultDescription,
  EditorState? editorState,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierColor: Colors.transparent,
    barrierDismissible: true,
    barrierLabel: 'Close editor',
    transitionDuration: VMotion.fast,
    pageBuilder: (ctx, _, __) => WorkspaceEditorSurface(
      title: title,
      description: description,
      editorState: editorState,
      onClose: () => Navigator.of(ctx).pop(),
    ),
  );
}