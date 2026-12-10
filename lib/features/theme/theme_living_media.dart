import 'dart:ui' as ui show Image;
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import '../../models/theme_def.dart';
import '../../core/media/asset_urls.dart';
import '../../core/media/live_frames.dart';
import '../../core/media/native_video_surface.dart';
import '../../core/media/theme_blur_layer.dart';
import '../../core/lifecycle/surface_lifecycle.dart';
import '../../core/ui/failure_bus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

/// Renders a decoded [ui.Image] at native sharpness: fits completely without cropping when
/// aspect ratios diverge, seamlessly blending into an optical atmospheric extension fill so the
/// viewport is 100% filled with zero stretching and zero loss of composition.
class _NativeStageFrame extends StatelessWidget {
  final ui.Image image;
  final BoxFit fit;
  final FilterQuality filterQuality;
  final bool adaptiveStageFit;

  const _NativeStageFrame({
    required this.image,
    required this.fit,
    required this.filterQuality,
    this.adaptiveStageFit = false,
  });

  @override
  Widget build(BuildContext context) {
    if (!adaptiveStageFit || fit != BoxFit.contain) {
      return RawImage(
        image: image,
        fit: fit,
        width: double.infinity,
        height: double.infinity,
        filterQuality: filterQuality,
      );
    }
    return LayoutBuilder(
      builder: (context, box) {
        final vw = box.maxWidth;
        final vh = box.maxHeight;
        final iw = image.width.toDouble();
        final ih = image.height.toDouble();
        if (vw <= 0 || vh <= 0 || iw <= 0 || ih <= 0) {
          return RawImage(
            image: image,
            fit: BoxFit.contain,
            width: double.infinity,
            height: double.infinity,
            filterQuality: filterQuality,
          );
        }
        final vAspect = vw / vh;
        final iAspect = iw / ih;
        // Always show 100% of the artwork. A blurred extension of the same frame
        // fills whatever the contain fit leaves over; nothing is ever cropped.
        final horizontalBars = vAspect > iAspect;
        return Stack(
          fit: StackFit.expand,
          children: [
            // Blurred extension fill: it sits behind the sharp contain layer and is
            // masked out under the artwork, so nothing of the picture is ever cropped.
            // fill (not cover) because the layer is blurred past recognising a stretch.
            MediaBlur.apply(
              sigma: 28,
              off: const SizedBox.shrink(),
              child: RawImage(
                image: image,
                fit: BoxFit.fill,
                width: double.infinity,
                height: double.infinity,
                filterQuality: FilterQuality.medium,
              ),
            ),
            ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => LinearGradient(
                begin: horizontalBars ? Alignment.centerLeft : Alignment.topCenter,
                end: horizontalBars ? Alignment.centerRight : Alignment.bottomCenter,
                colors: const [
                  Color(0x00FFFFFF),
                  Color(0xFFFFFFFF),
                  Color(0xFFFFFFFF),
                  Color(0x00FFFFFF),
                ],
                stops: const [0.0, 0.06, 0.94, 1.0],
              ).createShader(rect),
              child: RawImage(
                image: image,
                fit: BoxFit.contain,
                width: double.infinity,
                height: double.infinity,
                filterQuality: FilterQuality.high,
              ),
            ),
          ],
        );
      },
    );
  }
}

/// The theme's still, drawn straight from its own picture.
///
/// A wallpaper that is a picture paints here. A wallpaper that is a clip has no picture of its
/// own; [ThemeClip] holds the clip itself, paused, in that case. The provider resolves once
/// through Flutter's own image cache: nothing is decoded ahead of time, kept in an app-side store,
/// or blurred on the way in.
class ThemePicture extends StatefulWidget {
  final WallpaperTheme theme;
  final BoxFit fit;
  final FilterQuality filterQuality;
  final Widget? placeholder;
  final bool adaptiveStageFit;

  const ThemePicture({
    super.key,
    required this.theme,
    this.fit = BoxFit.contain,
    this.filterQuality = FilterQuality.high,
    this.placeholder,
    this.adaptiveStageFit = false,
  });

  @override
  State<ThemePicture> createState() => _ThemePictureState();
}

class _ThemePictureState extends State<ThemePicture> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  ui.Image? _image;
  String? _resolvedPath;

  ImageProvider? get _provider {
    final path = widget.theme.assetPath;
    if (path.isEmpty) return null;
    if (path.startsWith('http://') || path.startsWith('https://')) return NetworkImage(path);
    if (path.startsWith('assets/')) return AssetImage(path);
    return null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant ThemePicture old) {
    super.didUpdateWidget(old);
    if (old.theme.assetPath != widget.theme.assetPath) _resolve();
  }

  void _resolve() {
    final path = widget.theme.assetPath;
    if (path == _resolvedPath) return;
    _resolvedPath = path;
    _drop();
    final provider = _provider;
    if (provider == null) return;
    final stream = provider.resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener(
      (info, _) {
        if (!mounted || _stream != stream) return;
        setState(() => _image = info.image);
      },
      onError: (_, __) {
        if (!mounted || _stream != stream) return;
        setState(() => _image = null);
      },
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _drop() {
    final stream = _stream;
    final listener = _listener;
    _stream = null;
    _listener = null;
    if (stream != null && listener != null) stream.removeListener(listener);
  }

  @override
  void dispose() {
    _drop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final image = _image;
    if (image == null) return widget.placeholder ?? const ColoredBox(color: Color(0xFF0B0D13));
    return _NativeStageFrame(
      image: image,
      fit: widget.fit,
      filterQuality: widget.filterQuality,
      adaptiveStageFit: widget.adaptiveStageFit,
    );
  }
}

class PremiumAmbient {
  PremiumAmbient._();

  static final ValueNotifier<bool> playing = ValueNotifier(true);
}

/// Full-bleed wallpaper stage.
///
/// The theme's still fills it — `contain`, with a blurred extension of the same frame
/// behind it — and a video only runs here when [preferVideo] asks for one. The web build
/// plays live wallpapers from the Premium cover flow, so the resting screen never decodes
/// a video it is not showing.
class ThemeLivingBackdrop extends StatefulWidget {
  final WallpaperTheme theme;
  final bool preferVideo;

  const ThemeLivingBackdrop({
    super.key,
    required this.theme,
    this.preferVideo = true,
  });

  @override
  State<ThemeLivingBackdrop> createState() => _ThemeLivingBackdropState();
}

/// The address a bundled or remote clip is played from. A bundled clip is played from the
/// file that is in the build: on the web that is the build's own assets folder in front of
/// the key, everywhere else the key itself.
String themeMediaUrl(String path) => bundledMediaUrl(path, web: kIsWeb);

class _ThemeLivingBackdropState extends State<ThemeLivingBackdrop> {
  static final Map<String, VideoPlayerController> _videoPool = {};
  static const int _maxVideoPool = 2;

  VideoPlayerController? _controller;
  LiveFrames? _frames;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _boot();
    SurfaceLifecycle.mediaPaused.addListener(_follow);
    SurfaceLifecycle.overlayCovering.addListener(_follow);
    SurfaceLifecycle.appFocused.addListener(_follow);
    LiveFrames.windowFocused.addListener(_follow);
  }

  @override
  void didUpdateWidget(covariant ThemeLivingBackdrop old) {
    super.didUpdateWidget(old);
    if (old.theme.id != widget.theme.id ||
        old.theme.videoPath != widget.theme.videoPath ||
        old.preferVideo != widget.preferVideo) {
      _detachCurrent();
      _boot();
    }
  }

  void _detachCurrent() {
    _controller?.pause();
    _controller = null;
    _frames?.release();
    _frames = null;
    _ready = false;
  }

  /// A temporary menu does not interrupt the environment: only a durable work
  /// surface (which takes the screen) or a lost window focus stops the
  /// wallpaper. A small overlay over the home leaves it playing underneath.
  bool get _isPausedOrUnfocused =>
      SurfaceLifecycle.mediaPaused.value ||
      !SurfaceLifecycle.appFocused.value ||
      !LiveFrames.windowFocused.value;

  /// One wallpaper, one pause switch. Focus loss, overlay, or surface switch freezes
  /// and blurs in the same frame, then resumes and unblurs cleanly on returned focus.
  void _follow() {
    if (mounted) {
      // A focus notification can arrive while the tree is still building. A
      // setState then is illegal, so the rebuild waits for the next frame.
      if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.persistentCallbacks) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
      } else {
        setState(() {});
      }
    }
    final running = !_isPausedOrUnfocused;
    final f = _frames;
    if (f != null) running ? f.play() : f.pause();
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (running) {
      if (!c.value.isPlaying) c.play();
    } else if (c.value.isPlaying) {
      c.pause();
    }
  }

  Future<void> _boot() async {
    final path = widget.theme.videoPath;
    if (!widget.preferVideo || path == null || path.isEmpty) {
      if (mounted) setState(() => _ready = false);
      return;
    }
    if (kIsWeb) {
      _frames = LiveFrames(themeMediaUrl(path));
      _follow();
      if (mounted) setState(() => _ready = true);
      return;
    }
    try {
      final existing = _videoPool.remove(path);
      if (existing != null && existing.value.isInitialized) {
        _videoPool[path] = existing;
        _controller = existing;
        _ready = true;
        _follow();
        if (mounted) setState(() {});
        return;
      }
      if (_videoPool.length >= _maxVideoPool) {
        final oldestKey = _videoPool.keys.first;
        _videoPool.remove(oldestKey)?.dispose();
      }
      final c = path.startsWith('http') ? VideoPlayerController.networkUrl(Uri.parse(path)) : VideoPlayerController.asset(path);
      _controller = c;
      await c.initialize();
      await c.setLooping(true);
      await c.setVolume(0);
      _videoPool[path] = c;
      _follow();
      if (mounted && _controller == c) setState(() => _ready = true);
    } catch (e) {
      debugPrint('ThemeLivingBackdrop video did not start: $e');
      _controller = null;
    }
  }

  @override
  void dispose() {
    SurfaceLifecycle.mediaPaused.removeListener(_follow);
    SurfaceLifecycle.overlayCovering.removeListener(_follow);
    SurfaceLifecycle.appFocused.removeListener(_follow);
    LiveFrames.windowFocused.removeListener(_follow);
    _controller?.pause();
    _frames?.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final f = _frames;
    final Widget stage;
    if (kIsWeb && f != null) {
      stage = Stack(
        fit: StackFit.expand,
        children: [
          ThemePicture(
            theme: widget.theme,
            filterQuality: FilterQuality.high,
            adaptiveStageFit: true,
          ),
          ValueListenableBuilder<ui.Image?>(
            valueListenable: f.frame,
            builder: (_, img, __) {
              if (img == null) return const SizedBox.shrink();
              return _NativeStageFrame(
                image: img,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.high,
                adaptiveStageFit: true,
              );
            },
          ),
        ],
      );
    } else {
      final c = _controller;
      stage = Stack(
        fit: StackFit.expand,
        children: [
          ThemePicture(
            theme: widget.theme,
            filterQuality: FilterQuality.high,
            adaptiveStageFit: true,
          ),
          if (_ready && c != null && c.value.isInitialized && !c.value.hasError)
            FittedBox(
              fit: BoxFit.contain,
              clipBehavior: Clip.hardEdge,
              child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
            ),
        ],
      );
    }
    // Pause and blur are separate events. The wallpaper is never pre-blurred:
    // blurring the frame here and blurring the backdrop again above it is the
    // glass-on-glass look, and the extra dim is the cinematic one. The frame
    // stays sharp and a durable work surface puts a real backdrop blur over
    // it. Returning home resumes the wallpaper and the backdrop goes with it.
    return stage;
  }
}
/// A wallpaper that is a clip, as it stands when it is not playing.
///
/// The clip is the clip: the video itself, held paused on its own first frame. Nothing is copied
/// out of it, nothing is made beside it, and nothing has to be kept in step with it. On the web
/// that is the browser's own <video>; everywhere else it is the player's own texture.
class ThemeClip extends StatefulWidget {
  final WallpaperTheme theme;
  final BoxFit fit;
  final Widget? placeholder;

  const ThemeClip({super.key, required this.theme, this.fit = BoxFit.contain, this.placeholder});

  @override
  State<ThemeClip> createState() => _ThemeClipState();
}

class _ThemeClipState extends State<ThemeClip> {
  VideoPlayerController? _c;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void didUpdateWidget(covariant ThemeClip old) {
    super.didUpdateWidget(old);
    if (old.theme.videoPath != widget.theme.videoPath) {
      _c?.dispose();
      _c = null;
      _ready = false;
      _boot();
    }
  }

  void _boot() {
    final path = widget.theme.videoPath;
    if (kIsWeb || path == null || path.isEmpty) return;
    final url = themeMediaUrl(path);
    final c = url.startsWith('http')
        ? VideoPlayerController.networkUrl(Uri.parse(url))
        : VideoPlayerController.asset(url);
    _c = c;
    c.initialize().then((_) async {
      await c.setVolume(0);
      if (!mounted || _c != c) {
        c.dispose();
        return;
      }
      setState(() => _ready = true);
    }).catchError((Object e) {
      debugPrint('ThemeClip: $e');
      if (mounted && _c == c) {
        setState(() {
          _c = null;
          _ready = false;
        });
      }
      // The clip could not be opened. The picture stands in for it; the player is let go
      // of quietly, because a failed clip is not a reason to fail the screen.
      try {
        c.dispose().catchError((Object _) {});
      } catch (e) {
        // The picture stands in for the clip, so a failed release is a
        // degradation, not a broken screen.
        FailureBus.instance.report(
          id: 'theme.clip.release',
          title: 'A media clip could not be released',
          detail: shortFailureDetail(e),
          source: 'Theme',
          severity: FailureSeverity.warning,
        );
      }
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final path = widget.theme.videoPath;
    if (path == null || path.isEmpty) return _standingIn();
    if (kIsWeb) {
      return NativeVideoSurface(url: themeMediaUrl(path), playing: false, blurred: false, fit: widget.fit);
    }
    final c = _c;
    if (!_ready || c == null || !c.value.isInitialized || c.value.hasError) return _standingIn();
    return FittedBox(
      fit: widget.fit,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
    );
  }

  /// What a clip looks like before it is playing, and where it cannot be played at all: its own
  /// picture when it has one, its own name on the field when it does not. Never a black tile.
  Widget _standingIn() {
    final p = widget.placeholder;
    if (p != null) return p;
    if (widget.theme.assetPath.isNotEmpty) {
      return ThemePicture(theme: widget.theme, fit: widget.fit, filterQuality: FilterQuality.medium);
    }
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1B2130), Color(0xFF0B0D13)],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Text(
            widget.theme.name,
            textAlign: TextAlign.center,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 11, height: 1.25),
          ),
        ),
      ),
    );
  }
}
