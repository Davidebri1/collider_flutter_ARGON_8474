import 'dart:ui' as ui show Image;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';
import '../../models/theme_def.dart';
import '../../core/media/live_frames.dart';
import '../../core/media/theme_blur_layer.dart';
import '../../core/lifecycle/surface_lifecycle.dart';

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
/// A video theme is drawn from the still that ingest pulled out of the video's first
/// frame (tools/ingest_theme_stills.py), so what paints here is the exact frame the
/// video opens on. The provider resolves once through Flutter's own image cache:
/// nothing is decoded ahead of time, kept in an app-side store, or blurred on the way in.
class ThemePosterImage extends StatefulWidget {
  final WallpaperTheme theme;
  final BoxFit fit;
  final FilterQuality filterQuality;
  final Widget? placeholder;
  final bool adaptiveStageFit;

  const ThemePosterImage({
    super.key,
    required this.theme,
    this.fit = BoxFit.contain,
    this.filterQuality = FilterQuality.high,
    this.placeholder,
    this.adaptiveStageFit = false,
  });

  @override
  State<ThemePosterImage> createState() => _ThemePosterImageState();
}

class _ThemePosterImageState extends State<ThemePosterImage> {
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
  void didUpdateWidget(covariant ThemePosterImage old) {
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

String themeMediaUrl(String path) => path.startsWith('http') ? path : 'assets/$path';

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

  bool get _isPausedOrUnfocused =>
      SurfaceLifecycle.mediaPaused.value ||
      SurfaceLifecycle.overlayCovering.value ||
      !SurfaceLifecycle.appFocused.value ||
      !LiveFrames.windowFocused.value;

  /// One wallpaper, one pause switch. Focus loss, overlay, or surface switch freezes
  /// and blurs in the same frame, then resumes and unblurs cleanly on returned focus.
  void _follow() {
    if (mounted) setState(() {});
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
          ThemePosterImage(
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
          ThemePosterImage(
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
    // Pause and blur are one event: losing focus, opening an overlay, or switching
    // surfaces freezes the video and applies depth blur; returning resumes cleanly.
    return _isPausedOrUnfocused ? MediaBlur.apply(sigma: 24, child: stage) : stage;
  }
}