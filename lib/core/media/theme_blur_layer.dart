import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app's single blur switch.
///
/// Blur is a live [ImageFiltered] sitting in the widget tree: switching it off drops
/// the layer in the same frame, and switching it on brings it back. Nothing is
/// pre-rendered, decoded ahead of time, or kept in an asset cache, so an off switch
/// costs no GPU, no memory, and no asset quality.
class MediaBlur {
  MediaBlur._();

  static final ValueNotifier<bool> enabled = ValueNotifier<bool>(true);
  static const String _prefsKey = 'media_blur_v1';
  static bool _loaded = false;

  /// Reads the saved switch once at startup.
  static Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_prefsKey) ?? true;
    } catch (e) { debugPrint('<swallowed error> ' + e.toString()); }
  }

  static Future<void> set(bool on) async {
    enabled.value = on;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefsKey, on);
    } catch (e) { debugPrint('<swallowed error> ' + e.toString()); }
  }

  /// [child] under a blur of [sigma] while the switch is on, plain while it is off.
  /// [scrim] is painted over the result and is never itself blurred. A layer that
  /// only makes sense blurred (an extension fill, say) passes [off] instead of [child].
  static Widget apply({
    required double sigma,
    required Widget child,
    ui.TileMode mode = ui.TileMode.clamp,
    Color? scrim,
    double opacity = 1.0,
    Widget? off,
  }) {
    Widget body = ValueListenableBuilder<bool>(
      valueListenable: enabled,
      builder: (_, on, __) => on
          ? ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: mode),
              child: child,
            )
          : (off ?? child),
    );
    if (scrim != null) {
      body = Stack(fit: StackFit.expand, children: [body, ColoredBox(color: scrim)]);
    }
    if (opacity != 1.0) body = Opacity(opacity: opacity, child: body);
    return body;
  }
}
