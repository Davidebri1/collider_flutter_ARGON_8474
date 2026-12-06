import '../core/media/premium_theme_market.dart';

class AmbientTrack {
  final int number;
  final String title;
  final String duration;
  final String mood;

  /// The recording itself, for songs that come from the store.
  final String? audioUrl;

  const AmbientTrack({
    required this.number,
    required this.title,
    required this.duration,
    this.mood = '',
    this.audioUrl,
  });
}

class WallpaperTheme {
  final String id;
  final String name;

  /// The picture: a still wallpaper's own file. Empty for a clip, which is drawn from its own
  /// first frame.
  final String assetPath;

  /// The clip, when the wallpaper is a live one.
  final String? videoPath;
  final bool isPremium;
  final String creator;
  final String tier;
  final String collection;
  final List<AmbientTrack> tracks;
  final List<String> tags;
  final String? productId;
  final String? priceLabel;

  const WallpaperTheme({
    required this.id,
    required this.name,
    required this.assetPath,
    this.videoPath,
    this.isPremium = false,
    this.creator = '',
    this.tier = '',
    this.collection = '',
    this.productId,
    this.priceLabel,
    this.tags = const [],
    this.tracks = const [],
  });

  /// The blank wallpaper: what the app shows before the market has answered, and when it has none.
  static const WallpaperTheme none = WallpaperTheme(id: 'none', name: '', assetPath: '');
}

class WallpaperCatalog {
  WallpaperCatalog._();

  /// The wallpapers the market holds, read at run time. None are written into the app, so dropping
  /// a file in the bucket adds a wallpaper.
  static List<WallpaperTheme> get themes => PremiumThemeMarket.instance.themes;

  static List<WallpaperTheme> get allThemes => themes;

  /// A theme's songs. A theme carries its own or none; nothing is invented for it, and the
  /// premium theme market does not need songs to work.
  static List<AmbientTrack> tracksFor(WallpaperTheme t) => t.tracks;

  /// The wallpaper the app opens on: the first the market has, or the blank one until it answers.
  static WallpaperTheme get defaultTheme => allThemes.isEmpty ? WallpaperTheme.none : allThemes.first;
}
