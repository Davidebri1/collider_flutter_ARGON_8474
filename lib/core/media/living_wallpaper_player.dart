// The one video player behind the app's living wallpapers. Made for the media_kit drop-in
// (2026-11-24): a wallpaper swap is a new Media on the same Player (player.open), never a
// second Player, so a 4K wallpaper can be changed without leaking a decoder the way
// video_player does on every long loop (flutter/flutter#169208).
//
// The player follows the app: it pauses while the wallpaper is hidden, blurred or covered,
// and while the app is not resumed, and it starts again by itself when any of those end.
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import 'media_kit_boot.dart';

/// The player the living wallpapers share.
///
/// One surface holds it at a time. The first [show] makes the player; every wallpaper
/// after that is opened on that same player, so changing the wallpaper leaves nothing
/// behind.
class LivingWallpaperPlayer with WidgetsBindingObserver {
  LivingWallpaperPlayer._();
  static final LivingWallpaperPlayer instance = LivingWallpaperPlayer._();

  Player? _player;
  VideoController? _controller;

  /// The wallpaper the player currently holds.
  String? _loaded;

  /// Whether the wallpaper should be playing right now.
  bool _wanted = false;

  /// Whether the app itself is in the foreground.
  bool _appResumed = true;

  /// Counts the surfaces holding the player; the last one to let go ends it.
  int _holders = 0;

  /// Counts wallpaper changes, so a slow open cannot put an old wallpaper back.
  int _generation = 0;

  bool _observerAdded = false;

  /// The controller the video surface draws with. Null until a wallpaper is open.
  VideoController? get controller => _controller;

  /// Takes the player for a surface. The player itself is made on the first [show].
  void acquire() {
    _holders++;
  }

  /// Gives the player back. The last holder to let go closes it for good.
  Future<void> release() async {
    if (_holders > 0) _holders--;
    if (_holders > 0) return;
    await hide();
    await _dispose();
  }

  /// Opens [path] on the shared player and shows it.
  ///
  /// The player is made once and kept: a wallpaper swap reuses it through [Player.open].
  /// Asking for the wallpaper that is already open does nothing. Returns false when the
  /// wallpaper could not be opened.
  Future<bool> show(String path) async {
    if (path.isEmpty || _holders == 0) return false;
    if (_loaded == path && _controller != null) {
      await _applyPlayState();
      return true;
    }
    final token = ++_generation;
    final Player player;
    try {
      player = _ensurePlayer();
    } catch (e) {
      // media_kit could not start here: the still wallpaper stays, and nothing breaks.
      debugPrint('LivingWallpaperPlayer: the player did not start: $e');
      return false;
    }
    final media = _mediaFor(path);
    if (media == null) return false;
    try {
      // one file, looped forever, silent: a wallpaper is not a video with a soundtrack
      await player.setPlaylistMode(PlaylistMode.single);
      await player.setVolume(0);
      await player.open(media, play: false);
    } catch (e) {
      debugPrint('LivingWallpaperPlayer: $path did not open: $e');
      return false;
    }
    if (token != _generation) return false; // a newer wallpaper, or a release, won
    _loaded = path;
    await _applyPlayState();
    return true;
  }

  /// Closes the wallpaper and gives the decoder back. The player stays for the next swap.
  Future<void> hide() async {
    _generation++;
    _loaded = null;
    _wanted = false;
    final player = _player;
    if (player == null) return;
    try {
      await player.pause();
      await player.stop();
    } catch (e) {
      debugPrint('LivingWallpaperPlayer: hide failed: $e');
    }
  }

  /// Pauses or resumes with the app's view state.
  Future<void> setPlaying(bool playing) async {
    _wanted = playing;
    await _applyPlayState();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    unawaited(_applyPlayState());
  }

  Player _ensurePlayer() {
    final player = _player;
    if (player != null) return player;
    MediaKitBoot.ensureInitialized();
    final created = Player();
    _player = created;
    _controller = VideoController(created);
    if (!_observerAdded) {
      _observerAdded = true;
      WidgetsBinding.instance.addObserver(this);
    }
    return created;
  }

  Future<void> _applyPlayState() async {
    final player = _player;
    if (player == null) return;
    final shouldPlay = _wanted && _appResumed && _loaded != null;
    try {
      if (shouldPlay) {
        if (!player.state.playing) await player.play();
      } else if (player.state.playing) {
        await player.pause();
      }
    } catch (e) {
      debugPrint('LivingWallpaperPlayer: play state failed: $e');
    }
  }

  Media? _mediaFor(String path) {
    try {
      if (path.startsWith('http://') || path.startsWith('https://')) return Media(path);
      // A bundled wallpaper: the asset key lives under the assets folder.
      final key = path.startsWith('assets/') ? path : 'assets/$path';
      return Media('asset:///$key');
    } catch (e) {
      debugPrint('LivingWallpaperPlayer: $path is not a playable media: $e');
      return null;
    }
  }

  Future<void> _dispose() async {
    _generation++;
    _loaded = null;
    _wanted = false;
    if (_observerAdded) {
      _observerAdded = false;
      WidgetsBinding.instance.removeObserver(this);
    }
    final player = _player;
    _player = null;
    // media_kit_video 2.0.x has no VideoController.dispose(): the platform video output
    // is released with the player.
    _controller = null;
    if (player == null) return;
    try {
      await player.pause();
      await player.dispose();
    } catch (e) {
      debugPrint('LivingWallpaperPlayer: dispose failed: $e');
    }
  }
}
