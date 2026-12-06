// The premium theme market, read at run time. Made by mavis (2026-12-05); the files are David's
// Cloudflare bucket.
//
// The app asks for one thing: the list of files in the bucket. Each file is a wallpaper. A picture
// is a still wallpaper and a clip is a live one - nothing has to arrive with anything else.
//
// When the list cannot be read the market says so and shows nothing. A market that quietly falls
// back to an older list, or builds one itself, is a market that hides the fault it should report.
import '../../core/api/collider_api.dart';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../../models/theme_def.dart';
import 'premium_theme_market_catalog.dart';

class PremiumThemeMarket extends ChangeNotifier {
  PremiumThemeMarket._();
  static final PremiumThemeMarket instance = PremiumThemeMarket._();

  /// The market has to answer or fail. A request that hangs is a market that is down, so the wait
  /// is bounded and the app says so instead of waiting for ever.
  static final Dio _dio = Dio(BaseOptions(
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 10),
      ));

  List<WallpaperTheme> _themes = const [];
  bool _loaded = false;
  bool _failed = false;
  String _lastError = '';

  /// Every wallpaper in the bucket.
  List<WallpaperTheme> get themes => _themes;

  /// True when the list could not be read. The market says so instead of showing something else.
  bool get failed => _failed;

  /// True once a live read has answered. An empty market is loaded; a broken one is not.
  bool get loaded => _loaded;
  String get lastError => _lastError;

  Future<void>? _starting;
  Future<void> init() => _starting ??= _fetch();

  /// Reads the list again. The market calls this when the reader asks for it.
  Future<void> reload() async {
    _failed = false;
    _lastError = '';
    notifyListeners();
    await _fetch();
  }

  Future<void> _fetch() async {
    final String body;
    try {
      final r = await _dio.get<String>('${ColliderApi.base}/api/themes',
          options: Options(responseType: ResponseType.plain));
      body = r.data ?? '';
    } catch (e) {
      _fail('The market could not be read: $e');
      return;
    }
    if (!marketIsList(body)) {
      _fail('The market sent something that is not a list of files.');
      return;
    }
    _themes = parseMarket(body);
    _loaded = true;
    _failed = false;
    _lastError = '';
    notifyListeners();
  }

  void _fail(String message) {
    _themes = const [];
    _loaded = false;
    _failed = true;
    _lastError = message;
    debugPrint('PremiumThemeMarket: $message');
    notifyListeners();
  }

  /// Turns the market's answer into what the app draws. One file, one wallpaper. A song is not a
  /// wallpaper, so it is not here.
  static List<WallpaperTheme> parseMarket(String body) => [
        for (final item in readMarket(body))
          if (item.kind != 'audio') _themeOf(item),
      ];

  static WallpaperTheme _themeOf(MarketItem i) => WallpaperTheme(
        id: i.id,
        name: i.name,
        // A picture is its own picture; a clip is the clip itself.
        assetPath: i.kind == 'image' ? i.url : '',
        videoPath: i.kind == 'video' ? i.url : null,
        // For sale only when the file itself says what it costs. Nothing is invented.
        isPremium: i.price.isNotEmpty,
        creator: i.tags.isNotEmpty ? i.tags.first : '',
        tier: _tierOf(i.id),
        // Every wallpaper belongs somewhere: the tag it carries, or the market itself.
        collection: i.tags.isNotEmpty ? i.tags.first : 'Market',
        productId: i.price.isEmpty ? null : i.productId,
        priceLabel: i.price.isEmpty ? null : i.price,
        tags: i.tags,
        tracks: const [],
      );

  /// The folder a file sits in: that is where it was filed, which is not a price.
  static String _tierOf(String id) {
    final parts = id.split('/');
    return parts.length > 1 ? parts.first : 'Market';
  }
}