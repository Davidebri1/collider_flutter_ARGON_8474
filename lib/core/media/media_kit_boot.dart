// media_kit's own boot. media_kit needs its native video libraries in place before the first
// Player exists, and the app's entry point belongs to another owner, so the one-time guard
// lives here, beside the player that needs it.
import 'package:media_kit/media_kit.dart';

class MediaKitBoot {
  MediaKitBoot._();

  static bool _initialized = false;

  /// Prepares media_kit once. Safe to call from anywhere, as often as needed.
  static void ensureInitialized() {
    if (_initialized) return;
    MediaKit.ensureInitialized();
    _initialized = true;
  }
}
