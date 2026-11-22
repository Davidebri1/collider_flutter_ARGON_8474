import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;
import 'live_frames.dart';

/// Hardware-composited native HTML `<video>` stage for Web.
///
/// Plays at 100% native resolution and native frame cadence directly inside Chromium's
/// GPU video compositor (zero canvas 2D readback, zero WASM `createImageFromTextureSource` copies).
/// Supports immediate hardware pause, compositor-level blur-on-pause, and seamless resume.
class NativeVideoSurface extends StatefulWidget {
  final String url;
  final bool playing;
  final bool blurred;
  final BoxFit fit;

  const NativeVideoSurface({
    super.key,
    required this.url,
    required this.playing,
    required this.blurred,
    this.fit = BoxFit.cover,
  });

  @override
  State<NativeVideoSurface> createState() => _NativeVideoSurfaceState();
}

class _NativeVideoSurfaceState extends State<NativeVideoSurface> {
  static int _seq = 0;
  late final String _viewType;
  late final web.HTMLVideoElement _video;
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    LiveFrames.ensureLifecycleHooks();
    _viewType = 'collider-native-video-${_seq++}';
    _video = web.document.createElement('video') as web.HTMLVideoElement;
    _video.setAttribute('muted', '');
    _video.setAttribute('playsinline', '');
    if (widget.playing) _video.setAttribute('autoplay', '');
    _video
      ..muted = true
      ..defaultMuted = true
      ..autoplay = widget.playing
      ..loop = true
      ..playsInline = true
      ..crossOrigin = 'anonymous'
      ..preload = 'auto'
      ..src = widget.url;
    _applyStyle();

    void onReady(web.Event _) {
      if (!mounted) return;
      _ready = true;
      _syncPlayback();
      if (mounted) setState(() {});
    }

    _video.addEventListener('loadeddata', onReady.toJS);
    _video.addEventListener('canplay', onReady.toJS);

    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int _) {
      Future.delayed(const Duration(milliseconds: 80), () {
        if (mounted && widget.playing) {
          _syncPlayback();
        }
      });
      return _video;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncPlayback();
    });
  }

  String get _cssFit => switch (widget.fit) {
        BoxFit.contain => 'contain',
        BoxFit.fill => 'fill',
        _ => 'cover',
      };

  void _applyStyle() {
    final s = _video.style;
    s.width = '100%';
    s.height = '100%';
    s.setProperty('object-fit', _cssFit);
    s.display = 'block';
    s.backgroundColor = 'transparent';
    s.pointerEvents = 'none';
    s.opacity = _ready ? '1' : '0';
    s.filter = widget.blurred ? 'blur(22px) brightness(0.76)' : 'none';
    s.transform = widget.blurred ? 'scale(1.06)' : 'scale(1.0)';
    s.transition = 'opacity 180ms ease-out, filter 220ms ease-out, transform 220ms ease-out';
  }

  void _syncPlayback() {
    _applyStyle();
    if (widget.playing) {
      _video.play().toDart.catchError((_) => null);
    } else {
      _video.pause();
    }
  }

  @override
  void didUpdateWidget(covariant NativeVideoSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.url != widget.url) {
      _ready = false;
      _video.src = widget.url;
      _video.load();
    }
    if (oldWidget.playing != widget.playing ||
        oldWidget.blurred != widget.blurred ||
        oldWidget.fit != widget.fit ||
        oldWidget.url != widget.url) {
      _syncPlayback();
    }
  }

  @override
  void dispose() {
    _video.pause();
    _video.removeAttribute('src');
    _video.load();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: HtmlElementView(viewType: _viewType),
      );
}
