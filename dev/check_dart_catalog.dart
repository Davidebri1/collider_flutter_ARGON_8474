// Runs the app's own market reader against the list the market serves, with no Flutter and no
// package graph.
//   dart run dev/check_dart_catalog.dart [dev/market_listing_offline.json]
import 'dart:convert';
import 'dart:io';

import '../lib/core/media/premium_theme_market_catalog.dart';

void main(List<String> args) {
  final path = args.isNotEmpty ? args.first : 'dev/market_listing_offline.json';
  final body = File(path).readAsStringSync();
  final items = readMarket(body);
  final clips = items.where((i) => i.kind == 'video').length;
  final pictures = items.where((i) => i.kind == 'image').length;
  final songs = items.where((i) => i.kind == 'audio').length;
  final priced = items.where((i) => i.price.isNotEmpty).toList();
  final tags = <String>{for (final i in items) ...i.tags};
  print('files read: ${items.length}');
  print('clips: $clips');
  print('pictures: $pictures');
  print('songs: $songs');
  print('priced: ${priced.length}');
  print('tags seen: $tags');
  print('every address on the media edge: ${items.every((i) => i.url.startsWith(marketMediaEdge))}');
  print('every id is the file key: ${items.every((i) => i.id.isNotEmpty && i.url.endsWith(Uri.encodeComponent(i.id)))}');
  print('nothing priced without a product: ${priced.every((i) => i.productId.isNotEmpty)}');
  print('no folder used as a tag: ${items.every((i) => i.tags.every((t) => !i.id.startsWith('$t/')))}');
  print('the answer is a list: ${marketIsList(body)}');
  if (items.isNotEmpty) {
    final s = items.first;
    print('sample: ${jsonEncode({'id': s.id, 'name': s.name, 'kind': s.kind, 'url': s.url, 'productId': s.productId, 'price': s.price, 'tags': s.tags})}');
  }
}