import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

import '../ui/failure_bus.dart';

/// High-efficiency, reference-counted live video frame extractor.
///
/// Native Media Fidelity & Leak-Free Architecture (Zero Throttling / Zero Tampering):
/// 1. **100% Native Resolution & Native FPS**: Always extracts frames at the video's true
///    native `videoWidth x videoHeight` (`width = 0`) and uncapped native frame cadence
///    via `requestVideoFrameCallback` (`_minFrameMs = 0`).
/// 2. **Zero Per-Frame GPU Pipeline Stalls**: Probing for BT.709 `Y=0, U=0, V=0` green-slime
///    macroblock corruption (`getImageData`) runs ONLY on the first 2 decoded frames per URL
///    and caches the safe crop ratio in [_cropCache]. Steady-state playback never calls
///    `getImageData()`.
/// 3. **Clean Texture & Pool Lifecycle**: Keeps `_maxPoolSize = 2`, disposes previous
///    `ui.Image` textures immediately upon swap, and pauses `<video>` decoders automatically
///    when the browser tab/window is hidden or unfocused.
class LiveFrames {
  static final Map<String, LiveFrames> _pool = {};
  static final Map<String, double> _cropCache = {};
  static const int _maxPoolSize = 2;
  static bool _lifecycleHooked = false;

  /// Reactive notifier tracking whether the browser window currently has active focus and visibility.
  static final ValueNotifier<bool> windowFocused = ValueNotifier<bool>(true);

  static bool get _isWindowActive {
    try {
      return !web.document.hidden;
    } catch (_) {
      return true;
    }
  }

  static void ensureLifecycleHooks() => _ensureLifecycleHooks();

  static void _syncWindowLifecycle(bool active) {
    windowFocused.value = active;
    for (final entry in _pool.values) {
      if (!active) {
        entry._stopWatching();
        entry._v?.pause();
      } else if (!entry._paused && entry._refs > 0) {
        entry._startWatching();
        entry._v?.play().toDart.catchError((_) => null);
      }
    }
  }

  static void _ensureLifecycleHooks() {
    if (_lifecycleHooked) return;
    _lifecycleHooked = true;
    windowFocused.value = _isWindowActive;

    web.document.addEventListener(
      'visibilitychange',
      ((web.Event _) {
        _syncWindowLifecycle(_isWindowActive);
      }).toJS,
    );
    web.window.addEventListener(
      'blur',
      ((web.Event _) {
        _syncWindowLifecycle(false);
      }).toJS,
    );
    web.window.addEventListener(
      'pagehide',
      ((web.Event _) {
        _syncWindowLifecycle(false);
      }).toJS,
    );
    web.window.addEventListener(
      'focus',
      ((web.Event _) {
        _syncWindowLifecycle(!web.document.hidden);
        if (!web.document.hidden) _resumeAll();
      }).toJS,
    );
    web.window.addEventListener(
      'pageshow',
      ((web.Event _) {
        _syncWindowLifecycle(!web.document.hidden);
        if (!web.document.hidden) _resumeAll();
      }).toJS,
    );
    // The first touch: a refused autoplay is granted here.
    web.window.addEventListener(
      'pointerdown',
      ((web.Event _) {
        _resumeAll();
      }).toJS,
      true.toJS,
    );
  }

  /// Asks every live frame to play again.
  ///
  /// The browser takes playback away on its own: it pauses a media element when
  /// the tab is hidden, it resets an element that was moved in the document, and
  /// it refuses the first autoplay before the page has had a gesture. A frame
  /// callback only fires while a new frame is presented, so a paused element
  /// stops the chain and the wallpaper would stay frozen for the rest of the
  /// session.
  static void _resumeAll() {
    for (final entry in _pool.values) {
      entry._resume();
    }
  }

  factory LiveFrames(String url, {int width = 0, int fps = 0, bool wantAmbient = false}) {
    _ensureLifecycleHooks();
    final existing = _pool.remove(url);
    if (existing != null) {
      _pool[url] = existing;
      existing._refs++;
      existing.width = 0;
      if (wantAmbient) {
        existing._ambientRefs++;
      }
      existing.play();
      return existing;
    }

    final unusedKeys = _pool.keys.where((k) => (_pool[k]?._refs ?? 0) <= 0).toList();
    for (final k in unusedKeys) {
      _pool.remove(k)?._destroy();
    }
    while (_pool.length >= _maxPoolSize) {
      final oldestKey = _pool.keys.first;
      _pool.remove(oldestKey)?._destroy();
    }

    final created = LiveFrames._internal(url, width: 0, fps: 0, wantAmbient: wantAmbient);
    _pool[url] = created;
    return created;
  }

  LiveFrames._internal(this.url, {this.width = 0, int fps = 0, bool wantAmbient = false})
      : _ambientRefs = wantAmbient ? 1 : 0 {
    _cleanCropRatio = _cropCache[url] ?? 1.0;
    _probedFrames = _cropCache.containsKey(url) ? 2 : 0;

    final v = web.document.createElement('video') as web.HTMLVideoElement;
    v.muted = true;
    v.defaultMuted = true;
    v.loop = true;
    v.autoplay = true;
    v.playsInline = true;
    v.setAttribute('muted', '');
    v.setAttribute('playsinline', '');
    v.crossOrigin = 'anonymous';
    v.preload = 'auto';
    final s = v.style;
    s.position = 'fixed';
    s.left = '0';
    s.top = '0';
    s.width = '2px';
    s.height = '2px';
    s.opacity = '0';
    s.pointerEvents = 'none';
    s.zIndex = '-1';
    v.src = url;
    web.document.body?.append(v);

    final canvas = web.document.createElement('canvas') as web.HTMLCanvasElement;
    _canvas = canvas;
    _ctx = canvas.getContext('2d') as web.CanvasRenderingContext2D?;

    if (_probedFrames < 2) {
      final probe = web.document.createElement('canvas') as web.HTMLCanvasElement;
      probe.width = _probeSize;
      probe.height = _probeSize;
      _probeCtx = probe.getContext('2d', {'willReadFrequently': true}.jsify())
          as web.CanvasRenderingContext2D?;
    }

    v.addEventListener(
      'loadeddata',
      ((web.Event _) {
        _grab(forceFirstFrame: true);
        if (!windowFocused.value || _paused) {
          v.pause();
        }
      }).toJS,
    );
    // The browser paused or reset the element. Each of these means "not
    // playing right now", so playback is asked for again.
    v.addEventListener('pause', ((web.Event _) { _resume(); }).toJS);
    v.addEventListener('emptied', ((web.Event _) { _resume(); }).toJS);
    v.addEventListener('abort', ((web.Event _) { _resume(); }).toJS);
    v.addEventListener('stalled', ((web.Event _) { _resume(); }).toJS);
    v.addEventListener('waiting', ((web.Event _) { _resume(); }).toJS);
    if (windowFocused.value) {
      v.play().toDart.catchError((_) => null);
    }
    _v = v;
    if (windowFocused.value) {
      _startWatching();
    }
  }

  static const int _probeSize = 64;

  final String url;
  int width;
  int _refs = 1;
  int _ambientRefs;

  final ValueNotifier<ui.Image?> frame = ValueNotifier(null);
  final ValueNotifier<ui.Image?> ambientFrame = ValueNotifier(null);
  web.HTMLVideoElement? _v;
  web.HTMLCanvasElement? _canvas;
  web.CanvasRenderingContext2D? _ctx;
  web.CanvasRenderingContext2D? _probeCtx;
  int? _watching;
  late final JSFunction _onFrameJs = _onFrame.toJS;
  bool _busy = false;
  bool _paused = false;
  double _cleanCropRatio = 1.0;
  int _probedFrames = 0;

  void _startWatching() {
    final v = _v;
    if (v == null || _watching != null || _paused || !windowFocused.value) return;
    try {
      _watching = v.requestVideoFrameCallback(_onFrameJs);
    } catch (e) { debugPrint('<swallowed error> ' + e.toString()); }
  }

  void _onFrame(JSNumber now, JSObject meta) {
    _watching = null;
    if (_v == null || _refs <= 0 || _paused || !windowFocused.value) return;
    _grab();
    if (!_paused && windowFocused.value) _startWatching();
  }

  void _stopWatching() {
    final id = _watching;
    _watching = null;
    if (id != null) {
      try {
        _v?.cancelVideoFrameCallback(id);
      } catch (e) { debugPrint('<swallowed error> ' + e.toString()); }
    }
  }

  void _probeInitialFrames(web.HTMLVideoElement v) {
    final pCtx = _probeCtx;
    if (pCtx == null || _probedFrames >= 2) return;
    _probedFrames++;
    try {
      pCtx.drawImage(v, 0, 0, _probeSize, _probeSize);
      final imgData = pCtx.getImageData(0, 0, _probeSize, _probeSize);
      final bytes = imgData.data.toDart;
      int firstBadBottomRow = _probeSize;

      for (int y = 40; y < _probeSize; y++) {
        int greenSlimePixels = 0;
        final rowOffset = y * _probeSize * 4;
        for (int x = 0; x < _probeSize; x++) {
          final i = rowOffset + (x << 2);
          final r = bytes[i];
          final g = bytes[i + 1];
          final b = bytes[i + 2];
          if (r <= 18 && b <= 18 && g >= 38 && g > (r + b) * 2) {
            greenSlimePixels++;
          }
        }
        if (greenSlimePixels >= (_probeSize >> 2)) {
          firstBadBottomRow = y;
          break;
        }
      }

      if (firstBadBottomRow < _probeSize) {
        final safeRow = (firstBadBottomRow - 3).clamp(40, _probeSize);
        final ratio = safeRow / _probeSize;
        if (ratio < _cleanCropRatio) {
          _cleanCropRatio = ratio;
        }
      }
      _cropCache[url] = _cleanCropRatio;
    } catch (e) { debugPrint('<swallowed error> ' + e.toString()); }

    if (_probedFrames >= 2) {
      _probeCtx = null;
    }
  }

  Future<void> _grab({bool forceFirstFrame = false}) async {
    final v = _v;
    final canvas = _canvas;
    final ctx = _ctx;
    if (v == null || canvas == null || ctx == null || _busy || v.readyState < 2 || v.videoWidth == 0) return;
    if (!forceFirstFrame && (_paused || !windowFocused.value) && frame.value != null) return;
    _busy = true;
    try {
      final rawW = v.videoWidth;
      final rawH = v.videoHeight;
      final targetW = math.max(2, rawW & ~1);
      final targetH = math.max(2, rawH & ~1);

      if (_probedFrames < 2) {
        _probeInitialFrames(v);
      }

      if (canvas.width != targetW || canvas.height != targetH) {
        canvas.width = targetW;
        canvas.height = targetH;
      }

      final srcH = (rawH * _cleanCropRatio).round().clamp(1, rawH);
      final srcW = (rawW * _cleanCropRatio).round().clamp(1, rawW);
      final srcX = ((rawW - srcW) >> 1);
      ctx.drawImage(
        v,
        srcX,
        0,
        srcW,
        srcH,
        0,
        0,
        targetW,
        targetH,
      );

      final img = await ui_web.createImageFromTextureSource(
        canvas,
        width: targetW,
        height: targetH,
      );
      if (_v == null) {
        img.dispose();
        return;
      }
      final old = frame.value;
      frame.value = img;
      old?.dispose();
    } catch (e) {
      // A frame that could not be drawn leaves the previous one on screen.
      FailureBus.instance.report(
        id: 'media.live_frame',
        title: 'A live frame could not be drawn',
        detail: shortFailureDetail(e),
        source: 'Live wallpaper',
        severity: FailureSeverity.warning,
      );
    } finally {
      _busy = false;
    }
  }

  void play() {
    _paused = false;
    if (windowFocused.value) {
      _startWatching();
      _v?.play().toDart.catchError((_) => null);
    }
  }

  /// Asks the element to play, whatever stopped it, and re-arms the frame
  /// callback. A frame callback only fires while a new frame is presented, so
  /// a paused element stops the chain for good unless it is asked again.
  ///
  /// A wallpaper that is held on purpose stays held, and a window that is away
  /// is left alone: the focus path brings it back.
  void _resume() {
    if (_paused || _refs <= 0) return;
    if (!windowFocused.value) return;
    final v = _v;
    if (v == null) return;
    if (v.paused) v.play().toDart.catchError((_) => null);
    _startWatching();
  }

  void pause() {
    _paused = true;
    _stopWatching();
    _v?.pause();
  }

  void release({bool wantAmbient = false}) {
    if (wantAmbient && _ambientRefs > 0) _ambientRefs--;
    if (_refs > 0) _refs--;
    if (_refs <= 0) {
      _pool.remove(url);
      _destroy();
    }
  }

  void dispose() => release();

  void _destroy() {
    _stopWatching();
    final v = _v;
    _v = null;
    _canvas = null;
    _ctx = null;
    _probeCtx = null;
    if (v != null) {
      v.pause();
      v.removeAttribute('src');
      v.load();
      v.remove();
    }
    frame.value?.dispose();
    frame.dispose();
    ambientFrame.value?.dispose();
    ambientFrame.dispose();
  }
}
