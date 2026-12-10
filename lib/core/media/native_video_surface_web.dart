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
///
/// The browser owns the element and takes playback away on its own: it pauses a media
/// element when the tab is hidden, it resets an element that was moved in the document, and
/// it refuses the first autoplay when the page has not had a gesture yet. Flutter never
/// re-asserts playback for a raw `<video>`, so this surface does it: every event that means
/// "not playing right now" asks for playback again, and the page's own visibility, focus and
/// first-gesture events do the same. Without that the clip plays once and then stops for the
/// rest of the session.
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
  bool _gone = false;

  // The same JS function objects, so every listener can be taken off again.
  late final JSFunction _onVisibilityJs = _onVisibility.toJS;
  late final JSFunction _onWindowJs = _onWindow.toJS;
  late final JSFunction _onGestureJs = _onGesture.toJS;
  late final JSFunction _onMediaJs = _onMedia.toJS;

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
    // The browser paused or reset the element. Each of these means "not
    // playing right now", so playback is asked for again.
    _video.addEventListener('emptied', _onMediaJs);
    _video.addEventListener('abort', _onMediaJs);
    _video.addEventListener('pause', _onMediaJs);
    _video.addEventListener('stalled', _onMediaJs);
    _video.addEventListener('waiting', _onMediaJs);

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

    // The page's own state: a tab that comes back, a window that regains
    // focus, and the first touch (autoplay may have been refused before it).
    web.document.addEventListener('visibilitychange', _onVisibilityJs);
    web.window.addEventListener('focus', _onWindowJs);
    web.window.addEventListener('pageshow', _onWindowJs);
    web.window.addEventListener('pointerdown', _onGestureJs, true.toJS);
    web.window.addEventListener('touchstart', _onGestureJs, true.toJS);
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
    if (_gone) return;
    _applyStyle();
    if (widget.playing) {
      if (_video.paused) _video.play().toDart.catchError((_) => null);
    } else {
      _video.pause();
    }
  }

  /// The browser paused or reset the element. A clip held on purpose stays
  /// held, and a hidden tab resumes when it comes back.
  void _onMedia(web.Event _) {
    if (_gone || !widget.playing) return;
    if (web.document.hidden) return;
    _syncPlayback();
  }

  /// The tab came back.
  void _onVisibility(web.Event _) {
    if (web.document.hidden) return;
    _syncPlayback();
  }

  /// The window came back.
  void _onWindow(web.Event _) => _syncPlayback();

  /// The first touch: autoplay may have been refused before it.
  void _onGesture(web.Event _) => _syncPlayback();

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
    _gone = true;
    web.document.removeEventListener('visibilitychange', _onVisibilityJs);
    web.window.removeEventListener('focus', _onWindowJs);
    web.window.removeEventListener('pageshow', _onWindowJs);
    web.window.removeEventListener('pointerdown', _onGestureJs, true.toJS);
    web.window.removeEventListener('touchstart', _onGestureJs, true.toJS);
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
