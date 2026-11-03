import '../../../core/drafts.dart';
import 'package:material_ui/material_ui.dart';
import '../../../models/ticker_item.dart';
import '../../../models/model_def.dart';
import '../../../core/vision/vision_kit.dart';
import '../../drawers/history_drawer.dart';

/// REQ-14 Model Local History — centered spatial window for a single model's conversation history.
class LocalHistoryPane extends StatefulWidget {
  final ModelDef modelDef;
  final List<ConversationHistorySession> sessions;
  final Function(ConversationHistorySession) onSelectSession;
  final VoidCallback onClose;

  const LocalHistoryPane({
    super.key,
    required this.modelDef,
    required this.sessions,
    required this.onSelectSession,
    required this.onClose,
  });

  @override
  State<LocalHistoryPane> createState() => _LocalHistoryPaneState();
}

class _LocalHistoryPaneState extends State<LocalHistoryPane> {
  final TextEditingController _searchCtrl = Drafts.text('localhistory.search');
  String _query = '';

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.toLowerCase();
    final sessions = widget.sessions.where((s) {
      if (q.isEmpty) return true;
      return s.title.toLowerCase().contains(q) || s.messages.any((m) => m.text.toLowerCase().contains(q));
    }).toList();

    final size = MediaQuery.sizeOf(context);

    return Stack(
      fit: StackFit.expand,
      children: [
        VScrim(onTap: widget.onClose),
        SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(VSpace.md, VSpace.md, VSpace.md, 76),
              // Half the screen wide, sixty percent of the screen tall.
              child: SizedBox(
                height: size.height * 0.6,
                child: VWindow(
                  title: widget.modelDef.label,
                  maxWidth: (size.width * 0.5).clamp(180.0, 360.0),
                  maxHeight: size.height * 0.6,
                  actions: [VCircleButton(icon: Icons.close_rounded, tooltip: 'Close', onTap: widget.onClose)],
                  child: HistorySessionList(
                    sessions: sessions,
                    searchController: _searchCtrl,
                    onQuery: (v) => setState(() => _query = v.trim()),
                    onSelect: widget.onSelectSession,
                    emptyText: _query.isEmpty ? 'No recorded conversations for this model' : 'No matching conversations found',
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
