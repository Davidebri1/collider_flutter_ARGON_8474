import 'dart:math' as math;
import 'dart:ui' show ImageFilter;
import 'package:material_ui/material_ui.dart';
import '../../../models/theme_def.dart';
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
  final ValueChanged<WallpaperTheme> onLivePreview;
  final ValueChanged<WallpaperTheme> onConfirmTheme;
  final VoidCallback onCancel;
  final VoidCallback onUpgradeTier;

  const WindowlessThemeScroller({
    super.key,
    required this.currentTheme,
    required this.onLivePreview,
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

  /// How far the gallery has been pulled up toward the live wallpapers: 0 at rest, 1 in focus.
  double _pull = 0;

  // Deviation D3: a thumbnail is 56 tall, not 86 x k (39 on a phone): a finger has to hit it.
  static const _thumbH = 56.0;
  static const _thumbW = _thumbH * 50 / 86;
  static const _gap = 6.0;

  static const _shadow = [Shadow(color: Color(0x99000000), blurRadius: 16)];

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
    _previewed = widget.currentTheme;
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
    _strip.dispose();
    super.dispose();
  }

  void _select(WallpaperTheme t) {
    if (t.id == _previewed.id) return;
    setState(() => _previewed = t);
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
    final isMobile = size.width < 768;
    return LayoutBuilder(
      builder: (context, box) {
        final availW = box.maxWidth - (isMobile ? 68.0 : 96.0);
        final maxPicH = (box.maxHeight - 108 - _thumbH - 28).clamp(150.0, 480.0);
        final s = math.min(availW, math.min(size.height * 725 / 1080, maxPicH)).clamp(150.0, isMobile ? 276.0 : 480.0).toDouble();
        final k = s / 731;
        final pictureH = s * 725 / 731;
        final stripW = math.min(availW, math.max(220.0, 700 * k));

        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onVerticalDragUpdate: (d) => setState(() => _pull = (_pull - d.delta.dy / 150).clamp(0.0, 1.0)),
          onVerticalDragEnd: (d) {
            final go = (d.primaryVelocity ?? 0) < -300 || _pull > 0.55;
            setState(() => _pull = 0);
            if (go) widget.onUpgradeTier();
          },
          child: Padding(
            padding: EdgeInsets.fromLTRB(isMobile ? 56 : 0, 4, isMobile ? 10 : 0, 4),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(width: s, child: _LivePeek(pull: _pull, onTap: widget.onUpgradeTier)),
                  SizedBox(height: math.max(8.0, 14 * k)),
                  SizedBox(width: s, height: pictureH, child: _picture(k)),
                  const SizedBox(height: 10),
                  _footerControls(s),
                  const SizedBox(height: 10),
                  SizedBox(width: stripW, height: _thumbH, child: _thumbnails(stripW)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Unobstructed preview card: zero buttons, checkboxes, play/volume icons, or text overlays on the artwork (R30, R33, R63).
  Widget _picture(double k) {
    final radius = math.max(25 * k, 14.0);
    final image = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AnimatedSwitcher(
        duration: VMotion.base,
        child: SizedBox.expand(
          key: ValueKey(_previewed.assetPath),
          child: ThemePosterImage(theme: _previewed, filterQuality: FilterQuality.medium),
        ),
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

  Widget _footerControls(double maxW) {
    final isCurrent = widget.currentTheme.id == _previewed.id;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: math.max(maxW, 256)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              _previewed.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: VType.callout(color: Colors.white, weight: FontWeight.w700).copyWith(fontSize: 13.5, shadows: _shadow),
            ),
          ),
          const SizedBox(width: 10),
          VPress(
            onTap: () => widget.onConfirmTheme(_previewed),
            child: Container(
              height: 30,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: isCurrent ? VColors.glassElevated : VColors.accentBlue,
                borderRadius: BorderRadius.circular(VRadius.full),
                border: Border.all(color: const Color(0x52FFFFFF), width: 0.7),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(isCurrent ? Icons.check_rounded : Icons.wallpaper_rounded, size: 13, color: Colors.white),
                  const SizedBox(width: 5),
                  Text(
                    isCurrent ? 'Active' : 'Set Wallpaper',
                    style: VType.caption(color: Colors.white, weight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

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
                child: Image.asset(t.assetPath, height: _thumbH, fit: BoxFit.cover, filterQuality: FilterQuality.medium),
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
    final soft = 1.7 * (1 - p);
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
        child: ShaderMask(
          blendMode: BlendMode.dstIn,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.fromRGBO(255, 255, 255, p), Colors.white],
            stops: const [0, 0.8],
          ).createShader(r),
          child: EdgeFadeHorizontal(
            fade: 28,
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
  final double fade;
  const EdgeFadeHorizontal({super.key, required this.child, this.fade = 16});

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (r) {
        final f = (fade / (r.width <= 0 ? 1 : r.width)).clamp(0.0, 0.3);
        return LinearGradient(
          colors: const [Color(0x00FFFFFF), Colors.white, Colors.white, Color(0x00FFFFFF)],
          stops: [0, f, 1 - f, 1],
        ).createShader(r);
      },
      child: child,
    );
  }
}
