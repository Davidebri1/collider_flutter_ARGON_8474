import '../../core/drafts.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../core/audio/music_player.dart';
import '../../core/media/live_frames.dart';
import '../../core/media/theme_blur_cache.dart';
import '../../core/media/theme_cloud.dart';
import '../../core/media/theme_media_bundle.dart';
import '../../core/vision/vision_kit.dart';
import '../../models/theme_def.dart';
import 'theme_living_media.dart';
import 'theme_pack_store.dart';

/// Premium Theme Market — 3D CoverFlow showcase with spatial reflections, track preview wheel, and store unlock.
class PremiumThemeMarketView extends StatefulWidget {
  final WallpaperTheme currentTheme;
  final ValueChanged<WallpaperTheme> onApplyTheme;
  final ValueChanged<WallpaperTheme> onPreviewTheme;
  final VoidCallback onClose;

  const PremiumThemeMarketView({
    super.key,
    required this.currentTheme,
    required this.onApplyTheme,
    required this.onPreviewTheme,
    required this.onClose,
  });

  @override
  State<PremiumThemeMarketView> createState() => _PremiumThemeMarketViewState();
}

class _PremiumThemeMarketViewState extends State<PremiumThemeMarketView>
    with SingleTickerProviderStateMixin {
  String _query = '';
  String _activeTag = 'All Themes';
  final Set<int> _disabledTracks = {};
  List<WallpaperTheme> _shown = const [];
  int _index = 0;

  static const _categoryTags = [
    'All Themes',
    'Spatial Rooms',
    'Nature & Sea',
    'Sci-Fi & Cosmos',
    'Architecture',
  ];

  static bool _matchesTag(WallpaperTheme t, String tag) {
    if (tag == 'All Themes') return true;
    final n = t.name.toLowerCase();
    return switch (tag) {
      'Nature & Sea' => n.contains('sea') ||
          n.contains('ocean') ||
          n.contains('forest') ||
          n.contains('rain') ||
          n.contains('mountain') ||
          n.contains('beach') ||
          n.contains('aurora') ||
          n.contains('water'),
      'Sci-Fi & Cosmos' => n.contains('nebula') ||
          n.contains('space') ||
          n.contains('cyber') ||
          n.contains('galaxy') ||
          n.contains('star') ||
          n.contains('neon') ||
          n.contains('orbit') ||
          n.contains('moon'),
      'Architecture' => n.contains('villa') ||
          n.contains('loft') ||
          n.contains('tokyo') ||
          n.contains('city') ||
          n.contains('sanctuary') ||
          n.contains('temple') ||
          n.contains('studio') ||
          n.contains('hall'),
      _ => true, // Spatial Rooms matches curated spatial scenes
    };
  }

  bool _dragging = false;
  double _dragStart = 0, _dragOffset = 0, _velocity = 0;
  int _lastDragTime = 0;
  late final AnimationController _move = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 400));
  double _from = 0, _to = 0;
  final FocusNode _keys = FocusNode();
  final Map<int, LiveFrames> _live = {};
  int _track = 0;
  bool _buying = false;

  /// The pack whose unlock is being celebrated, and when to clear it.
  String? _celebrating;
  Timer? _celebrateTimer;

  void _celebrate(String id) {
    _celebrateTimer?.cancel();
    setState(() => _celebrating = id);
    _celebrateTimer = Timer(const Duration(milliseconds: 1500), () {
      if (mounted) setState(() => _celebrating = null);
    });
  }

  /// One carousel, one rebuild path: the drag offset and the settle animation drive a
  /// single AnimatedBuilder around the card strip instead of a screen-wide setState per
  /// frame, and each card's body is built once per catalog/selection and reused.
  final ValueNotifier<double> _dragPos = ValueNotifier<double>(0.0);
  final Map<int, Widget> _cardCache = {};

  static const _ease = Cubic(0.23, 1, 0.32, 1);

  WallpaperTheme? get _selected => _shown.isEmpty ? null : _at(_index);
  WallpaperTheme _at(int i) =>
      _shown[((i % _shown.length) + _shown.length) % _shown.length];
  double get _pos =>
      _from +
      (_to - _from) * _ease.transform(_move.value) -
      (_dragging ? _dragPos.value / 100 : 0);

  @override
  void initState() {
    super.initState();
    PremiumAmbient.playing.value = true;
    ThemeCloud.instance.addListener(_reload);
    ThemeCloud.instance.init();
    ThemePackStore.instance.addListener(_storeChanged);
    ThemePackStore.instance.init();
    _reload();
    _keys.requestFocus();
  }

  @override
  void dispose() {
    ThemeCloud.instance.removeListener(_reload);
    ThemePackStore.instance.removeListener(_storeChanged);
    _search?.cancel();
    _celebrateTimer?.cancel();
    _move.dispose();
    _dragPos.dispose();
    _cardCache.clear();
    _keys.dispose();
    for (final f in _live.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  Widget _empty() {
    if (!ThemeCloud.instance.failed) {
      return const Center(
        child: CupertinoActivityIndicator(radius: 14, color: Color(0xFF9CA3AF)),
      );
    }
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('The wallpapers could not be loaded.',
            textAlign: TextAlign.center,
            style: VType.callout(color: VColors.textSecondary)),
        const SizedBox(height: 14),
        VPress(
          onTap: () => ThemeCloud.instance.reload(),
          child: Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            decoration: BoxDecoration(
                color: const Color(0x33FFFFFF),
                borderRadius: BorderRadius.circular(999)),
            child: Center(
                child: Text('Try again',
                    style: VType.callout(
                        color: Colors.white, weight: FontWeight.w600))),
          ),
        ),
      ]),
    );
  }

  void _reload() {
    // Deduplicate by title so consecutive identical theme names never clutter the CoverFlow carousel
    final rawAll = WallpaperCatalog.premiumThemes;
    final seenNames = <String>{};
    final all = <WallpaperTheme>[
      for (final t in rawAll)
        if (seenNames.add(t.name.toLowerCase().trim())) t,
    ];
    ThemePackStore.instance.loadPrices(all);
    final q = _query.trim().toLowerCase();
    var found = all.where((t) {
      final matchesQ =
          q.isEmpty || t.name.toLowerCase().contains(q) || t.id.contains(q);
      return matchesQ && _matchesTag(t, _activeTag);
    }).toList();
    if (found.isEmpty) found = all;
    final keep = _selected?.id;
    setState(() {
      _shown = found;
      final i = keep == null ? -1 : found.indexWhere((t) => t.id == keep);
      _index = i >= 0 ? i : found.length ~/ 2;
      _from = _to = _index.toDouble();
      _cardCache.clear();
      _dropFrames();
    });
    final s = _selected;
    if (s != null) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => widget.onPreviewTheme(s));
    }
  }

  Timer? _search;

  void _onSearch(String v) {
    _search?.cancel();
    if (v.trim().isEmpty) return;
    _search = Timer(const Duration(milliseconds: 500), () {
      _query = v;
      _reload();
    });
  }

  void _clearSearch() {
    _search?.cancel();
    _query = '';
    _reload();
  }

  void _select(int i) {
    if (_shown.isEmpty || (i == _index && !_dragging)) return;
    _from = _pos;
    _to = i.toDouble();
    final moved = i != _index;
    _index = i;
    _move.forward(from: 0);
    if (!moved) return;
    _track = 0;
    _cardCache.clear();
    _dropFrames();
    final t = _selected!;
    ThemeBlurCache.instance.setActiveTheme(t);
    ThemeBlurCache.instance
        .prewarmThemes([_at(i - 2), _at(i - 1), t, _at(i + 1), _at(i + 2)]);
    widget.onPreviewTheme(t);
    if (PremiumAmbient.playing.value) _playSong(t);
  }

  void _dragStartAt(double x) {
    _dragging = true;
    _dragStart = x;
    _dragOffset = 0;
    _velocity = 0;
    _lastDragTime = DateTime.now().millisecondsSinceEpoch;
    _dragPos.value = 0;
  }

  void _dragMoveTo(double x) {
    if (!_dragging) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final dt = math.max(now - _lastDragTime, 1);
    final offset = x - _dragStart;
    _velocity = (offset - _dragOffset) / dt;
    _dragOffset = offset;
    _dragPos.value = offset;
    _lastDragTime = now;
  }

  void _dragEnd() {
    if (!_dragging) return;
    const threshold = 50.0,
        velocityThreshold = 0.5,
        highVelocityThreshold = 2.0;
    var target = _index;
    final distance = _dragOffset.abs(), speed = _velocity.abs();
    if (distance > threshold || speed > velocityThreshold) {
      var jump = 1;
      if (speed > highVelocityThreshold)
        jump = math.min(2, (speed / 1.5).ceil());
      if (distance > threshold * 2)
        jump = math.max(jump, (distance / (threshold * 1.5)).floor());
      if (_dragOffset < 0 || _velocity < -velocityThreshold) {
        target = _index + jump;
      } else if (_dragOffset > 0 || _velocity > velocityThreshold) {
        target = _index - jump;
      }
    }
    _select(target);
    _dragging = false;
    _dragPos.value = 0;
    _dragOffset = 0;
    _velocity = 0;
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
      _select(_index - 1);
    } else if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
      _select(_index + 1);
    } else if (e.logicalKey == LogicalKeyboardKey.escape) {
      widget.onClose();
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _playSong(WallpaperTheme t) {
    final p = MusicPlayer.instance;
    if (t.tracks.isEmpty) {
      if (p.playing) p.toggle();
      return;
    }
    final i = _track.clamp(0, t.tracks.length - 1);
    if (p.queueId == t.id && p.index == i && p.playing) return;
    p.play(i, list: MusicPlayer.forTheme(t), id: t.id);
  }

  void _focusTrack(WallpaperTheme t, int i) {
    setState(() => _track = i);
    PremiumAmbient.playing.value = true;
    _playSong(t);
  }

  ValueNotifier<ui.Image?>? _framesFor(int i, WallpaperTheme t) {
    if (i != _index || t.videoPath == null) return null;
    return (_live[i] ??=
            LiveFrames(themeMediaUrl(t.videoPath!), width: 720, fps: 24))
        .frame;
  }

  void _dropFrames() {
    final gone = _live.keys.where((k) => k != _index).toList();
    for (final k in gone) {
      _live.remove(k)?.dispose();
    }
  }

  Widget _buildCategoryPills({required bool isMobile}) {
    return SizedBox(
      height: 34,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        shrinkWrap: true,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: isMobile ? 16 : 0),
        itemCount: _categoryTags.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, idx) {
          final tag = _categoryTags[idx];
          final sel = tag == _activeTag;
          return VPress(
            onTap: () {
              setState(() => _activeTag = tag);
              _reload();
            },
            child: AnimatedContainer(
              duration: VMotion.fast,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sel
                    ? VColors.accentBlue.withValues(alpha: 0.38)
                    : VColors.glassElevated,
                borderRadius: BorderRadius.circular(VRadius.full),
                border: Border.all(
                  color: sel
                      ? VColors.accentBlue.withValues(alpha: 0.85)
                      : VColors.borderLight,
                  width: sel ? 1.0 : 0.6,
                ),
                boxShadow: sel
                    ? VShadow.emissive(VColors.accentBlue,
                        intensity: 0.65, radius: 14)
                    : null,
              ),
              child: Text(
                tag,
                style: VType.caption(
                  color: sel ? Colors.white : VColors.textSecondary,
                  weight: sel ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final isMobile = size.width < 768;
    final t = _selected;
    return Focus(
      focusNode: _keys,
      onKeyEvent: _onKey,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
              child: GestureDetector(
                  behavior: HitTestBehavior.opaque, onTap: widget.onClose)),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: size.height / 2,
            child: IgnorePointer(
              child: Transform(
                alignment: Alignment.bottomCenter,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001)
                  ..rotateX(60 * math.pi / 180),
                child: const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [Color(0x05FFFFFF), Color(0x00FFFFFF)],
                    ),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                if (isMobile) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
                    child: Row(
                      children: [
                        Expanded(
                            child: _SearchBar(
                                onSearch: _onSearch, onClear: _clearSearch)),
                        const SizedBox(width: 10),
                        VCircleButton(
                          icon: Icons.close_rounded,
                          size: 34,
                          tooltip: 'Close',
                          floating: true,
                          onTap: widget.onClose,
                        ),
                      ],
                    ),
                  ),
                  _buildCategoryPills(isMobile: true),
                ] else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(child: _buildCategoryPills(isMobile: false)),
                        const SizedBox(width: 16),
                        SizedBox(
                          width: (size.width * 0.28).clamp(240.0, 360.0),
                          child: _SearchBar(
                              onSearch: _onSearch, onClear: _clearSearch),
                        ),
                        const SizedBox(width: 12),
                        VCircleButton(
                          icon: Icons.close_rounded,
                          size: 34,
                          tooltip: 'Close',
                          floating: true,
                          onTap: widget.onClose,
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: _shown.isEmpty
                      ? _empty()
                      : LayoutBuilder(
                          builder: (context, box) {
                            final availH = box.maxHeight;
                            final compactH = availH < 640;
                            // Dynamically budget coverH so the 3D card + title + 3-row song wheel always fit inside availH without clipping
                            final coverH = (availH - 128.0)
                                .clamp(184.0, isMobile ? 256.0 : 316.0);
                            return SingleChildScrollView(
                              physics: const BouncingScrollPhysics(),
                              padding: EdgeInsets.fromLTRB(
                                  isMobile ? 16 : 32, 6, isMobile ? 16 : 32, 6),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _coverFlow(isMobile, size.width,
                                      coverH: coverH, compactH: compactH),
                                  if (t != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      t.name,
                                      textAlign: TextAlign.center,
                                      style: VType.title2(color: Colors.white)
                                          .copyWith(
                                        fontWeight: FontWeight.w600,
                                        shadows: const [
                                          Shadow(
                                              color: Color(0x99000000),
                                              blurRadius: 8,
                                              offset: Offset(0, 2))
                                        ],
                                      ),
                                    ),
                                    if (t.tracks.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      _tracks(t, compactH: true),
                                    ],
                                  ],
                                ],
                              ),
                            );
                          },
                        ),
                ),
                if (t != null)
                  Padding(
                    padding:
                        EdgeInsets.only(bottom: size.height < 640 ? 58 : 72),
                    child: Center(
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          // Locked → bought is a state change, so it fades and
                          // scales into the Apply button instead of snapping.
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 420),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            transitionBuilder: (child, anim) {
                              final curve = CurvedAnimation(
                                  parent: anim, curve: Curves.easeOutBack);
                              return FadeTransition(
                                opacity: anim,
                                child: ScaleTransition(
                                  scale: Tween<double>(begin: 0.9, end: 1)
                                      .animate(curve),
                                  child: child,
                                ),
                              );
                            },
                            child: KeyedSubtree(
                              key: ValueKey('${t.id}-'
                                  '${ThemePackStore.instance.isUnlocked(t.id)}'),
                              child: _apply(t),
                            ),
                          ),
                          if (_celebrating == t.id)
                            const IgnorePointer(child: _UnlockBurst()),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _coverFlow(bool isMobile, double width,
      {double coverH = 312, bool compactH = false}) {
    // Vertical 9:16 portrait wallpaper cards scaled proportionally to coverH so 3D projection never clips
    final cardH = (coverH * 0.76).clamp(140.0, isMobile ? 202.0 : 246.0);
    final cardW = (cardH * 0.632).roundToDouble();
    final spacing = isMobile ? 110.0 : (cardW * 0.94).clamp(112.0, 148.0);
    final reach = math.min(math.min(4, (width / spacing / 2).ceil() + 1),
        (_shown.length - 1) ~/ 2);
    return SizedBox(
      height: coverH,
      width: double.infinity,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragStart: (d) => _dragStartAt(d.globalPosition.dx),
        onHorizontalDragUpdate: (d) => _dragMoveTo(d.globalPosition.dx),
        onHorizontalDragEnd: (_) => _dragEnd(),
        onHorizontalDragCancel: _dragEnd,
        // A single carousel: one builder repaints the whole strip as a unit. Cards are just
        // positioned by their offset from it, so a scroll costs one rebuild, not one per card.
        child: AnimatedBuilder(
          animation: Listenable.merge([_move, _dragPos]),
          builder: (_, __) {
            final pos = _pos;
            final order = [for (int k = -reach; k <= reach; k++) _index + k]
              ..sort((a, b) => (b - pos).abs().compareTo((a - pos).abs()));
            return Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.center,
              children: [
                for (final i in order)
                  _cover(i, i - pos, cardW, cardH, spacing),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cover(
      int i, double offset, double cardW, double cardH, double spacing) {
    final center = offset.abs() < 0.1;
    final d = offset.abs();
    final m = Matrix4.identity()..setEntry(3, 2, 1 / 1500);
    if (center) {
      m
        ..translate(0.0, 0.0, -140.0)
        ..scale(1.12, 1.12, 1.12);
    } else {
      final k = math.max(0.78, 1.04 - d * 0.05);
      m
        ..translate(offset * spacing, 0.0, 80.0 * d)
        ..rotateY((offset < 0 ? 52 : -52) * math.pi / 180)
        ..scale(k, k, 1.0);
    }
    return Transform(
      alignment: Alignment.center,
      transform: m,
      child: GestureDetector(
        onTap: () => _select(i),
        child: _cardCache[i] ??= _cardBody(i, _at(i), cardW, cardH),
      ),
    );
  }

  /// The card's pixels: poster (or the live preview frame for the centre card) and its
  /// chrome. Built once per theme and reused by every animation frame.
  Widget _cardBody(int i, WallpaperTheme t, double cardW, double cardH) {
    final isCurrent = i == _index;
    final frames = _framesFor(i, t);
    Widget picture() => frames == null
        ? _Poster(theme: t)
        : ValueListenableBuilder<ui.Image?>(
            valueListenable: frames,
            builder: (_, img, __) => img == null
                ? _Poster(theme: t)
                : RawImage(
                    image: img,
                    fit: BoxFit.cover,
                    filterQuality: FilterQuality.high),
          );
    return SizedBox(
      width: cardW,
      height: cardH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                boxShadow: const [
                  BoxShadow(
                      color: Color(0xE6000000),
                      blurRadius: 50,
                      spreadRadius: -12,
                      offset: Offset(0, 25)),
                  BoxShadow(
                      color: Color(0x99000000),
                      blurRadius: 32,
                      offset: Offset(0, 8)),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Stack(fit: StackFit.expand, children: [
                  picture(),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0x1FFFFFFF),
                          Color(0x0AFFFFFF),
                          Color(0x00FFFFFF),
                          Color(0x05000000),
                          Color(0x28000000)
                        ],
                        stops: [0, 0.25, 0.5, 0.75, 1],
                      ),
                    ),
                  ),
                ]),
              ),
            ),
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: Colors.white
                          .withValues(alpha: isCurrent ? 0.45 : 0.16),
                      width: isCurrent ? 1.1 : 0.7),
                ),
              ),
            ),
          ),
          Positioned(
            top: cardH,
            left: 0,
            width: cardW,
            height: cardH * 0.45,
            child: IgnorePointer(
              child: Opacity(
                opacity: isCurrent ? 0.65 : 0.45,
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.diagonal3Values(1, -1, 1),
                  child: ShaderMask(
                    blendMode: BlendMode.dstIn,
                    shaderCallback: (r) => const LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Color(0xBFFFFFFF),
                        Color(0x55FFFFFF),
                        Color(0x00FFFFFF)
                      ],
                      stops: [0, 0.35, 0.85],
                    ).createShader(r),
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: picture()),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            top: cardH + 4,
            left: 0,
            width: cardW,
            height: 12,
            child: IgnorePointer(
              child: Opacity(
                opacity: isCurrent ? 0.6 : 0.35,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x0FFFFFFF),
                        Color(0x1FFFFFFF),
                        Color(0x00FFFFFF)
                      ],
                      stops: [0, 0.4, 1],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tracks(WallpaperTheme t, {bool compactH = false}) {
    final p = MusicPlayer.instance;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 450),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: AnimatedBuilder(
        key: ValueKey(t.id),
        animation: p,
        builder: (_, __) {
          final mine = p.queueId == t.id && p.index != null;
          return _TrackWheel(
            tracks: t.tracks,
            selected: (mine ? p.index! : _track).clamp(0, t.tracks.length - 1),
            disabledTracks: _disabledTracks,
            onToggleTrackEnabled: (i) => setState(() {
              if (_disabledTracks.contains(i)) {
                _disabledTracks.remove(i);
              } else if (_disabledTracks.length < t.tracks.length - 1) {
                _disabledTracks.add(i);
              }
            }),
            onSelect: (i) => _focusTrack(t, i),
            compactH: compactH,
          );
        },
      ),
    );
  }

  Widget _apply(WallpaperTheme t) {
    final store = ThemePackStore.instance;
    final price = store.priceFor(t);
    final isLocked = price != null && !store.isUnlocked(t.id);
    final isFree = ThemePackStore.isFree(price);

    if (isLocked) {
      final isCurrentlyPreviewed = widget.currentTheme.id == t.id;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Plain Preview / Set button: updates the live background immediately without IAP
          VPress(
            onTap: () {
              widget.onPreviewTheme(t);
              widget.onApplyTheme(t);
            },
            child: AnimatedContainer(
              duration: VMotion.fast,
              height: 38,
              constraints: const BoxConstraints(minWidth: 90),
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: BoxDecoration(
                color: isCurrentlyPreviewed
                    ? VColors.accentBlue
                    : VColors.glassElevated,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0x4DFFFFFF), width: 0.8),
              ),
              child: Center(
                widthFactor: 1,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                        isCurrentlyPreviewed
                            ? Icons.check_rounded
                            : Icons.visibility_rounded,
                        size: 16,
                        color: Colors.white),
                    const SizedBox(width: 6),
                    Text(isCurrentlyPreviewed ? 'Active' : 'Preview',
                        style: VType.callout(
                            color: Colors.white, weight: FontWeight.w600)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Production IAP Paywall Button
          VPress(
            onTap: () async {
              if (_buying) return;
              setState(() => _buying = true);
              final outcome = await store.buy(t);
              if (!mounted) return;
              setState(() => _buying = false);
              // Claimed is not applied: the pack turns into "Apply Theme" in
              // place, so the unlock stays visible instead of the market
              // vanishing under the animation.
              if (outcome == PurchaseOutcome.purchased && mounted) {
                _celebrate(t.id);
                return;
              }
              await PurchaseNotice.show(context, outcome,
                  bypassed: store.bypass);
            },
            child: AnimatedContainer(
              duration: VMotion.fast,
              height: 38,
              constraints: const BoxConstraints(minWidth: 112),
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: VColors.glassElevated,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0x4DFFFFFF), width: 0.8),
              ),
              child: Center(
                widthFactor: 1,
                child: _buying
                    ? const CupertinoActivityIndicator(
                        color: Colors.white, radius: 8)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                              isFree
                                  ? Icons.redeem_rounded
                                  : Icons.lock_outline_rounded,
                              size: 15,
                              color: Colors.white),
                          const SizedBox(width: 6),
                          Text(isFree ? 'Get' : 'Unlock $price',
                              style: VType.callout(
                                  color: Colors.white,
                                  weight: FontWeight.w600)),
                        ],
                      ),
              ),
            ),
          ),
        ],
      );
    }
    return VPress(
      onTap: () => widget.onApplyTheme(t),
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        decoration: BoxDecoration(
          color: VColors.accentBlue,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.check_rounded, size: 18, color: Colors.white),
            const SizedBox(width: 6),
            Text('Apply Theme',
                style: VType.callout(
                    color: Colors.white, weight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

class _TrackWheel extends StatefulWidget {
  final List<AmbientTrack> tracks;
  final int selected;
  final Set<int> disabledTracks;
  final ValueChanged<int> onToggleTrackEnabled;
  final ValueChanged<int> onSelect;
  final bool compactH;
  const _TrackWheel({
    required this.tracks,
    required this.selected,
    required this.disabledTracks,
    required this.onToggleTrackEnabled,
    required this.onSelect,
    this.compactH = false,
  });

  @override
  State<_TrackWheel> createState() => _TrackWheelState();
}

class _TrackWheelState extends State<_TrackWheel>
    with SingleTickerProviderStateMixin {
  double get _rowH => widget.compactH ? 28.0 : 34.0;
  int get _rows => widget.compactH ? 3 : 5;
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 560));
  double _from = 0, _to = 0, _drag = 0;
  bool _dragging = false;

  int get _n => widget.tracks.length;
  double get _pos => _dragging
      ? _to - _drag / _rowH
      : _from + (_to - _from) * Curves.easeOutCubic.transform(_c.value);
  int _wrap(int i) => ((i % _n) + _n) % _n;

  @override
  void initState() {
    super.initState();
    _from = _to = widget.selected.toDouble();
    _c.addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(_TrackWheel old) {
    super.didUpdateWidget(old);
    final at = _to.round();
    if (_wrap(at) != widget.selected && !_dragging) {
      final k = ((at - widget.selected) / _n).round();
      _glide(widget.selected + k * _n);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _glide(int i) {
    _from = _pos;
    _to = i.toDouble();
    _c.forward(from: 0);
  }

  void _choose(int i) {
    _glide(i);
    if (_wrap(i) != widget.selected) widget.onSelect(_wrap(i));
  }

  @override
  Widget build(BuildContext context) {
    final pos = _pos;
    final base = VType.callout(color: Colors.white, weight: FontWeight.w500)
        .copyWith(fontSize: widget.compactH ? 14 : 16, height: 1.2);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: (_) => setState(() {
        _to = pos;
        _drag = 0;
        _dragging = true;
        _c.stop();
      }),
      onVerticalDragUpdate: (d) => setState(() => _drag += d.delta.dy),
      onVerticalDragEnd: (d) {
        final flung = pos - (d.primaryVelocity ?? 0) / 1800;
        setState(() => _dragging = false);
        _from = _to = pos;
        _choose(flung.round());
      },
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: SizedBox(
          height: _rowH * _rows,
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x00FFFFFF),
                Color(0xFFFFFFFF),
                Color(0xFFFFFFFF),
                Color(0x00FFFFFF)
              ],
              stops: [0, 0.3, 0.7, 1],
            ).createShader(r),
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (int i = 0; i < _n; i++)
                  _row(i, _offset(i, pos), pos, base),
              ],
            ),
          ),
        ),
      ),
    );
  }

  double _offset(int i, double pos) {
    final half = _n / 2;
    return ((i - pos + half) % _n + _n) % _n - half;
  }

  Widget _row(int i, double offset, double pos, TextStyle base) {
    final d = offset.abs().clamp(0.0, 2.5);
    final focus = (1 - d).clamp(0.0, 1.0);
    final enabled = !widget.disabledTracks.contains(i);
    final isCenter = d < 0.35;
    Widget rowContent = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => widget.onToggleTrackEnabled(i),
          child: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Icon(
              enabled
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 14,
              color: enabled
                  ? (isCenter ? VColors.accentBlue : VColors.textSecondary)
                  : VColors.textTertiary,
            ),
          ),
        ),
        Flexible(
          child: Text(
            widget.tracks[i].title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: base.copyWith(
              color: enabled ? Colors.white : VColors.textTertiary,
              decoration: enabled ? null : TextDecoration.lineThrough,
              fontWeight:
                  FontWeight.lerp(FontWeight.w400, FontWeight.w600, focus),
              shadows: const [
                Shadow(
                    color: Color(0x80000000),
                    blurRadius: 8,
                    offset: Offset(0, 2))
              ],
            ),
          ),
        ),
        if (isCenter) ...[
          const SizedBox(width: 6),
          const Icon(Icons.graphic_eq_rounded,
              size: 14, color: VColors.accentBlue),
        ],
      ],
    );
    if (d > 0.04) {
      final sigma = 1.6 * d;
      rowContent = ImageFiltered(
          imageFilter: ui.ImageFilter.blur(
              sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.decal),
          child: rowContent);
    }
    return Positioned(
      left: 0,
      right: 0,
      top: (_rows - 1) / 2 * _rowH + offset * _rowH,
      height: _rowH,
      child: GestureDetector(
        onTap: () => _choose((pos + offset).round()),
        child: Center(
          child: Opacity(
            opacity: (1 - 0.34 * d).clamp(0.15, 1.0),
            child: Transform.scale(
                scale: 1 - 0.1 * d,
                child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: rowContent)),
          ),
        ),
      ),
    );
  }
}

class _Poster extends StatelessWidget {
  final WallpaperTheme theme;
  const _Poster({required this.theme});

  @override
  Widget build(BuildContext context) {
    const empty = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF030712), Colors.black]),
      ),
    );
    if (theme.assetPath.isEmpty) return empty;
    return ListenableBuilder(
      listenable: ThemeBlurCache.instance,
      builder: (context, _) {
        final cached = ThemeBlurCache.instance.posterOf(theme.assetPath);
        if (cached != null) {
          return RawImage(
            image: cached,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
          );
        }
        ThemeBlurCache.instance.ensurePoster(theme.assetPath);
        // A cloud theme's poster is a URL, which Image.asset cannot open; the
        // browser's own image cache paints it while the decoded poster is made.
        if (ThemeMediaAssetBundle.isNetworkKey(theme.assetPath)) {
          return Image.network(
            theme.assetPath,
            fit: BoxFit.cover,
            filterQuality: FilterQuality.medium,
            gaplessPlayback: true,
            frameBuilder: (_, child, frame, sync) =>
                frame == null && !sync ? empty : child,
            errorBuilder: (_, __, ___) => empty,
          );
        }
        return Image.asset(
          theme.assetPath,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          frameBuilder: (_, child, frame, sync) =>
              frame == null && !sync ? empty : child,
          errorBuilder: (_, __, ___) => empty,
        );
      },
    );
  }
}

class _SearchBar extends StatefulWidget {
  final ValueChanged<String> onSearch;
  final VoidCallback onClear;
  const _SearchBar({required this.onSearch, required this.onClear});

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  final TextEditingController _c = Drafts.text('premium.search');

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: VSearchField(
        controller: _c,
        hint: 'Search premium themes...',
        onChanged: (v) {
          setState(() {});
          if (v.trim().isEmpty) {
            widget.onClear();
          } else {
            widget.onSearch(v);
          }
        },
      ),
    );
  }
}

/// The moment a pack becomes yours: a ring opens out of the button and a
/// "Unlocked" badge lifts and fades, once, over 1.2 s.
class _UnlockBurst extends StatefulWidget {
  const _UnlockBurst();

  @override
  State<_UnlockBurst> createState() => _UnlockBurstState();
}

class _UnlockBurstState extends State<_UnlockBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = _c.value;
        final ring = Curves.easeOutCubic.transform((t / 0.62).clamp(0.0, 1.0));
        final lift = Curves.easeOutCubic.transform((t / 0.5).clamp(0.0, 1.0));
        final pop = Curves.easeOutBack.transform((t / 0.3).clamp(0.0, 1.0));
        final fade = 1 - Curves.easeIn.transform(((t - 0.55) / 0.45).clamp(0.0, 1.0));
        return SizedBox(
          width: 260,
          height: 38,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // The ring that opens out of the pills.
              Opacity(
                opacity: (fade * 0.85).clamp(0.0, 1.0),
                child: Transform.scale(
                  scale: 0.5 + ring * 3.2,
                  child: Container(
                    width: 44,
                    height: 38,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: VColors.accentBlue.withValues(alpha: 0.9),
                        width: 2,
                      ),
                    ),
                  ),
                ),
              ),
              // The badge with the word.
              Opacity(
                opacity: fade,
                child: Transform.translate(
                  offset: Offset(0, -26 * lift),
                  child: Transform.scale(
                    scale: 0.55 + pop * 0.45,
                    child: Container(
                      padding:
                          const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: VColors.accentBlue,
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: [
                          BoxShadow(
                            color: VColors.accentBlue.withValues(alpha: 0.45),
                            blurRadius: 18,
                            spreadRadius: 1,
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_open_rounded,
                              size: 15, color: Colors.white),
                          const SizedBox(width: 6),
                          Text('Unlocked',
                              style: VType.callout(
                                  color: Colors.white, weight: FontWeight.w600)),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}