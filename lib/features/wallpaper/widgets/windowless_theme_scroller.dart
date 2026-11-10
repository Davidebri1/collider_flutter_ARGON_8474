import 'dart:math' as math;
import 'dart:ui' as ui show Image;
import 'dart:ui' show ImageFilter;
import 'package:material_ui/material_ui.dart';
import '../../../models/theme_def.dart';
import '../../../core/media/live_frames.dart';
import '../../../core/media/theme_blur_cache.dart';
import '../../../core/vision/vision_kit.dart';
import '../../theme/theme_living_media.dart';
import '../../theme/theme_pack_store.dart';

/// Theme Gallery, from Vision Pro Spatial UI Kit 69:1926 ("Photos - Memories", a 1920 x 1080 frame).
/// The frame, in its own numbers:
///   picture 731 x 725 at 594,98, radius 25, with a blurred copy of itself behind it as its glow
///   round controls 50 across, 26 below the picture's top; the left one 31 in, the right one 24 in
///   name 700 24/29 at 49 in from the left, 134 above the picture's foot
///   play, progress line and speaker in one row, 49 in from the left, 36 in from the right, 33 above the foot
///   strip of thumbnails 700 x 86, 22 under the picture: the chosen one 86 x 86 in the middle, the others
///   50 x 86, 10 apart; it fades out over its first 258 and its last 169
/// Every one of these is multiplied by one scale, k = picture width / 731, so the relationships hold.
/// Where the app departs from the frame, docs\DEVIATIONS.md says where and why.
class WindowlessThemeScroller extends StatefulWidget {
  final WallpaperTheme currentTheme;
  final ValueChanged<WallpaperTheme> onConfirmTheme;
  final VoidCallback onCancel;
  final VoidCallback onUpgradeTier;

  const WindowlessThemeScroller({
    super.key,
    required this.currentTheme,
    required this.onConfirmTheme,
    required this.onCancel,
    required this.onUpgradeTier,
  });

  @override
  State<WindowlessThemeScroller> createState() => _WindowlessThemeScrollerState();
}

class _WindowlessThemeScrollerState extends State<WindowlessThemeScroller> {
  late WallpaperTheme _previewed;
  final ScrollController _strip = ScrollController();

  /// The previewed theme moving, frame by frame, when it is a live wallpaper. Only the preview pane shows it:
  /// browsing never touches the wallpaper behind the gallery.
  LiveFrames? _frames;

  /// How far the gallery has been pulled up toward the live wallpapers: 0 at rest, 1 in focus.
  double _pull = 0;

  // Deviation D3: a thumbnail is 56 tall, not 86 x k (39 on a phone): a finger has to hit it.
  static const _thumbH = 56.0;
  static const _thumbW = _thumbH * 50 / 86;
  static const _gap = 6.0;

  /// The free themes, then the live wallpapers that have been bought
  /// (David, 4 Oct 2026: "the theme gallery can be the place for the 'purchased' section").
  List<WallpaperTheme> get _themes => [
        ...WallpaperCatalog.freeThemes,
        for (final t in WallpaperCatalog.premiumThemes)
          if (ThemePackStore.instance.isUnlocked(t.id)) t,
      ];

  @override
  void initState() {
    super.initState();
    // The gallery is an overlay with its own place: it opens where it was last left, or on its first theme. It never
    // reads or changes the wallpaper behind it until a theme is set.
    _previewed = _themes.where((t) => t.id == _lastBrowsed).firstOrNull ?? _themes.first;
    _bindFrames();
    ThemeBlurCache.instance.prewarmThemes(_themes);
    ThemePackStore.instance.init().then((_) {
      if (mounted) {
        ThemeBlurCache.instance.prewarmThemes(_themes);
        setState(() {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final i = _themes.indexWhere((t) => t.id == _previewed.id);
      if (i > 0 && _strip.hasClients) _strip.jumpTo(i * (_thumbW + _gap));
    });
  }

  @override
  void dispose() {
    _frames?.dispose();
    _strip.dispose();
    super.dispose();
  }

  /// Where the gallery was last left, for this run of the app.
  static String? _lastBrowsed;

  void _bindFrames() {
    _frames?.dispose();
    final v = _previewed.videoPath;
    _frames = v == null ? null : LiveFrames(themeMediaUrl(v), fps: 24);
  }

  void _select(WallpaperTheme t) {
    if (t.id == _previewed.id) return;
    _lastBrowsed = t.id;
    setState(() {
      _previewed = t;
      _bindFrames();
    });
    final i = _themes.indexWhere((x) => x.id == t.id);
    // the chosen thumbnail comes to the middle of the strip, as in the frame
    if (_strip.hasClients) _strip.animateTo(i * (_thumbW + _gap), duration: VMotion.base, curve: Curves.easeOutCubic);
  }

  void _step(int by) {
    final i = _themes.indexWhere((t) => t.id == _previewed.id);
    _select(_themes[(i + by).clamp(0, _themes.length - 1)]);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    // The frame leaves 98 of its 1080 above the picture: 9.07% of its short side. The same margin is kept
    // on this screen's short side, and the picture is never more of the height than it is in the frame.
    final margin = math.min(size.width, size.height) * 98 / 1080;
    final s = math.min(size.width - 2 * margin, size.height * 725 / 1080).clamp(200.0, 640.0).toDouble();
    final k = s / 731;
    final pictureH = s * 725 / 731;
    final stripW = 700 * k;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onVerticalDragUpdate: (d) => setState(() => _pull = (_pull - d.delta.dy / 150).clamp(0.0, 1.0)),
      onVerticalDragEnd: (d) {
        final go = (d.primaryVelocity ?? 0) < -300 || _pull > 0.55;
        setState(() => _pull = 0);
        if (go) widget.onUpgradeTier();
      },
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // The live wallpapers are one tier up: seen above the gallery, out of focus, fading upward.
            // Pulling up brings them into focus and opens them. (Not in the frame: deviation D5.)
            SizedBox(width: s, child: _LivePeek(pull: _pull, onTap: widget.onUpgradeTier)),
            SizedBox(height: 22 * k),
            SizedBox(width: s, height: pictureH, child: _picture(k)),
            SizedBox(height: math.max(26 * k, 14)),
            SizedBox(width: s, child: _CinemaTitle(name: _previewed.name, dim: _pull)),
            SizedBox(height: math.max(22 * k, 12)),
            SizedBox(width: stripW, height: _thumbH, child: _thumbnails(stripW)),
            const SizedBox(height: 18),
            _actions(),
          ],
        ),
      ),
    );
  }

  /// The preview pane: the picture alone (moving, for a live wallpaper), with its own colour glowing behind it.
  /// Nothing sits on it.
  Widget _picture(double k) {
    final radius = math.max(25 * k, 12.0);
    final still = _previewed.assetPath.isEmpty
        ? ThemeCoverMedia(theme: _previewed)
        : ThemePosterImage(theme: _previewed, filterQuality: FilterQuality.high);
    final frames = _frames;
    final face = frames == null
        ? still
        : ValueListenableBuilder<ui.Image?>(
            valueListenable: frames.frame,
            builder: (_, img, __) => img == null ? still : RawImage(image: img, fit: BoxFit.cover, filterQuality: FilterQuality.high),
          );
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AnimatedSwitcher(
        duration: VMotion.base,
        child: SizedBox.expand(key: ValueKey(_previewed.id), child: face),
      ),
    );
    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v < -150) _step(1);
        if (v > 150) _step(-1);
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // the picture's own colour, blurred, behind it — pulled from ThemeBlurCache (galleryGlow preset)
          if (_previewed.assetPath.isNotEmpty)
          Positioned(
            left: -24 * k,
            right: -24 * k,
            top: -24 * k,
            bottom: -24 * k,
            child: IgnorePointer(
              child: Opacity(
                opacity: 0.85,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius + 16),
                  child: CachedThemeSurface(
                    assetPath: _previewed.assetPath,
                    preset: ThemeBlurPreset.galleryGlow,
                  ),
                ),
              ),
            ),
          ),
          Positioned.fill(child: image),
        ],
      ),
    );
  }

  /// Close and Set: the gallery's only two controls, under the strip, off the picture. visionOS proportions:
  /// two 44pt glass circles with SF-style glyphs.
  Widget _actions() => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          VCircleButton(icon: CupertinoIcons.xmark, size: 44, floating: true, tooltip: 'Close', onTap: widget.onCancel),
          const SizedBox(width: 16),
          VCircleButton(
            icon: CupertinoIcons.checkmark,
            size: 44,
            floating: true,
            selected: true,
            tooltip: 'Set',
            onTap: () => widget.onConfirmTheme(_previewed),
          ),
        ],
      );

  /// The strip: the chosen picture square in the middle, the others narrow beside it, fading out gradually
  /// over the first 258 of 700 and the last 169 of 700, as the frame's two gradients do.
  Widget _thumbnails(double stripW) {
    final themes = _themes;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) => const LinearGradient(
        colors: [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)],
        stops: [0, 258 / 700, 1 - 169 / 700, 1],
      ).createShader(r),
      child: ListView.separated(
        controller: _strip,
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.symmetric(horizontal: (stripW - _thumbH) / 2),
        itemCount: themes.length,
        separatorBuilder: (_, __) => const SizedBox(width: _gap),
        itemBuilder: (_, i) {
          final t = themes[i];
          final sel = t.id == _previewed.id;
          return VPress(
            onTap: () => _select(t),
            tooltip: t.name,
            child: AnimatedContainer(
              duration: VMotion.base,
              curve: Curves.easeOutCubic,
              width: sel ? _thumbH : _thumbW,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: t.assetPath.isEmpty
                    ? SizedBox(height: _thumbH, child: ThemeCoverMedia(theme: t))
                    : Image.asset(t.assetPath, height: _thumbH, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The live wallpapers as they appear from the gallery below them. Made by Claude (2026-10-04).
class _LivePeek extends StatefulWidget {
  final double pull;
  final VoidCallback onTap;
  const _LivePeek({required this.pull, required this.onTap});

  @override
  State<_LivePeek> createState() => _LivePeekState();
}

/// An eased ramp, sampled finely enough that the gradient has no visible start line (as EdgeFade's).
const _ease = [0.0, 0.03, 0.1, 0.22, 0.38, 0.56, 0.74, 0.88, 0.96, 1.0];

class _LivePeekState extends State<_LivePeek> with SingleTickerProviderStateMixin {
  // slow enough that it never competes with the gallery: a card takes 12 seconds to pass
  late final AnimationController _drift = AnimationController(
    vsync: this,
    duration: Duration(seconds: 12 * WallpaperCatalog.premiumThemes.length.clamp(2, 60)),
  )..repeat();

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = WallpaperCatalog.premiumThemes;
    if (live.isEmpty) return const SizedBox.shrink();
    // The same card as the free row below, so it reads as one more shelf of the same thing.
    const w = 68.0, gap = 10.0, full = 116.0, rest = 60.0;
    final span = live.length * (w + gap);
    final p = widget.pull;
    final soft = 3.2 * (1 - p);
    // Only the cards in view are built, and the softness is one blur over the strip, not one per card
    // (Claude 2026-10-18: 236 blurred cards redrawn every frame held the gallery near 40 fps).
    Widget cards(double offset, double width) {
      final first = (offset / (w + gap)).floor();
      final n = (width / (w + gap)).ceil() + 2;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          for (var k = first; k < first + n; k++)
            Positioned(
              left: k * (w + gap) - offset,
              bottom: 0,
              width: w,
              height: full,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(7),
                child: Image.asset(live[k % live.length].assetPath, width: w, height: full, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
              ),
            ),
        ],
      );
    }
    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        // at rest only the foot of each card shows; pulling up raises the whole card
        height: rest + (full - rest) * p,
        // The shelf dissolves the way the preview's glow does: eased ramps with no line where they begin, long at the
        // top (it recedes upward) and a fifth of the width at each side, so no card is ever cut square.
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            // Rises out of nothing over the top half, holds, and melts away again over the bottom quarter, so the
            // shelf has no edge anywhere: the same falloff as the preview's glow.
            colors: [
              for (final e in _ease) Color.fromRGBO(255, 255, 255, p + (1 - p) * e),
              for (final e in _ease.reversed) Color.fromRGBO(255, 255, 255, 0.15 + 0.85 * e),
            ],
            stops: [
              for (var i = 0; i < _ease.length; i++) 0.5 * i / (_ease.length - 1),
              for (var i = 0; i < _ease.length; i++) 0.72 + 0.28 * i / (_ease.length - 1),
            ],
          ).createShader(r),
          child: EdgeFadeHorizontal(
            fade: 0,
            child: ClipRect(
              child: RepaintBoundary(
                child: ImageFiltered(
                  enabled: soft > 0.05,
                  imageFilter: ImageFilter.blur(sigmaX: soft, sigmaY: soft, tileMode: TileMode.decal),
                  child: LayoutBuilder(
                    builder: (_, box) => AnimatedBuilder(
                      animation: _drift,
                      builder: (_, __) => cards(_drift.value * span, box.maxWidth),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal edge fade for thumbnail strips.
class EdgeFadeHorizontal extends StatelessWidget {
  final Widget child;

  /// A fixed ramp in pixels; 0 lets the ramp follow the width (a fifth of it at each side).
  final double fade;
  const EdgeFadeHorizontal({super.key, required this.child, this.fade = 0});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) {
        final w = r.width <= 0 ? 1.0 : r.width;
        final f = (fade > 0 ? fade / w : 0.2).clamp(0.0, 0.3);
        final n = _ease.length - 1;
        return LinearGradient(
          colors: [
            for (final e in _ease) Color.fromRGBO(255, 255, 255, e),
            for (final e in _ease.reversed) Color.fromRGBO(255, 255, 255, e),
          ],
          stops: [
            for (var i = 0; i <= n; i++) f * i / n,
            for (var i = n; i >= 0; i--) 1 - f * i / n,
          ],
        ).createShader(r);
      },
      child: child,
    );
  }
}

/// The theme's name as a film's title card: light, open lettering that resolves out of a soft blur and
/// settle into place, then hold. Each new name replaces the last the same way. Made by Claude (session 8510).
class _CinemaTitle extends StatelessWidget {
  final String name;

  /// 0 at rest; rises as the gallery is pulled up toward the live wallpapers, and the title recedes with it.
  final double dim;
  const _CinemaTitle({required this.name, this.dim = 0});

  @override
  Widget build(BuildContext context) {
    final clean = name.replaceAll(RegExp(r'\s*4K$'), '').trim();
    return Opacity(
      opacity: 1 - 0.7 * dim,
      child: SizedBox(
        height: 34,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 900),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          layoutBuilder: (cur, prev) => Stack(alignment: Alignment.center, children: [...prev, if (cur != null) cur]),
          transitionBuilder: (child, a) => AnimatedBuilder(
            animation: a,
            child: child,
            builder: (_, c) {
              final t = a.value;
              return Opacity(
                opacity: t,
                child: ImageFiltered(
                  imageFilter: ImageFilter.blur(sigmaX: 6 * (1 - t), sigmaY: 6 * (1 - t), tileMode: TileMode.decal),
                  child: Transform.translate(offset: Offset(0, 6 * (1 - t)), child: c),
                ),
              );
            },
          ),
          child: TweenAnimationBuilder<double>(
            key: ValueKey(clean),
            tween: Tween(begin: 4.0, end: 1.2),
            duration: const Duration(milliseconds: 1400),
            curve: Curves.easeOutCubic,
            builder: (_, spacing, __) => FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
              clean,
              maxLines: 1,
              softWrap: false,
              textAlign: TextAlign.center,
              style: VType.title(color: Colors.white).copyWith(
                fontSize: 26,
                height: 1.2,
                fontWeight: FontWeight.w300,
                letterSpacing: spacing,
                shadows: const [
                  Shadow(color: Color(0xB3000000), blurRadius: 18),
                  Shadow(color: Color(0x40FFFFFF), blurRadius: 24),
                ],
              ),
            ),
            ),
          ),
        ),
      ),
    );
  }
}
