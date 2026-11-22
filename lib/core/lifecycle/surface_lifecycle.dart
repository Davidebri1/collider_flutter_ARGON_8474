/// The single authority for "what is the screen doing right now".
///
/// Overlays (Settings, Apps, History, Upgrade, message zoom, the options menu)
/// are seconds of attention. They never write to [active]: the work underneath
/// keeps its state and its timers. Only durable work surfaces own the screen.
library;

import 'package:flutter/foundation.dart';

class SurfaceLifecycle {
  SurfaceLifecycle._();

  /// `null` means the resting conversation owns the screen. Otherwise one of
  /// smartgen, market, files, documents, themes, premium, consensus, browser,
  /// split.
  static final ValueNotifier<String?> active = ValueNotifier<String?>(null);

  /// True when the wallpaper/video layer must be frozen: a work surface owns
  /// the screen, or a blurring overlay has covered it. Kept separate from
  /// [active] so a brief Apps pane does not stop the other surfaces' timers.
  static final ValueNotifier<bool> mediaPaused = ValueNotifier<bool>(false);

  /// True while a temporary modal/overlay (`settings`, `apps`, `upgrade`, `history`, etc.)
  /// covers the active surface, so video playback underneath pauses and blurs immediately.
  static final ValueNotifier<bool> overlayCovering = ValueNotifier<bool>(false);

  /// True while the app window / Flutter engine lifecycle is active and resumed.
  static final ValueNotifier<bool> appFocused = ValueNotifier<bool>(true);

  static void setActive(String? id) {
    if (active.value == id) return;
    active.value = id;
  }

  static void setMediaPaused(bool paused) {
    if (mediaPaused.value == paused) return;
    mediaPaused.value = paused;
  }

  static void setOverlayCovering(bool covering) {
    if (overlayCovering.value == covering) return;
    overlayCovering.value = covering;
  }

  static void setAppFocused(bool focused) {
    if (appFocused.value == focused) return;
    appFocused.value = focused;
  }
}
