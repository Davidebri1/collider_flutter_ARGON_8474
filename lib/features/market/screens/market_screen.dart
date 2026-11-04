import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/api/collider_api.dart';
import '../../../core/drafts.dart';
import '../../../core/media/video_window.dart';
import '../../../core/vision/vision_kit.dart';
import '../../media/generations_pane.dart' show BreathingTile;
import '../../media/picture_viewer.dart';

/// Discover Market â€” Media Generation & Discovery feed (PRD Â§5.2, Surfaces Row 5, R25â€“R28, R54â€“R56):
/// Top row of featured pictures/videos, a row of Title-Cased Labeled Looks, and the 2-column Imagine feed below.
/// Strictly separated from live wallpapers. No internal EdgeFade inside the physical VGlass window.
class MarketScreen extends StatefulWidget {
  final VoidCallback onClose;
  final String view; // 'discover' or 'gallery'
  final ValueChanged<String> onCreate;
  final ValueChanged<String> onRemix;

  const MarketScreen({
    super.key,
    required this.onClose,
    required this.onCreate,
    required this.onRemix,
    this.view = 'discover',
  });

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

class _Item {
  final String id;
  final String title;
  final String look;
  final String model;
  final String url;
  final String? videoUrl;
  final double aspect;
  final String? fileRef;
  final bool featured;
  const _Item({
    required this.id,
    required this.title,
    required this.look,
    required this.model,
    required this.url,
    this.videoUrl,
    required this.aspect,
    this.fileRef,
    this.featured = false,
  });
}

const List<String> _labeledLooks = [
  'All Looks',
  'Cinematic',
  'Architectural',
  'Iridescent Glass',
  'Bioluminescent',
  'Editorial Art',
];



class _MarketScreenState extends State<MarketScreen> {
  static const _savedKey = 'market_saved_v1';
  static final Set<String> _savedCache = {};
  static bool _savedLoaded = false;
  final Set<String> _saved = {..._savedCache};
  List<Creation> _made = const [];
  Timer? _poll;
  final _text = Drafts.text('discover');
  String _selectedLook = 'All Looks';
  String? _activeVideoUrl;

  @override
  void initState() {
    super.initState();
    _refresh();
    if (!_savedLoaded) {
      SharedPreferences.getInstance().then((p) {
        final stored = p.getStringList(_savedKey);
        if (stored != null && stored.isNotEmpty) {
          _savedCache
            ..clear()
            ..addAll(stored);
        }
        _savedLoaded = true;
        if (mounted) {
          setState(() => _saved
            ..clear()
            ..addAll(_savedCache));
        }
      });
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final list = await ColliderApi.instance.creations();
    if (!mounted) return;
    setState(() => _made = list);
    _poll?.cancel();
    if (list.any((c) => c.making)) _poll = Timer(const Duration(seconds: 3), _refresh);
  }

  List<_Item> get _items {
    // Generative Discover (owner correction): the feed and its featured row come ONLY from the
    // generated pool (real creations from the generation pipeline). No stock imagery, no app
    // wallpapers â€” Discover is a generative market in the Grok Imagine sense.
    final api = ColliderApi.instance;
    final out = <_Item>[
      for (final c in _made)
        if (c.kind == 'image' && c.status == 'done')
          for (final m in c.media)
            if (m['kind'] != 'video')
              _Item(
                id: 'c:${m['name']}',
                title: c.text.isNotEmpty ? c.text : '${m['name']}',
                look: 'Cinematic',
                model: c.label.isNotEmpty ? c.label : 'FLUX.2',
                url: api.fileUrl(ColliderFile('${m['name']}', 'generated', 0, DateTime.now(), 'image', '${m['url']}')),
                aspect: (m['width'] is num && m['height'] is num && (m['height'] as num) > 0)
                    ? (m['width'] as num) / (m['height'] as num)
                    : 3 / 4,
                fileRef: 'generated/${m['name']}',
                featured: true,
              ),
    ];
    final byView = widget.view == 'gallery' ? [for (final i in out) if (_saved.contains(i.id)) i] : out;
    if (_selectedLook == 'All Looks') return byView;
    return [for (final i in byView) if (i.look == _selectedLook) i];
  }

  Future<void> _toggleSaveId(String id) async {
    setState(() {
      if (_saved.contains(id)) {
        _saved.remove(id);
        _savedCache.remove(id);
      } else {
        _saved.add(id);
        _savedCache.add(id);
      }
    });
    (await SharedPreferences.getInstance()).setStringList(_savedKey, _saved.toList()..sort());
  }

  Future<void> _save(ViewedPicture p) => _toggleSaveId(p.id);

  Future<String?> _ref(ViewedPicture p) async {
    if (p.fileRef != null) return p.fileRef;
    final name = await ColliderApi.instance.download(p.url);
    return name == null ? null : 'downloaded/$name';
  }

  void _open(List<_Item> items, int i) {
    final clicked = items[i];
    if (clicked.videoUrl != null) {
      setState(() => _activeVideoUrl = clicked.videoUrl);
      return;
    }
    final pics = [
      for (final it in items)
        ViewedPicture(
          id: it.id,
          url: it.url,
          aspect: it.aspect,
          fileRef: it.fileRef,
        ),
    ];
    showGeneralDialog(
      context: context,
      barrierColor: Colors.transparent,
      pageBuilder: (ctx, _, __) => PictureViewer(
        pictures: pics,
        start: i,
        saved: _saved,
        onSave: _save,
        onFiles: (p) async {
          if (p.fileRef == null) await ColliderApi.instance.download(p.url);
        },
        onRemix: (p) async {
          final ref = await _ref(p);
          if (ref == null) return;
          if (ctx.mounted) Navigator.of(ctx).pop();
          widget.onRemix(ref);
        },
        onClose: () => Navigator.of(ctx).pop(),
      ),
    );
  }

  void _send() {
    final t = _text.text.trim();
    if (t.isEmpty) return;
    Drafts.sent('discover');
    widget.onCreate(t);
  }

  Widget _buildFeaturedRow(List<_Item> featured) {
    if (featured.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: 112,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: VSpace.sm),
        itemCount: featured.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final it = featured[i];
          return VPress(
            onTap: () => _open(featured, i),
            child: SizedBox(
              width: 156,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.network(
                      it.url,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0x22FFFFFF)),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.72)],
                        ),
                      ),
                    ),
                    Positioned(
                      left: 8,
                      right: 8,
                      bottom: 7,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(it.model, maxLines: 1, style: VType.caption(color: VColors.accentCyan, weight: FontWeight.w600).copyWith(fontSize: 9.5)),
                          Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.body(color: Colors.white, weight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildLabeledLooksRow() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 8, 0, 6),
      child: SizedBox(
        height: 30,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: VSpace.sm),
          itemCount: _labeledLooks.length,
          separatorBuilder: (_, __) => const SizedBox(width: 6),
          itemBuilder: (_, i) {
            final look = _labeledLooks[i];
            final active = _selectedLook == look;
            return VChip(
              label: look,
              selected: active,
              onTap: () => setState(() => _selectedLook = look),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFeed(List<_Item> items, double width) {
    // Featured row = freshest completed generations, deduplicated (Discover is generation-driven).
    final seen = <String>{};
    final featured = [for (final i in items) if (i.featured && seen.add(i.id)) i];
    const cols = 2; // R27 & D2: "a row of pictures, a row of labeled looks, then a two-column feed of made images."
    const gap = 8.0;
    final colW = (width - 24 - gap * (cols - 1)) / cols;
    final px = (colW * MediaQuery.devicePixelRatioOf(context)).round().clamp(240, 720);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        if (widget.view == 'discover')
          SliverToBoxAdapter(
            child: _buildFeaturedRow(featured),
          ),
        SliverToBoxAdapter(
          child: _buildLabeledLooksRow(),
        ),
        if (items.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 40),
              child: Column(
                children: [
                  const Icon(Icons.auto_awesome_rounded, size: 40, color: Colors.white24),
                  const SizedBox(height: 10),
                  Text(
                    widget.view == 'gallery' ? 'Nothing saved here yet.' : 'Imagine something to start the pool.',
                    textAlign: TextAlign.center,
                    style: VType.body(color: VColors.textTertiary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.view == 'gallery' ? 'Like a generation to keep it in your gallery.' : 'Pictures you imagine are added to this feed and to the featured row on top.',
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: VType.caption(color: VColors.textTertiary).copyWith(fontSize: 9.5),
                  ),
                ],
              ),
            ),
          ) else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(VSpace.sm, 4, VSpace.sm, VSpace.sm),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: cols,
                mainAxisSpacing: gap,
                crossAxisSpacing: gap,
                childAspectRatio: 3 / 4,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final it = items[index];
                  final isSaved = _saved.contains(it.id);
                  return VPress(
                    onTap: () => _open(items, index),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(VRadius.row),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.network(
                            it.url,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.medium,
                            gaplessPlayback: true,
                            cacheWidth: px,
                            frameBuilder: (_, child, frame, sync) => frame == null && !sync ? const BreathingTile() : child,
                            errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0x22FFFFFF)),
                          ),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                stops: const [0.55, 1.0],
                                colors: [Colors.transparent, Colors.black.withValues(alpha: 0.72)],
                              ),
                            ),
                          ),
                          if (it.videoUrl != null)
                            const Center(
                              child: Icon(Icons.play_circle_fill_rounded, size: 34, color: Colors.white70),
                            ),
                          // Top-right 1-tap Save to My Gallery heart
                          Positioned(
                            top: 6,
                            right: 6,
                            child: GestureDetector(
                              onTap: () => _toggleSaveId(it.id),
                              child: Container(
                                width: 26,
                                height: 26,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  isSaved ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                                  size: 14,
                                  color: isSaved ? const Color(0xFFFF375F) : Colors.white,
                                ),
                              ),
                            ),
                          ),
                          // Bottom caption + 1-tap Remix pill
                          Positioned(
                            left: 8,
                            right: 8,
                            bottom: 7,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(it.look, maxLines: 1, style: VType.caption(color: VColors.textSecondary).copyWith(fontSize: 9.0)),
                                      Text(it.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.body(color: Colors.white, weight: FontWeight.w500)),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 4),
                                GestureDetector(
                                  onTap: () => widget.onCreate('Remix: ${it.title} (${it.look})'),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: VColors.fillActive,
                                      borderRadius: BorderRadius.circular(VRadius.full),
                                      border: Border.all(color: Colors.white38, width: 0.5),
                                    ),
                                    child: Text('Remix', style: VType.caption(color: Colors.white, weight: FontWeight.w600).copyWith(fontSize: 9.5)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                childCount: items.length,
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final phone = size.width < 768;
    final w = phone ? (size.width - 68).clamp(260.0, 520.0) : (size.width * 0.62).clamp(560.0, 860.0);
    final h = (size.height * 0.66).clamp(360.0, 640.0);
    final items = _items;

    if (_activeVideoUrl != null) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 76),
          child: VideoWindow(
            url: _activeVideoUrl!,
            onClose: () => setState(() => _activeVideoUrl = null),
          ),
        ),
      );
    }

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(phone ? 52 : 0, 0, 0, 76),
        child: Center(
          child: SizedBox(
            width: w,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: h,
                  child: VGlass(
                    material: VMaterial.work,
                    radius: VRadius.card,
                    padding: const EdgeInsets.only(top: VSpace.sm),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(VSpace.md, 0, VSpace.sm, VSpace.xs),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  widget.view == 'gallery' ? 'My Gallery (${items.length})' : 'Discover Market',
                                  style: VType.headline(),
                                ),
                              ),
                              VCircleButton(icon: Icons.close_rounded, size: 30, tooltip: 'Close', onTap: widget.onClose),
                            ],
                          ),
                        ),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, box) => _buildFeed(items, box.maxWidth),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: VSpace.sm),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: phone ? 300.0 : 480.0),
                  child: VGlass(
                    material: VMaterial.elevated,
                    radius: 26,
                    padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
                    child: Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded, size: 16, color: VColors.textSecondary),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _text,
                            minLines: 1,
                            maxLines: 3,
                            cursorColor: VColors.textPrimary,
                            textInputAction: TextInputAction.send,
                            onSubmitted: (_) => _send(),
                            style: VType.body(weight: FontWeight.w500),
                            decoration: InputDecoration(
                              hintText: 'Create or remix media...',
                              hintStyle: VType.body(color: const Color(0x99FFFFFF), weight: FontWeight.w400),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: const EdgeInsets.symmetric(vertical: 8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        VCircleButton(icon: Icons.arrow_upward_rounded, size: 32, selected: true, onTap: _send),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
