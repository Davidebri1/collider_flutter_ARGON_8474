// Live wallpapers from David's Cloudflare bucket. Made by Claude (2026-10-17).
// The local server builds the list from the bucket (GET /api/themes, see tools/collider_server.py themes()).
// The last list is kept on this device so the market opens at once; a fresh one replaces it when it arrives.
import '../../core/api/collider_api.dart';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../models/theme_def.dart';
import 'theme_stills_manifest.dart';

class ThemeCloud extends ChangeNotifier {
  ThemeCloud._();
  static final ThemeCloud instance = ThemeCloud._();

  static const _prefsKey = 'theme_cloud_v1';
  List<WallpaperTheme> _themes = const [];
  bool _started = false;

  /// True when the list could not be read. The market says so in plain words instead of waiting.
  bool _failed = false;
  bool get failed => _failed;

  /// The live wallpapers, empty until the first list has been read.
  List<WallpaperTheme> get themes => _themes;

  Future<void> init() async {
    if (_started) return;
    _started = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final cached = prefs.getString(_prefsKey);
      if (cached != null) _set(_parse(cached));
    } catch (_) {}
    await _fetch();
  }

  /// Reads the list again. The market calls this when the reader asks for it.
  Future<void> reload() async {
    _failed = false;
    notifyListeners();
    await _fetch();
  }

  Future<void> _fetch() async {
    try {
      final r = await Dio().get<String>('${ColliderApi.base}/api/themes', options: Options(responseType: ResponseType.plain));
      final body = r.data ?? '';
      final fresh = _parse(body);
      if (fresh.isNotEmpty) {
        _failed = false;
        _set(fresh);
        (await SharedPreferences.getInstance()).setString(_prefsKey, body);
      } else {
        _failed = true;
        notifyListeners();
      }
    } catch (e) {
      _failed = true;
      debugPrint('ThemeCloud: $e');
      notifyListeners();
    }
  }

  void _set(List<WallpaperTheme> t) {
    if (t.isEmpty) return;
    _themes = t;
    notifyListeners();
  }

  static List<WallpaperTheme> _parse(String body) {
    final out = <WallpaperTheme>[];
    final list = jsonDecode(body);
    if (list is! List) return out;
    final pairedImages = <String, String>{};
    final pairedVideos = <String, Map<String, dynamic>>{};
    for (final j in list) {
      if (j is! Map) continue;
      if (j['video'] is String) {
        final poster = (j['poster'] as String?) ?? '';
        final id = (j['id'] as String?) ?? '';
        final still = id.isNotEmpty && bundledThemeStills.contains(id) ? 'assets/themes/stills/$id.jpg' : poster;
        final tracks = <AmbientTrack>[
          for (final (i, t) in ((j['tracks'] as List?) ?? const []).indexed)
            if (t is Map && t['url'] is String)
              AmbientTrack(number: i + 1, title: (t['title'] as String?) ?? '', duration: '', mood: '', audioUrl: t['url'] as String),
        ];
        out.add(WallpaperTheme(
          id: id,
          name: (j['name'] as String?) ?? '',
          assetPath: still,
          videoPath: j['video'] as String,
          isPremium: true,
          tier: '',
          creator: '',
          collection: '',
          productId: j['productId'] as String?,
          priceLabel: j['price'] as String?,
          tracks: tracks,
        ));
      } else if (j['url'] is String && j['name'] is String) {
        // Cloudflare Pages R2 bucket manifest schema: [{name, kind, url, size, tags}]
        final rawName = (j['name'] as String).trim();
        final base = rawName.replaceFirst(RegExp(r'\.[^.]+$'), '');
        final kind = (j['kind'] as String?) ?? '';
        if (kind == 'video' || rawName.toLowerCase().endsWith('.mp4')) {
          pairedVideos[base] = Map<String, dynamic>.from(j);
        } else {
          pairedImages[base] = j['url'] as String;
        }
      }
    }
    if (out.isEmpty && pairedVideos.isNotEmpty) {
      for (final entry in pairedVideos.entries) {
        final base = entry.key;
        final j = entry.value;
        final displayName = base.replaceFirst(RegExp(r'^\d+\s+'), '').trim();
        final id = base.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');
        final posterUrl = pairedImages[base] ?? '';
        final still = bundledThemeStills.contains(id) ? 'assets/themes/stills/$id.jpg' : posterUrl;
        out.add(WallpaperTheme(
          id: id,
          name: displayName.isNotEmpty ? displayName : base,
          assetPath: still,
          videoPath: j['url'] as String,
          isPremium: true,
          tier: 'Pro',
          creator: '',
          collection: '',
          productId: 'theme_$id',
          priceLabel: r'$4.99',
          tracks: const [],
        ));
      }
    }
    return out;
  }
}
