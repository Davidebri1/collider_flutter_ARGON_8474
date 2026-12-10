import '../../core/drafts.dart';
import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/audio/music_player.dart';
import '../../core/ui/failure_bus.dart';
import '../../core/lifecycle/surface_lifecycle.dart';
import '../../core/media/live_frames.dart';
import '../../core/media/native_video_surface.dart';
import '../../core/media/theme_blur_layer.dart';
import '../../core/media/premium_theme_market.dart';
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

class _PremiumThemeMarketViewState extends State<PremiumThemeMarketView> with SingleTickerProviderStateMixin {
  String _query = '';
  final Set<int> _disabledTracks = {};
  List<WallpaperTheme> _shown = const [];
  int _index = 0;

  /// The categories the market is filed under. They are the reader's own: they can be added,
  /// taken away, and they are remembered between sessions.
  static const _kCategoriesKey = 'collider_premium_categories_v1';
  static const _defaultCategoryTags = <String>[
    'All Themes',
    'Spatial Rooms',
    'Nature & Sea',
    'Sci-Fi & Cosmos',
    'Architecture',
  ];
  List<String> _categoryTags = List<String>.from(_defaultCategoryTags);
  String _activeTag = 'All Themes';






  bool _dragging = false;
  double _dragStart = 0, _dragOffset = 0, _velocity = 0;
  int _lastDragTime = 0;
  late final AnimationController _move = AnimationController(vsync: this, duration: const Duration(milliseconds: 400));
  double _from = 0, _to = 0;
  final FocusNode _keys = FocusNode();
  final Map<int, LiveFrames> _live = {};
  int _track = 0;
  bool _buying = false;
  bool _active = true;
  bool _wasPlaying = false;

  static const _ease = Cubic(0.23, 1, 0.32, 1);

  WallpaperTheme? get _selected => _shown.isEmpty ? null : _at(_index);
  WallpaperTheme _at(int i) => _shown[((i % _shown.length) + _shown.length) % _shown.length];
  double get _pos => _from + (_to - _from) * _ease.transform(_move.value);

  bool _computeShouldPlay() =>
      SurfaceLifecycle.active.value == 'premium' &&
      !SurfaceLifecycle.overlayCovering.value &&
      SurfaceLifecycle.appFocused.value &&
      LiveFrames.windowFocused.value;

  @override
  void initState() {
    super.initState();
    _active = _computeShouldPlay();
    SurfaceLifecycle.active.addListener(_onLifecycleChanged);
    SurfaceLifecycle.overlayCovering.addListener(_onLifecycleChanged);
    SurfaceLifecycle.appFocused.addListener(_onLifecycleChanged);
    LiveFrames.windowFocused.addListener(_onLifecycleChanged);
    PremiumAmbient.playing.value = _active;
    PremiumThemeMarket.instance.addListener(_reload);
    PremiumThemeMarket.instance.init();
    ThemePackStore.instance.addListener(_storeChanged);
    ThemePackStore.instance.init();
    _move.addListener(() => setState(() {}));
    _reload();
    _loadCategories();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _onLifecycleChanged();
      if (_active) _keys.requestFocus();
    });
  }

  /// Synchronizes playback, blur-on-pause, and resume across surface switches,
  /// modal/overlay cover (Apps/Settings), window blur, and tab visibility changes.
  void _onLifecycleChanged() {
    final active = _computeShouldPlay();
    if (active == _active) return;
    _active = active;
    PremiumAmbient.playing.value = active;
    if (active) {
      for (final f in _live.values) {
        f.play();
      }
      if (_wasPlaying && !MusicPlayer.instance.playing) MusicPlayer.instance.toggle();
    } else {
      _wasPlaying = MusicPlayer.instance.playing;
      if (_wasPlaying) MusicPlayer.instance.toggle();
      for (final f in _live.values) {
        f.pause();
      }
      _search?.cancel();
      _move.stop();
      _keys.unfocus();
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    SurfaceLifecycle.active.removeListener(_onLifecycleChanged);
    SurfaceLifecycle.overlayCovering.removeListener(_onLifecycleChanged);
    SurfaceLifecycle.appFocused.removeListener(_onLifecycleChanged);
    LiveFrames.windowFocused.removeListener(_onLifecycleChanged);
    PremiumThemeMarket.instance.removeListener(_reload);
    ThemePackStore.instance.removeListener(_storeChanged);
    _search?.cancel();
    _move.dispose();
    _keys.dispose();
    for (final f in _live.values) {
      f.dispose();
    }
    super.dispose();
  }

  void _storeChanged() {
    if (mounted) setState(() {});
  }

  /// The categories are the reader's own: they can be added, taken away, and they are
  /// remembered between sessions.
  Future<void> _loadCategories() async {
    try {
      final p = await SharedPreferences.getInstance();
      final saved = p.getStringList(_kCategoriesKey);
      if (!mounted || saved == null || saved.isEmpty) return;
      setState(() {
        _categoryTags = saved.contains('All Themes')
            ? List<String>.from(saved)
            : <String>['All Themes', ...saved];
        if (!_categoryTags.contains(_activeTag)) _activeTag = 'All Themes';
      });
    } catch (e) {
      // The reader's own categories did not come back; the market still opens,
      // but the loss is said out loud.
      FailureBus.instance.report(
        id: 'market.categories.load',
        title: 'Your theme categories could not be loaded',
        detail: shortFailureDetail(e),
        source: 'Premium Market',
        onRetry: _loadCategories,
      );
    }
  }

  Future<void> _saveCategories() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_kCategoriesKey, _categoryTags);
    } catch (e) {
      // The categories still work this session; they just will not be there
      // next time.
      FailureBus.instance.report(
        id: 'market.categories.save',
        title: 'Your theme categories could not be saved',
        detail: shortFailureDetail(e),
        source: 'Premium Market',
        onRetry: _saveCategories,
      );
    }
  }

  void _addCategory(String raw, TextEditingController controller, StateSetter setModalState) {
    final clean = raw.trim();
    if (clean.isEmpty || _categoryTags.contains(clean)) return;
    setState(() => _categoryTags.add(clean));
    setModalState(() {});
    controller.clear();
    _saveCategories();
  }

  /// The categories, as a row of pills, with the editor behind the last one.
  Widget _buildCategoryPills() {
    return SizedBox(
      height: 34,
      child: ListView(
        scrollDirection: Axis.horizontal,
        shrinkWrap: true,
        physics: const BouncingScrollPhysics(),
        children: [
          for (final tag in _categoryTags)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: VPress(
                onTap: () {
                  setState(() => _activeTag = tag);
                  _reload();
                },
                child: Container(
                  height: 30,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: tag == _activeTag ? VColors.accentBlue : VColors.glassElevated,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0x52FFFFFF), width: 0.7),
                  ),
                  child: Text(tag, style: VType.caption(color: Colors.white, weight: FontWeight.w600)),
                ),
              ),
            ),
          VPress(
            onTap: _openEditCategoriesModal,
            tooltip: 'Edit Categories',
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: VColors.glassElevated,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0x52FFFFFF), width: 0.7),
              ),
              child: const Icon(Icons.tune_rounded, size: 14, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  /// The editor for the categories: add one, take one away, done.
  Future<void> _openEditCategoriesModal() async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      barrierColor: Colors.transparent,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, setModalState) {
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Material(
                  color: const Color(0xF2121620),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Edit Theme Categories', style: VType.callout(color: Colors.white, weight: FontWeight.w700)),
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final tag in _categoryTags)
                              InputChip(
                                label: Text(tag),
                                onDeleted: tag == 'All Themes'
                                    ? null
                                    : () {
                                        setState(() {
                                          _categoryTags.remove(tag);
                                          if (_activeTag == tag) _activeTag = 'All Themes';
                                        });
                                        setModalState(() {});
                                        _saveCategories();
                                      },
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: controller,
                                style: VType.caption(color: Colors.white),
                                decoration: InputDecoration(
                                  hintText: 'Add a category',
                                  hintStyle: VType.caption(color: VColors.textTertiary),
                                  border: InputBorder.none,
                                  isDense: true,
                                ),
                                onSubmitted: (v) => _addCategory(v, controller, setModalState),
                              ),
                            ),
                            VPress(
                              onTap: () => _addCategory(controller.text, controller, setModalState),
                              child: const Icon(Icons.add_circle_rounded, size: 20, color: VColors.accentBlue),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        VPress(
                          onTap: () => Navigator.of(dialogContext).pop(),
                          child: Container(
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(color: VColors.accentBlue, borderRadius: BorderRadius.circular(10)),
                            child: Text('Done', style: VType.callout(color: Colors.white, weight: FontWeight.w600)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    controller.dispose();
  }

  Widget _empty() {
    final cloud = PremiumThemeMarket.instance;
    if (cloud.failed) {
      // The store could not be read. It says so; it does not show something else instead.
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('The wallpapers could not be loaded.', textAlign: TextAlign.center, style: VType.callout(color: VColors.textSecondary)),
          const SizedBox(height: 14),
          VPress(
            onTap: () => cloud.reload(),
            child: IntrinsicWidth(
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(999)),
                child: Center(child: Text('Try again', style: VType.callout(color: Colors.white, weight: FontWeight.w600))),
              ),
            ),
          ),
        ]),
      );
    }
    if (!cloud.loaded) {
      return const Center(
        child: CupertinoActivityIndicator(radius: 14, color: Color(0xFF9CA3AF)),
      );
    }
    // The market answered and the bucket is empty. An empty market is not a fault, so it gets no words.
    return const Center(
      child: Icon(Icons.wallpaper_rounded, size: 34, color: Color(0x55FFFFFF)),
    );
  }

  void _reload() {
    // The market sells what is for sale. The wallpapers that ship with the app live in the
    // gallery, not on the shop floor.
    final rawAll = WallpaperCatalog.premiumThemes;
    final seenIds = <String>{};
    final all = <WallpaperTheme>[
      for (final t in rawAll)
        if (seenIds.add(t.id)) t,
    ];
    ThemePackStore.instance.loadPrices(all);
    final q = _query.trim().toLowerCase();
    var found = all.where((t) {
      final matchesQ = q.isEmpty || t.name.toLowerCase().contains(q) || t.id.contains(q);
      return matchesQ;
    }).toList();
    if (_activeTag != 'All Themes') {
      final tagged = found.where((t) => t.tags.contains(_activeTag)).toList();
      if (tagged.isNotEmpty) found = tagged;
    }
    if (found.isEmpty) found = all;
    final keep = _selected?.id;
    setState(() {
      _shown = found;
      final i = keep == null ? -1 : found.indexWhere((t) => t.id == keep);
      _index = i >= 0 ? i : found.length ~/ 2;
      _from = _to = _index.toDouble();
      _dropFrames();
    });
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
    _from = _pos + (_dragging ? -_dragOffset / 100 : 0);
    _to = i.toDouble();
    final moved = i != _index;
    _index = i;
    _move.forward(from: 0);
    if (!moved) return;
    _track = 0;
    _dropFrames();
    final t = _selected!;
    if (PremiumAmbient.playing.value) _playSong(t);
  }

  void _dragStartAt(double x) {
    _dragging = true;
    _dragStart = x;
    _dragOffset = 0;
    _velocity = 0;
    _lastDragTime = DateTime.now().millisecondsSinceEpoch;
  }

  void _dragMoveTo(double x) {
    if (!_dragging) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    final dt = math.max(now - _lastDragTime, 1);
    final offset = x - _dragStart;
    setState(() {
      _velocity = (offset - _dragOffset) / dt;
      _dragOffset = offset;
    });
    _lastDragTime = now;
  }

  void _dragEnd() {
    if (!_dragging) return;
    const threshold = 50.0, velocityThreshold = 0.5, highVelocityThreshold = 2.0;
    var target = _index;
    final distance = _dragOffset.abs(), speed = _velocity.abs();
    if (distance > threshold || speed > velocityThreshold) {
      var jump = 1;
      if (speed > highVelocityThreshold) jump = math.min(2, (speed / 1.5).ceil());
      if (distance > threshold * 2) jump = math.max(jump, (distance / (threshold * 1.5)).floor());
      if (_dragOffset < 0 || _velocity < -velocityThreshold) {
        target = _index + jump;
      } else if (_dragOffset > 0 || _velocity > velocityThreshold) {
        target = _index - jump;
      }
    }
    _select(target);
    _dragging = false;
    setState(() {
      _dragOffset = 0;
      _velocity = 0;
    });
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
    // On Web, the active card uses hardware GPU <video> (NativeVideoSurface) to avoid
    // 30MB/frame canvas-to-WASM readback CPU spikes; LiveFrames runs only on native platforms.
    if (kIsWeb || i != _index || t.videoPath == null) return null;
    final frames = _live[i] ??= LiveFrames(themeMediaUrl(t.videoPath!), width: 0, fps: 0);
    if (!_active) frames.pause();
    return frames.frame;
  }

  void _dropFrames() {
    final gone = _live.keys.where((k) => k != _index).toList();
    for (final k in gone) {
      _live.remove(k)?.dispose();
    }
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
          // Cinematic dark shade is part of the market itself. It is always on,
          // never a by-product of unlocking or applying a wallpaper.
          Positioned.fill(
            child: ColoredBox(
              color: const Color(0x80000000),
              child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: widget.onClose),
            ),
          ),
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
                    padding: const EdgeInsets.fromLTRB(24, 8, 16, 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 236),
                          child: _SearchBar(onSearch: _onSearch, onClear: _clearSearch),
                        ),
                        const SizedBox(width: 8),
                        VCircleButton(
                          icon: Icons.close_rounded,
                          size: 32,
                          tooltip: 'Close',
                          floating: true,
                          onTap: widget.onClose,
                        ),
                      ],
                    ),
                  ),
                ] else
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 14, 24, 6),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        const SizedBox(width: 16),
                        SizedBox(
                          width: (size.width * 0.28).clamp(240.0, 360.0),
                          child: _SearchBar(onSearch: _onSearch, onClear: _clearSearch),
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
                if (PremiumThemeMarket.instance.failed)
                  Padding(
                    padding: EdgeInsets.fromLTRB(isMobile ? 24 : 32, 0, isMobile ? 16 : 32, 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(color: const Color(0x33FFFFFF), borderRadius: BorderRadius.circular(10)),
                      child: Text(
                        'The market could not be read. These are the wallpapers that ship with the app.',
                        style: VType.caption(color: Colors.white),
                      ),
                    ),
                  ),
                Padding(
                  padding: EdgeInsets.fromLTRB(isMobile ? 24 : 32, 0, isMobile ? 16 : 32, 8),
                  child: _buildCategoryPills(),
                ),
                Expanded(
                  child: _shown.isEmpty
                      ? _empty()
                      : LayoutBuilder(
                          builder: (context, box) {
                            final availH = box.maxHeight;
                            final compactH = availH < 680;
                            final coverH = (availH - 210.0).clamp(168.0, isMobile ? 226.0 : 304.0);
                            return Center(
                              child: SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                padding: EdgeInsets.fromLTRB(isMobile ? 44 : 32, 2, isMobile ? 12 : 32, 96),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _coverFlow(isMobile, size.width - (isMobile ? 56 : 0), coverH: coverH, compactH: compactH),
                                    if (t != null) ...[
                                      const SizedBox(height: 6),
                                      Text(
                                        t.name,
                                        textAlign: TextAlign.center,
                                        style: VType.title2(color: Colors.white).copyWith(
                                          fontWeight: FontWeight.w600,
                                          shadows: const [Shadow(color: Color(0x99000000), blurRadius: 8, offset: Offset(0, 2))],
                                        ),
                                      ),
                                      if (t.tracks.isNotEmpty) ...[
                                        const SizedBox(height: 4),
                                        _tracks(t, compactH: true),
                                      ],
                                      const SizedBox(height: 10),
                                      Center(child: _apply(t)),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _coverFlow(bool isMobile, double width, {double coverH = 312, bool compactH = false}) {
    // Vertical 9:16 portrait wallpaper cards scaled proportionally to coverH so 3D projection never clips
    final cardH = (coverH * 0.76).clamp(140.0, isMobile ? 202.0 : 246.0);
    final cardW = (cardH * 0.632).roundToDouble();
    final spacing = isMobile ? 110.0 : (cardW * 0.94).clamp(112.0, 148.0);
    final drag = _dragging ? _dragOffset / 100 : 0.0;
    final pos = _pos - drag;
    final reach = math.min(math.min(4, (width / spacing / 2).ceil() + 1), (_shown.length - 1) ~/ 2);
    final order = [for (int k = -reach; k <= reach; k++) _index + k]..sort((a, b) => (b - pos).abs().compareTo((a - pos).abs()));
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)],
        stops: [0.0, 0.11, 0.89, 1.0],
      ).createShader(r),
      child: SizedBox(
        height: coverH,
        width: double.infinity,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: (d) => _dragStartAt(d.globalPosition.dx),
          onHorizontalDragUpdate: (d) => _dragMoveTo(d.globalPosition.dx),
          onHorizontalDragEnd: (_) => _dragEnd(),
          onHorizontalDragCancel: _dragEnd,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              for (final i in order) _cover(i, i - pos, cardW, cardH, spacing),
            ],
          ),
        ),
      ),
    );
  }

  Widget _cover(int i, double offset, double cardW, double cardH, double spacing) {
    final t = _at(i);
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
    const opacity = 1.0;
    final isCurrent = i == _index;
    final paused = !_active;
    final frames = _framesFor(i, t);
    Widget baseMedia() {
      // A clip is the clip. The focused card plays it; every other card holds it paused.
      if (t.videoPath != null && t.videoPath!.isNotEmpty) {
        if (kIsWeb && isCurrent && SurfaceLifecycle.active.value == 'premium') {
          // The clip is played over its own picture, so the card is never a hole while the
          // clip is still loading.
          return Stack(
            fit: StackFit.expand,
            children: [
              ThemePicture(theme: t, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
              NativeVideoSurface(
                url: themeMediaUrl(t.videoPath!),
                playing: _active,
                blurred: paused,
                fit: BoxFit.cover,
              ),
            ],
          );
        }
        if (frames == null) return ThemeClip(theme: t, fit: BoxFit.cover);
        return ValueListenableBuilder<ui.Image?>(
          valueListenable: frames,
          builder: (_, img, __) => img == null
              ? ThemeClip(theme: t, fit: BoxFit.cover)
              : RawImage(image: img, fit: BoxFit.contain, filterQuality: FilterQuality.high),
        );
      }
      return ThemePicture(theme: t, fit: BoxFit.cover, filterQuality: FilterQuality.medium);
    }

    Widget picture() => paused && (!kIsWeb || !isCurrent || t.videoPath == null)
        ? MediaBlur.apply(sigma: 18, child: baseMedia())
        : baseMedia();
    return Transform(
      alignment: Alignment.center,
      transform: m,
      child: Opacity(
        opacity: opacity,
        child: GestureDetector(
          onTap: () => _select(i),
          child: SizedBox(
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
                        BoxShadow(color: Color(0xE6000000), blurRadius: 50, spreadRadius: -12, offset: Offset(0, 25)),
                        BoxShadow(color: Color(0x99000000), blurRadius: 32, offset: Offset(0, 8)),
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
                              colors: [Color(0x1FFFFFFF), Color(0x0AFFFFFF), Color(0x00FFFFFF), Color(0x05000000), Color(0x28000000)],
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
                        border: Border.all(color: Colors.white.withValues(alpha: isCurrent ? 0.45 : 0.16), width: isCurrent ? 1.1 : 0.7),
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
                            colors: [Color(0xBFFFFFFF), Color(0x55FFFFFF), Color(0x00FFFFFF)],
                            stops: [0, 0.35, 0.85],
                          ).createShader(r),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            // The reflection is drawn by the app, so only a picture can be in it.
                            child: t.assetPath.isEmpty
                                ? const SizedBox.shrink()
                                : (paused
                                    ? MediaBlur.apply(sigma: 18, child: ThemePicture(theme: t, fit: BoxFit.cover, filterQuality: FilterQuality.medium))
                                    : ThemePicture(theme: t, fit: BoxFit.cover, filterQuality: FilterQuality.medium)),
                          ),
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
                            colors: [Color(0x0FFFFFFF), Color(0x1FFFFFFF), Color(0x00FFFFFF)],
                            stops: [0, 0.4, 1],
                          ),
                        ),
                      ),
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
                color: isCurrentlyPreviewed ? VColors.accentBlue : VColors.glassElevated,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: const Color(0x4DFFFFFF), width: 0.8),
              ),
              child: Center(
                widthFactor: 1,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(isCurrentlyPreviewed ? Icons.check_rounded : Icons.visibility_rounded, size: 16, color: Colors.white),
                    const SizedBox(width: 6),
                    Text(isCurrentlyPreviewed ? 'Active' : 'Preview', style: VType.callout(color: Colors.white, weight: FontWeight.w600)),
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
              await PurchaseNotice.show(context, outcome, bypassed: store.bypass);
              if (outcome == PurchaseOutcome.purchased && mounted) widget.onApplyTheme(t);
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
                    ? const CupertinoActivityIndicator(color: Colors.white, radius: 8)
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.lock_outline_rounded, size: 15, color: Colors.white),
                          const SizedBox(width: 6),
                          Text('Unlock $price', style: VType.callout(color: Colors.white, weight: FontWeight.w600)),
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
            Text('Apply Theme', style: VType.callout(color: Colors.white, weight: FontWeight.w600)),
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

class _TrackWheelState extends State<_TrackWheel> with SingleTickerProviderStateMixin {
  double get _rowH => widget.compactH ? 28.0 : 34.0;
  int get _rows => widget.compactH ? 3 : 5;
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 560));
  double _from = 0, _to = 0, _drag = 0;
  bool _dragging = false;

  int get _n => widget.tracks.length;
  double get _pos => _dragging ? _to - _drag / _rowH : _from + (_to - _from) * Curves.easeOutCubic.transform(_c.value);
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
    final base = VType.callout(color: Colors.white, weight: FontWeight.w500).copyWith(fontSize: widget.compactH ? 14 : 16, height: 1.2);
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
              colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
              stops: [0, 0.3, 0.7, 1],
            ).createShader(r),
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                for (int i = 0; i < _n; i++) _row(i, _offset(i, pos), pos, base),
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
              enabled ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
              size: 14,
              color: enabled ? (isCenter ? VColors.accentBlue : VColors.textSecondary) : VColors.textTertiary,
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
              fontWeight: FontWeight.lerp(FontWeight.w400, FontWeight.w600, focus),
              shadows: const [Shadow(color: Color(0x80000000), blurRadius: 8, offset: Offset(0, 2))],
            ),
          ),
        ),
        if (isCenter) ...[
          const SizedBox(width: 6),
          const Icon(Icons.graphic_eq_rounded, size: 14, color: VColors.accentBlue),
        ],
      ],
    );
    if (d > 0.04) {
      final sigma = 1.6 * d;
      rowContent = ImageFiltered(imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.decal), child: rowContent);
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
            child: Transform.scale(scale: 1 - 0.1 * d, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: rowContent)),
          ),
        ),
      ),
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
