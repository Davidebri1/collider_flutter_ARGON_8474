// The premium theme market, read from the files in the bucket. Made by mavis (2026-12-05).
//
// The bucket is the market. Every picture and every clip in it is a wallpaper: drop a file in and
// it is there. Nothing has to be numbered, nothing has to bring a second file, nothing has to
// bring songs, and nothing has to be re-encoded. A clip is the clip itself.
//
// Each processor below does one trivial thing and nothing else.
library;

import 'dart:convert';

/// The bucket's own address is slow and kept by no cache; the media edge is the one that serves files.
const String marketMediaEdge = 'https://collider-media.ebridavid.workers.dev/';
const String marketBucket = 'https://pub-6263d41408f145baa5b058378744d787.r2.dev/';

/// What a file is, from its extension. Anything else is not a wallpaper and not a song.
String marketKind(String key) {
  final dot = key.lastIndexOf('.');
  final ext = dot < 0 ? '' : key.substring(dot + 1).toLowerCase();
  if (const {'mp4', 'mov', 'm4v', 'webm'}.contains(ext)) return 'video';
  if (const {'jpg', 'jpeg', 'png', 'webp', 'gif', 'avif'}.contains(ext)) return 'image';
  if (const {'m4a', 'mp3', 'aac', 'wav', 'ogg'}.contains(ext)) return 'audio';
  return '';
}

/// The name a person reads: the file name without its folder, its extension, a leading ordinal
/// or a trailing "(v2)". File bookkeeping is not a title. Cosmetic only - this never groups,
/// filters or pairs anything.
String marketName(String key) {
  var name = key.split('/').last;
  final dot = name.lastIndexOf('.');
  if (dot > 0) name = name.substring(0, dot);
  name = name.replaceFirst(RegExp(r'^\d{1,4}\s+'), '');
  name = name.replaceFirst(RegExp(r'\s*\(v\d+\)\s*$'), '');
  return name.trim();
}

/// A file's address, moved to the media edge.
String marketEdge(String url) {
  return url.startsWith(marketBucket) ? marketMediaEdge + url.substring(marketBucket.length) : url;
}

/// One file in the market.
class MarketItem {
  /// The file's key in the bucket: stable and unique, so a wallpaper keeps its identity when its
  /// folder or its name changes.
  final String id;
  final String name;
  final String url;

  /// video, image or audio.
  final String kind;
  final int size;

  /// What the file itself says it is sold as. Empty when the file says nothing: nothing is
  /// invented, so a wallpaper with no price is simply not for sale.
  final String productId;
  final String price;

  /// Tags the file carries in its own metadata. A folder is not a tag: it is filing, not a category.
  final List<String> tags;

  const MarketItem({
    required this.id,
    required this.name,
    required this.url,
    required this.kind,
    this.size = 0,
    this.productId = '',
    this.price = '',
    this.tags = const [],
  });
}

/// Reads the list the market serves: [{name, kind, url, size, tags, productId?, price?}].
///
/// `name` is the file's key, exactly as the bucket holds it. One file is one wallpaper; nothing is
/// grouped, paired or required to arrive with anything else.
List<MarketItem> readMarket(String body) {
  final Object? decoded;
  try {
    decoded = jsonDecode(body);
  } catch (_) {
    return const [];
  }
  if (decoded is! List) return const [];
  final out = <MarketItem>[];
  for (final f in decoded) {
    if (f is! Map) continue;
    final key = (f['name'] ?? '').toString();
    final kind = marketKind(key);
    if (key.isEmpty || kind.isEmpty) continue;
    out.add(MarketItem(
      id: key,
      name: marketName(key),
      url: marketEdge((f['url'] ?? '').toString()),
      kind: kind,
      size: (f['size'] as num?)?.toInt() ?? 0,
      productId: (f['productId'] ?? '').toString(),
      price: (f['price'] ?? '').toString(),
      tags: [for (final t in (f['tags'] as List?) ?? const []) t.toString()],
    ));
  }
  return out;
}

/// True when the answer is a list at all. An empty list is an empty market; anything else is a fault.
bool marketIsList(String body) {
  try {
    return jsonDecode(body) is List;
  } catch (_) {
    return false;
  }
}