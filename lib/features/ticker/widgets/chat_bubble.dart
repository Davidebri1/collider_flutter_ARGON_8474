// E.D. — Collider — Signed: Gemini 4 Argon (2026-10-27)
import 'package:material_ui/material_ui.dart';
import '../../../core/vision/vision_kit.dart';

/// One message in the ambient chat card.
///
/// The bubble carries the text; the metadata line (time · model) sits *below* it, the
/// way the DeepSeek Harness prototype does it — the sender is never inside the bubble.
/// Plain fills only: the focused card that holds these is already glass, and glass
/// never nests inside glass.
class ChatBubble extends StatelessWidget {
  final bool isUser;
  final Color providerColor;
  final String time;
  final String modelLabel;
  final Widget child;
  final double maxWidth;

  const ChatBubble({
    super.key,
    required this.isUser,
    required this.providerColor,
    required this.time,
    required this.modelLabel,
    required this.child,
    this.maxWidth = 268,
  });

  @override
  Widget build(BuildContext context) {
    const r = Radius.circular(16);
    const tail = Radius.circular(6);
    final fill = isUser ? VColors.fillWordsUser : VColors.fillWords;
    return Padding(
      padding: EdgeInsets.only(
          top: 5, bottom: 8, left: isUser ? 36 : 0, right: isUser ? 0 : 30),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment:
              isUser ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Container(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: isUser
                      ? const BorderRadius.only(
                          topLeft: r,
                          topRight: r,
                          bottomLeft: r,
                          bottomRight: tail)
                      : const BorderRadius.only(
                          topLeft: r,
                          topRight: r,
                          bottomLeft: tail,
                          bottomRight: r),
                  border: Border.all(color: VColors.rimWords, width: 0.6),
                ),
                child: child,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!isUser) ...[
                  Container(
                    width: 5,
                    height: 5,
                    decoration:
                        BoxDecoration(shape: BoxShape.circle, color: providerColor),
                  ),
                  const SizedBox(width: 6),
                ],
                Text(time, style: VType.caption(color: VColors.textTertiary)),
                const SizedBox(width: 6),
                Container(
                  width: 3,
                  height: 3,
                  decoration: const BoxDecoration(
                      shape: BoxShape.circle, color: Color(0x8CFFFFFF)),
                ),
                const SizedBox(width: 6),
                Text(modelLabel,
                    style: VType.caption(color: VColors.textSecondary)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
