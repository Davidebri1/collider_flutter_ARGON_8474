// The premium theme market the app reads, checked against the list the market serves.
// Made by mavis (2026-12-05).
//
// The bucket is the market: one file is one wallpaper. A clip needs no second file and no songs,
// a picture needs no clip, nothing has to be numbered, and nothing is priced unless its own file
// says so.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:convene_flutter/core/media/premium_theme_market.dart';

void main() {
  const mediaEdge = 'https://collider-media.ebridavid.workers.dev/';
  const bucket = 'https://pub-6263d41408f145baa5b058378744d787.r2.dev/';

  test('a clip with nothing beside it is a wallpaper', () {
    final list = [
      {
        'name': 'tier-3/videos/Sunset Over the Pier.mp4',
        'kind': 'video',
        'url': '${bucket}tier-3%2Fvideos%2FSunset%20Over%20the%20Pier.mp4',
        'size': 4200000,
        'tags': [],
      },
    ];
    final market = PremiumThemeMarket.parseMarket(jsonEncode(list));
    expect(market.length, 1);
    final t = market.first;
    expect(t.id, 'tier-3/videos/Sunset Over the Pier.mp4');
    expect(t.name, 'Sunset Over the Pier');
    expect(t.videoPath, '${mediaEdge}tier-3%2Fvideos%2FSunset%20Over%20the%20Pier.mp4');
    expect(t.assetPath, isEmpty, reason: 'a clip is the clip itself');
    expect(t.tracks, isEmpty, reason: 'the market does not need songs');
    expect(t.tags, isEmpty, reason: 'a folder is filing, not a category');
  });

  test('a picture is a still wallpaper', () {
    final list = [
      {'name': 'tier-2/images/Quiet Harbour.jpg', 'kind': 'image', 'url': '${bucket}tier-2%2Fimages%2FQuiet%20Harbour.jpg', 'size': 900000, 'tags': []},
    ];
    final market = PremiumThemeMarket.parseMarket(jsonEncode(list));
    expect(market.length, 1);
    expect(market.first.assetPath, '${mediaEdge}tier-2%2Fimages%2FQuiet%20Harbour.jpg');
    expect(market.first.videoPath, isNull);
  });

  test('a picture beside a clip is its own wallpaper', () {
    final list = [
      {'name': 'tier-2/videos/Night Rain.mp4', 'kind': 'video', 'url': '${bucket}tier-2%2Fvideos%2FNight%20Rain.mp4', 'size': 1, 'tags': []},
      {'name': 'tier-2/images/Night Rain.jpg', 'kind': 'image', 'url': '${bucket}tier-2%2Fimages%2FNight%20Rain.jpg', 'size': 1, 'tags': []},
    ];
    final market = PremiumThemeMarket.parseMarket(jsonEncode(list));
    expect(market.length, 2, reason: 'one file is one wallpaper; nothing is paired');
  });

  test('a file that says nothing about price is not for sale', () {
    final list = [
      {'name': 'free/cabin.jpg', 'kind': 'image', 'url': '${bucket}free%2Fcabin.jpg', 'size': 1, 'tags': []},
    ];
    final market = PremiumThemeMarket.parseMarket(jsonEncode(list));
    expect(market.length, 1);
    expect(market.first.priceLabel, isNull, reason: 'nothing is invented');
    expect(market.first.productId, isNull);
    expect(market.first.isPremium, isFalse);
  });

  test('a file that carries a price is for sale, with its own product', () {
    final list = [
      {
        'name': 'tier-4/Gold Hour.mp4',
        'kind': 'video',
        'url': '${bucket}tier-4%2FGold%20Hour.mp4',
        'size': 1,
        'tags': [],
        'price': r'$9.99',
        'productId': 'collider.wallpaper.gold_hour',
      },
    ];
    final market = PremiumThemeMarket.parseMarket(jsonEncode(list));
    expect(market.first.priceLabel, r'$9.99');
    expect(market.first.productId, 'collider.wallpaper.gold_hour');
    expect(market.first.isPremium, isTrue);
  });

  test('a song is a song, and never a wallpaper', () {
    final list = [
      {'name': 'tier-2/Gold Dust.m4a', 'kind': 'audio', 'url': '${bucket}tier-2%2FGold%20Dust.m4a', 'size': 3145728, 'tags': []},
    ];
    expect(PremiumThemeMarket.parseMarket(jsonEncode(list)), isEmpty);
  });

  test('a file that is neither picture, clip nor song is not in the market', () {
    final list = [
      {'name': 'tier-2/notes.txt', 'kind': 'file', 'url': '${bucket}tier-2%2Fnotes.txt', 'size': 1, 'tags': []},
    ];
    expect(PremiumThemeMarket.parseMarket(jsonEncode(list)), isEmpty);
  });

  test('file bookkeeping is not a title', () {
    final list = [
      {'name': 'tier-2/videos/002 Corner Store at Night (v2).mp4', 'kind': 'video', 'url': '${bucket}tier-2%2Fvideos%2F002%20Corner%20Store%20at%20Night%20(v2).mp4', 'size': 1, 'tags': []},
    ];
    expect(PremiumThemeMarket.parseMarket(jsonEncode(list)).first.name, 'Corner Store at Night');
  });

  test('an answer that is not a list is nothing', () {
    expect(PremiumThemeMarket.parseMarket('{"a": 1}'), isEmpty);
    expect(PremiumThemeMarket.parseMarket('[]'), isEmpty);
    expect(PremiumThemeMarket.parseMarket('not json'), isEmpty);
  });
}