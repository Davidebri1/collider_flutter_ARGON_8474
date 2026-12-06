// Audio engine on just_audio. One engine for every platform just_audio supports.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

/// What this platform does with the sound once the app is not in front.
enum BackgroundAudioSupport {
  /// The sound carries on while the app is in the background.
  continues,
  /// The browser decides whether the sound carries on in a hidden tab.
  browserDecides,
  /// Nothing plays on this platform.
  unavailable,
}

/// The audio engine: just_audio on every platform that has it.
///
/// The engine loads a whole queue as one sequence, so the player moves between
/// the tracks of a theme without loading them one at a time. Volume and mute
/// come from the player's own state: the mute is the volume at zero, so the
/// level comes back when the sound is turned on again.
///
/// just_audio 0.10.6 ships a web player (just_audio_web) and native players for
/// Android, iOS and macOS. Windows and Linux have no implementation in this
/// version, so the engine stays inert there, exactly as the old stub engine
/// was: every call does nothing and the app never says it is playing.
class AudioEngine {
  AudioEngine() {
    if (!justAudioSupported) return;
    try {
      final player = AudioPlayer(
        // Pause for a call or an unplugged headset, then carry on.
        handleInterruptions: true,
        // Hold the platform audio session while the sound plays.
        handleAudioSessionActivation: true,
      );
      _player = player;
      // The player holds these subscriptions for as long as it lives.
      player.playerStateStream.listen(_handleState);
      player
          .createPositionStream(
            steps: 200,
            minPeriod: const Duration(milliseconds: 200),
            maxPeriod: const Duration(milliseconds: 500),
          )
          .listen(_handlePosition);
      player.durationStream.listen(_handleDuration);
      player.currentIndexStream.listen(_handleIndex);
      player.errorStream.listen((_) => onBlocked?.call());
    } catch (e) {
      debugPrint('Audio engine unavailable: $e');
    }
  }

  AudioPlayer? _player;

  /// The URLs of the sequence the player holds.
  List<String>? _loaded;
  int? _currentIndex;
  int _loadId = 0;
  bool _muted = false;
  double _volume = 1;

  /// Called when the loaded sequence runs out of tracks.
  void Function()? onEnded;

  /// Called when the platform refuses to play or a track fails to load.
  void Function()? onBlocked;

  /// Called as the track advances: seconds played, seconds in total (0 until known).
  void Function(double position, double duration)? onTime;

  /// Called when the platform starts or stops the sound.
  void Function(bool playing)? onPlaying;

  /// Called when the sequence moves to another track.
  void Function(int index)? onTrack;

  /// Whether just_audio has a player on this platform.
  static bool get justAudioSupported {
    if (kIsWeb) return true;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
      case TargetPlatform.macOS:
        return true;
      default:
        return false;
    }
  }

  /// What this platform does with the sound once the app is not in front.
  ///
  /// just_audio holds the platform audio session and pauses and resumes for
  /// calls and unplugged headsets, so the sound carries on in the background on
  /// Android, iOS and macOS. A browser decides for itself. The lock screen and
  /// the notification shade get the track name and the play controls from
  /// just_audio_background, which the app starts before the first sound plays.
  static BackgroundAudioSupport get backgroundSupport {
    if (!justAudioSupported) return BackgroundAudioSupport.unavailable;
    return kIsWeb ? BackgroundAudioSupport.browserDecides : BackgroundAudioSupport.continues;
  }

  /// Loads [urls] as one sequence and plays [index].
  ///
  /// The same sequence is switched in place, so moving between the tracks of a
  /// queue keeps the loaded audio instead of loading it again.
  void playSequence(List<String> urls, int index, {List<String>? titles}) {
    final player = _player;
    if (player == null || urls.isEmpty) return;
    final clamped = index.clamp(0, urls.length - 1);
    if (_loaded != null && _sameUrls(_loaded!, urls)) {
      if (_currentIndex == clamped) {
        resume();
      } else {
        _switchTo(clamped);
      }
      return;
    }
    _loaded = List<String>.of(urls);
    final loadId = ++_loadId;
    final sources = [
      for (var i = 0; i < urls.length; i++)
        _source(urls[i], titles != null && i < titles.length ? titles[i] : null),
    ];
    unawaited(_load(player, sources, clamped, loadId));
  }

  /// Carries on with the loaded sequence from where it paused.
  void resume() {
    final player = _player;
    if (player == null) return;
    unawaited(_run(player.play()));
  }

  void pause() {
    final player = _player;
    if (player == null) return;
    unawaited(_run(player.pause()));
  }

  /// Mutes the sound. just_audio has no mute of its own, so the mute is the
  /// volume at zero and [setVolume] puts the level back.
  void setMuted(bool muted) {
    _muted = muted;
    _applyVolume();
  }

  void setVolume(double volume) {
    _volume = volume.clamp(0.0, 1.0);
    _applyVolume();
  }

  /// Repeats the current track while [repeat] is on.
  void setRepeat(bool repeat) {
    final player = _player;
    if (player == null) return;
    unawaited(_run(player.setLoopMode(repeat ? LoopMode.one : LoopMode.off)));
  }

  /// Plays the tracks of the sequence in a random order while [enabled] is on.
  void setShuffle(bool enabled) {
    final player = _player;
    if (player == null) return;
    unawaited(_run(player.setShuffleModeEnabled(enabled)));
  }

  void seek(double seconds) {
    final player = _player;
    if (player == null) return;
    unawaited(_run(player.seek(Duration(milliseconds: (seconds * 1000).round()))));
  }

  void stop() {
    final player = _player;
    if (player == null) return;
    _loadId++;
    _loaded = null;
    _currentIndex = null;
    unawaited(_run(player.stop()));
  }

  Future<void> _load(AudioPlayer player, List<AudioSource> sources, int index, int loadId) async {
    try {
      await player.setAudioSources(sources, initialIndex: index, initialPosition: Duration.zero);
      if (loadId != _loadId) return;
      await player.play();
    } on PlayerInterruptedException {
      // A newer load replaced this one, so this one has nothing left to do.
    } catch (e) {
      onBlocked?.call();
    }
  }

  void _switchTo(int index) {
    final player = _player;
    if (player == null) return;
    unawaited(_run(_switch(player, index)));
  }

  Future<void> _switch(AudioPlayer player, int index) async {
    await player.seek(Duration.zero, index: index);
    await player.play();
  }

  Future<void> _run(Future<void> work) async {
    try {
      await work;
    } catch (e) {
      onBlocked?.call();
    }
  }

  void _applyVolume() {
    final player = _player;
    if (player == null) return;
    unawaited(_run(player.setVolume(_muted ? 0 : _volume)));
  }

  void _handleState(PlayerState state) {
    // Loading and buffering happen while the player moves to another track, so
    // they are left out: the sound is still on.
    if (state.processingState != ProcessingState.loading &&
        state.processingState != ProcessingState.buffering) {
      onPlaying?.call(state.playing);
    }
    if (state.processingState == ProcessingState.completed) onEnded?.call();
  }

  void _handlePosition(Duration position) {
    onTime?.call(_seconds(position), _seconds(_player?.duration));
  }

  void _handleDuration(Duration? duration) {
    onTime?.call(_seconds(_player?.position), _seconds(duration));
  }

  void _handleIndex(int? index) {
    if (index == null) return;
    _currentIndex = index;
    onTrack?.call(index);
  }

  AudioSource _source(String url, [String? title]) {
    // The tag is what the lock screen and the notification shade show, so the
    // track carries its own name instead of the file name.
    final tag = MediaItem(
      id: url,
      album: 'Collider',
      title: title ?? url.split('/').last,
    );
    if (url.startsWith('http')) return AudioSource.uri(Uri.parse(url), tag: tag);
    // Flutter web serves bundled files under /assets; native platforms read
    // them from the asset bundle.
    if (kIsWeb) return AudioSource.uri(Uri.base.resolve(url), tag: tag);
    return AudioSource.asset(url, tag: tag);
  }

  bool _sameUrls(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  static double _seconds(Duration? duration) => (duration?.inMilliseconds ?? 0) / 1000;
}
