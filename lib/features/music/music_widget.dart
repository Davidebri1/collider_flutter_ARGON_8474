// E.D. â€” Collider â€” Signed: Gemini 4 Argon (2026-10-27)
import 'package:material_ui/material_ui.dart';
import '../../core/audio/music_player.dart';
import '../../core/vision/vision_kit.dart';

/// Compact spatial music ornament. The full standard player surface, nothing
/// more: play suite (prev, play/pause, next), seekable song title with
/// progress, shuffle (off / shuffle / shuffle once), repeat (off / queue /
/// track), volume, song list with per-track on/off (PRD R31), and Music
/// Library entry.
class MusicWidget extends StatelessWidget {
  final VoidCallback? onOpenLibrary;
  const MusicWidget({super.key, this.onOpenLibrary});

  @override
  Widget build(BuildContext context) => MusicBar(onOpenLibrary: onOpenLibrary);
}

class MusicBar extends StatefulWidget {
  final VoidCallback? onOpenLibrary;
  const MusicBar({super.key, this.onOpenLibrary});

  @override
  State<MusicBar> createState() => _MusicBarState();
}

class _MusicBarState extends State<MusicBar> {
  final GlobalKey _barKey = GlobalKey();
  final GlobalKey _volKey = GlobalKey();

  void _showAt(GlobalKey key, List<VMenuItem> items, {double? width}) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final at = box.localToGlobal(Offset(box.size.width / 2, box.size.height + 2));
    showVMenu(context, at, items, maxWidth: width ?? 196);
  }

  void _openSongsDropdown() {
    final p = MusicPlayer.instance;
    final items = <VMenuItem>[
      for (int i = 0; i < p.queue.length; i++)
        VMenuItem(
          p.disabledFiles.contains(p.queue[i].file)
              ? Icons.volume_off_rounded
              : null,
          p.disabledFiles.contains(p.queue[i].file)
              ? '${p.queue[i].displayTitle} Â· off'
              : p.queue[i].displayTitle,
          () => p.play(i),
          checked: i == p.index,
        ),
      // Per-track on/off (PRD R31): the current track can be turned off, and
      // any track turned off earlier is switched back on here.
      if (p.current != null && !p.disabledFiles.contains(p.current!.file))
        VMenuItem(
          Icons.volume_off_rounded,
          'Turn off ${p.current!.displayTitle}',
          () => p.toggleTrack(p.current!),
          apart: true,
        ),
      for (int i = 0; i < p.queue.length; i++)
        if (p.disabledFiles.contains(p.queue[i].file))
          VMenuItem(
            Icons.volume_up_rounded,
            'Turn on ${p.queue[i].displayTitle}',
            () => p.toggleTrack(p.queue[i]),
          ),
      if (widget.onOpenLibrary != null)
        VMenuItem(
          Icons.library_music_rounded,
          'Music Library',
          widget.onOpenLibrary!,
          apart: true,
        ),
    ];
    _showAt(_barKey, items);
  }

  void _cycleShuffle() {
    final p = MusicPlayer.instance;
    if (p.shuffleOnce) {
      p.setShuffleOnce(false);
    } else if (p.shuffle) {
      p.setShuffleOnce(true);
    } else {
      p.setShuffle(true);
    }
  }

  void _cycleRepeat() {
    final p = MusicPlayer.instance;
    switch (p.repeat) {
      case RepeatKind.off:
        p.setRepeat(RepeatKind.all);
      case RepeatKind.all:
        p.setRepeat(RepeatKind.one);
      case RepeatKind.one:
        p.setRepeat(RepeatKind.off);
    }
  }

  void _openVolume() {
    final p = MusicPlayer.instance;
    final box = _volKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    showVolumePanel(context, box, p);
  }

  @override
  Widget build(BuildContext context) {
    final p = MusicPlayer.instance;
    return AnimatedBuilder(
      animation: p,
      builder: (context, _) {
        final t = p.current;
        final prog = p.progress;

        return KeyedSubtree(
          key: _barKey,
          child: VOrnament(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Play suite: previous / play-pause / next
                _MiniBarIcon(
                  icon: Icons.skip_previous_rounded,
                  size: 14,
                  tooltip: 'Previous',
                  onTap: p.queue.isEmpty ? null : p.previous,
                ),
                _MiniBarIcon(
                  icon: p.playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                  size: 16,
                  color: VColors.textPrimary,
                  tooltip: p.playing ? 'Pause' : 'Play',
                  onTap: p.queue.isEmpty ? null : p.toggle,
                ),
                _MiniBarIcon(
                  icon: Icons.skip_next_rounded,
                  size: 14,
                  tooltip: 'Next',
                  onTap: p.queue.isEmpty ? null : p.next,
                ),
                const SizedBox(width: 3),

                // Song title + draggable seek strip
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (d) {
                    final box = context.findRenderObject() as RenderBox?;
                    if (box == null || p.duration <= 0) return;
                    final local = box.globalToLocal(d.globalPosition);
                    p.seek((local.dx / box.size.width).clamp(0.0, 1.0));
                  },
                  onTapUp: (d) {
                    final box = context.findRenderObject() as RenderBox?;
                    if (box == null || p.duration <= 0) return;
                    p.seek((d.localPosition.dx / box.size.width).clamp(0.0, 1.0));
                  },
                  child: Container(
                    width: 72,
                    height: 22,
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      color: VColors.fillRecessed,
                      borderRadius: BorderRadius.circular(7),
                    ),
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                t?.displayTitle ?? 'No Track',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: VType.caption(
                                  color: t == null ? VColors.textTertiary : VColors.textPrimary,
                                  weight: FontWeight.w600,
                                ).copyWith(fontSize: 10.0),
                              ),
                            ),
                          ),
                        ),
                        if (t != null)
                          Positioned(
                            left: 0,
                            right: 0,
                            bottom: 0,
                            height: 1.5,
                            child: FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: prog,
                              child: const ColoredBox(color: Color(0xCCFFFFFF)),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 2),

                // Song list (queue + per-track on/off + library)
                _MiniBarIcon(
                  icon: Icons.keyboard_arrow_down_rounded,
                  size: 14,
                  tooltip: 'Queue',
                  onTap: p.queue.isEmpty ? widget.onOpenLibrary : _openSongsDropdown,
                ),

                // Shuffle: off -> shuffle -> shuffle once
                _MiniBarIcon(
                  icon: p.shuffleOnce
                      ? Icons.shuffle_on_rounded
                      : Icons.shuffle_rounded,
                  size: 12.5,
                  color: p.shuffle || p.shuffleOnce
                      ? VColors.accentBlue
                      : VColors.textTertiary,
                  tooltip: p.shuffleOnce ? 'Shuffle Once' : p.shuffle ? 'Shuffle' : 'Shuffle Off',
                  onTap: _cycleShuffle,
                ),

                // Repeat: off -> queue -> track
                _MiniBarIcon(
                  icon: p.repeat == RepeatKind.one
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  size: 13,
                  color: p.repeat == RepeatKind.off
                      ? VColors.textTertiary
                      : VColors.accentBlue,
                  tooltip: p.repeat.label,
                  onTap: _cycleRepeat,
                ),

                // Volume
                _MiniBarIcon(
                  key: _volKey,
                  icon: p.muted || p.volume == 0
                      ? Icons.volume_off_rounded
                      : p.volume < 0.45
                          ? Icons.volume_down_rounded
                          : Icons.volume_up_rounded,
                  size: 13.5,
                  color: p.muted ? VColors.textTertiary : VColors.textSecondary,
                  tooltip: 'Volume',
                  onTap: _openVolume,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MiniBarIcon extends StatelessWidget {
  final IconData icon;
  final double size;
  final Color? color;
  final String? tooltip;
  final VoidCallback? onTap;

  const _MiniBarIcon({
    super.key,
    required this.icon,
    this.size = 14,
    this.color,
    this.tooltip,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return VPress(
      tooltip: tooltip,
      onTap: onTap,
      child: SizedBox(
        width: 19,
        height: 22,
        child: Center(
          child: Icon(
            icon,
            size: size,
            color: color ?? VColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// A tiny glass volume panel anchored under the volume button: one slider,
/// nothing else.
void showVolumePanel(BuildContext context, RenderBox anchor, MusicPlayer p) {
  final overlay = Overlay.of(context);
  late final OverlayEntry entry;
  final at = anchor.localToGlobal(Offset(0, anchor.size.height + 4));
  final w = anchor.size.width.clamp(120.0, 200.0);
  entry = OverlayEntry(
    builder: (_) => Stack(
      children: [
        // Dismiss on any tap outside.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => entry.remove(),
            child: const SizedBox.expand(),
          ),
        ),
        Positioned(
          left: (at.dx - w / 2).clamp(8.0, MediaQuery.of(context).size.width - w - 8),
          top: at.dy,
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: w,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xF00F1724),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0x26FFFFFF), width: 0.6),
              ),
              child: AnimatedBuilder(
                animation: p,
                builder: (context, _) {
                  final value = p.muted ? 0.0 : p.volume;
                  return Row(
                    children: [
                      Icon(
                        p.muted || p.volume == 0
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        size: 14,
                        color: VColors.textSecondary,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: SliderTheme(
                          data: const SliderThemeData(
                            trackHeight: 2.5,
                            thumbShape: RoundSliderThumbShape(enabledThumbRadius: 6),
                            overlayShape: RoundSliderOverlayShape(overlayRadius: 12),
                          ),
                          child: Slider(
                            value: value.clamp(0.0, 1.0),
                            onChanged: (v) => p.setVolume(v),
                          ),
                        ),
                      ),
                      Text(
                        '${(value * 100).round()}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white70,
                          fontFeatures: [],
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ],
    ),
  );
  overlay.insert(entry);
}

