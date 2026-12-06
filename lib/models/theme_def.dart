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

/// The wallpapers the app knows.
///
/// Three sources, in this order: the still wallpapers that ship with the app, the live packs
/// that ship with it, and the files the market has answered with. The built-in ones come first,
/// so the app always opens on a wallpaper - with the market down, empty or slow, the wallpaper
/// is still there. A black screen is never the answer.
class WallpaperCatalog {
  WallpaperCatalog._();

  /// The five ambient recordings that ship with the app. Every wallpaper carries these five:
  /// a still and a live one alike, so the soundscape is the same everywhere.
  static const List<AmbientTrack> bundledTracks = <AmbientTrack>[
    AmbientTrack(
      number: 1,
      title: 'Driftwood',
      duration: '',
      mood: 'Ambient',
      audioUrl: 'assets/themes/premium/tracks/track1_driftwood.mp3',
    ),
    AmbientTrack(
      number: 2,
      title: 'Glasswing',
      duration: '',
      mood: 'Ambient',
      audioUrl: 'assets/themes/premium/tracks/track2_glasswing.mp3',
    ),
    AmbientTrack(
      number: 3,
      title: 'Low Tide',
      duration: '',
      mood: 'Ambient',
      audioUrl: 'assets/themes/premium/tracks/track3_lowtide.mp3',
    ),
    AmbientTrack(
      number: 4,
      title: 'Ember Fall',
      duration: '',
      mood: 'Ambient',
      audioUrl: 'assets/themes/premium/tracks/track4_emberfall.mp3',
    ),
    AmbientTrack(
      number: 5,
      title: 'Northlight',
      duration: '',
      mood: 'Ambient',
      audioUrl: 'assets/themes/premium/tracks/track5_northlight.mp3',
    ),
  ];

  /// The still wallpapers that ship with the app. They are in the build, so they are there
  /// before the market has answered and after it has failed.
  static const List<WallpaperTheme> freeThemes = <WallpaperTheme>[
    WallpaperTheme(
      id: 'starbridge',
      name: 'Star Bridge',
      assetPath: 'assets/themes/free/starbridge.jpg',
      creator: 'Studio Nebula',
      tier: 'Free Spatial Canvas',
      collection: 'Spatial Ambient Series',
      tags: <String>['Sci-Fi & Cosmos'],
      tracks: bundledTracks,
    ),
    WallpaperTheme(
      id: 'sanctuary_free',
      name: 'Sanctuary Still',
      assetPath: 'assets/themes/free/sanctuary.jpg',
      creator: 'Aethelgard Audio',
      tier: 'Free Spatial Canvas',
      collection: 'Spatial Ambient Series',
      tags: <String>['Spatial Rooms'],
      tracks: bundledTracks,
    ),
    WallpaperTheme(
      id: 'observatory_free',
      name: 'Observatory',
      assetPath: 'assets/themes/free/observatory.jpg',
      creator: 'Kepler Dynamics',
      tier: 'Free Spatial Canvas',
      collection: 'Spatial Ambient Series',
      tags: <String>['Sci-Fi & Cosmos'],
      tracks: bundledTracks,
    ),
    WallpaperTheme(
      id: 'ocean_free',
      name: 'Deep Ocean Still',
      assetPath: 'assets/themes/free/ocean.jpg',
      creator: 'Abyssal Sound',
      tier: 'Free Spatial Canvas',
      collection: 'Spatial Ambient Series',
      tags: <String>['Nature & Sea'],
      tracks: bundledTracks,
    ),
    WallpaperTheme(
      id: 'garden',
      name: 'Ethereal Garden',
      assetPath: 'assets/themes/free/garden.jpg',
      creator: 'Flora Sonics',
      tier: 'Free Spatial Canvas',
      collection: 'Spatial Ambient Series',
      tags: <String>['Nature & Sea'],
      tracks: bundledTracks,
    ),
    WallpaperTheme(
      id: 'neoncity_free',
      name: 'Neon City Still',
      assetPath: 'assets/themes/free/neoncity.jpg',
      creator: 'Synthwave Matrix',
      tier: 'Free Spatial Canvas',
      collection: 'Spatial Ambient Series',
      tags: <String>['Sci-Fi & Cosmos'],
      tracks: bundledTracks,
    ),
    WallpaperTheme(
      id: 'rainfall',
      name: 'Night Rainfall',
      assetPath: 'assets/themes/free/rainfall.jpg',
      creator: 'Hydrophonic Labs',
      tier: 'Free Spatial Canvas',
      collection: 'Spatial Ambient Series',
      tags: <String>['Nature & Sea'],
      tracks: bundledTracks,
    ),
    WallpaperTheme(
      id: 'transit',
      name: 'Hyper Transit',
      assetPath: 'assets/themes/free/transit.jpg',
      creator: 'MagLev Acoustics',
      tier: 'Free Spatial Canvas',
      collection: 'Spatial Ambient Series',
      tags: <String>['Architecture'],
      tracks: bundledTracks,
    ),
    WallpaperTheme(
      id: 'dunehall',
      name: 'Dune Hall',
      assetPath: 'assets/themes/free/dunehall.jpg',
      creator: 'Arrakis Wind Collective',
      tier: 'Free Spatial Canvas',
      collection: 'Spatial Ambient Series',
      tags: <String>['Architecture'],
      tracks: bundledTracks,
    ),
  ];

  /// The live wallpaper packs that ship with the app: a picture, a clip and five songs each.
  /// These are the ones for sale, and each one says what it costs.
  static const List<WallpaperTheme> bundledPacks = <WallpaperTheme>[
    WallpaperTheme(
      id: 'pack_aurora_drift',
      name: 'Aurora Drift',
      assetPath: 'assets/themes/premium/aurora_drift.jpg',
      videoPath: 'assets/themes/premium/aurora_drift.mp4',
      isPremium: true,
      creator: 'Studio Nebula',
      tier: 'Premium Spatial Canvas',
      collection: 'Aurora Series',
      productId: 'collider.theme.pack_aurora_drift',
      priceLabel: r'$4.99',
      tags: <String>['Nature & Sea', 'Sci-Fi & Cosmos'],
      tracks: bundledTracks,
    ),
    WallpaperTheme(
      id: 'pack_ember_fall',
      name: 'Ember Fall',
      assetPath: 'assets/themes/premium/ember_fall.jpg',
      videoPath: 'assets/themes/premium/ember_fall.mp4',
      isPremium: true,
      creator: 'Studio Nebula',
      tier: 'Premium Spatial Canvas',
      collection: 'Ember Series',
      productId: 'collider.theme.pack_ember_fall',
      priceLabel: r'$5.99',
      tags: <String>['Nature & Sea'],
      tracks: bundledTracks,
    ),
    WallpaperTheme(
      id: 'pack_low_tide',
      name: 'Low Tide',
      assetPath: 'assets/themes/premium/low_tide.jpg',
      videoPath: 'assets/themes/premium/low_tide.mp4',
      isPremium: true,
      creator: 'Abyssal Sound',
      tier: 'Premium Spatial Canvas',
      collection: 'Tidal Series',
      productId: 'collider.theme.pack_low_tide',
      priceLabel: r'$3.99',
      tags: <String>['Nature & Sea'],
      tracks: bundledTracks,
    ),
    WallpaperTheme(
      id: 'pack_nebula_bloom',
      name: 'Nebula Bloom',
      assetPath: 'assets/themes/premium/nebula_bloom.jpg',
      videoPath: 'assets/themes/premium/nebula_bloom.mp4',
      isPremium: true,
      creator: 'Kepler Dynamics',
      tier: 'Premium Spatial Canvas',
      collection: 'Cosmos Series',
      productId: 'collider.theme.pack_nebula_bloom',
      priceLabel: r'$6.99',
      tags: <String>['Sci-Fi & Cosmos'],
      tracks: bundledTracks,
    ),
  ];

  /// Every wallpaper the app knows: the ones that ship with it and the ones the market has
  /// answered with.
  static List<WallpaperTheme> get themes => <WallpaperTheme>[
        ...freeThemes,
        ...bundledPacks,
        ...PremiumThemeMarket.instance.themes,
      ];

  static List<WallpaperTheme> get allThemes => themes;

  /// The wallpapers that are for sale: the packs that ship with the app, and the market's own
  /// files that say what they cost. Nothing else is sold.
  static List<WallpaperTheme> get premiumThemes => <WallpaperTheme>[
        ...bundledPacks,
        for (final t in PremiumThemeMarket.instance.themes)
          if (t.priceLabel != null) t,
      ];

  /// A theme's songs. A theme carries its own or none; nothing is invented for it.
  static List<AmbientTrack> tracksFor(WallpaperTheme t) => t.tracks;

  /// The wallpaper the app opens on: the built-in still that the app has always opened on.
  static WallpaperTheme get defaultTheme =>
      freeThemes.firstWhere((t) => t.id == 'sanctuary_free', orElse: () => freeThemes.first);
}
