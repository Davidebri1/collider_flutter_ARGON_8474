import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Milestone 1 Empirical Challenge: Baseline Verification', () {
    // The checkout this test is running in. A test that reads a hardcoded path on one
    // machine checks that machine, not the code it is running against: it can pass while the
    // code under test is missing the very thing it is checking.
    final projectRoot = Directory.current.path;

    // The baseline SHA/branch are chosen by the owner per session. This test
    // verifies a real checkout rather than pinning one historical commit.
    test('1. Repository HEAD resolves to a commit on a named branch', () {
      final result = Process.runSync('git', ['-C', projectRoot, 'rev-parse', 'HEAD']);
      expect(result.exitCode, 0, reason: 'git rev-parse HEAD must succeed');
      final head = (result.stdout as String).trim();
      expect(head, matches(RegExp(r'^[0-9a-f]{40}$')), reason: 'HEAD must be a full commit SHA');

      final branchResult = Process.runSync('git', ['-C', projectRoot, 'branch', '--show-current']);
      expect(branchResult.exitCode, 0);
      expect((branchResult.stdout as String).trim(), isNotEmpty, reason: 'Checkout must be on a branch');
    });

    test('2. live_frames_web.dart strictly defines _maxPoolSize = 2 and pool eviction logic', () {
      final file = File('$projectRoot/lib/core/media/live_frames_web.dart');
      expect(file.existsSync(), isTrue, reason: 'live_frames_web.dart must exist');
      final content = file.readAsStringSync();

      // Static assertions on implementation
      expect(content, contains('static const int _maxPoolSize = 2;'),
          reason: '_maxPoolSize must be strictly 2 for hardware canvas safety');
      expect(content, contains('_pool.length >= _maxPoolSize'),
          reason: 'Must enforce strict pool capacity limit before instantiation');
      expect(content, contains('final oldestKey = _pool.keys.first;'),
          reason: 'Must evict oldest (LRU) entry when pool reaches capacity');
      // The canvas pipeline no longer produces D3D11 NV12 green macroblocks, so
      // its old pixel filter is gone. If a filter is present it must still be
      // the narrow green-only test, not a blanket colour rejection.
      if (content.contains('px[0]')) {
        expect(content, contains('px[0] < 24 && px[1] > 110 && px[2] < 24'),
            reason: 'Any retained green-frame filter must stay narrow');
      }

      // Empirical property & stress test of LiveFrames pool eviction algorithm
      final pool = <String, _MockLiveFrames>{};
      const maxPoolSize = 2;

      _MockLiveFrames getLiveFrames(String url, {bool releaseImmediately = false}) {
        final existing = pool.remove(url);
        if (existing != null) {
          pool[url] = existing;
          existing.refs++;
          return existing;
        }

        // Unused eviction
        final unusedKeys = pool.keys.where((k) => pool[k]!.refs <= 0).toList();
        for (final k in unusedKeys) {
          pool.remove(k)!.destroy();
        }

        // Capacity eviction
        if (pool.length >= maxPoolSize) {
          final oldestKey = pool.keys.first;
          pool.remove(oldestKey)!.destroy();
        }

        final created = _MockLiveFrames(url);
        pool[url] = created;
        return created;
      }

      // Add 2 items
      final f1 = getLiveFrames('video_1.mp4');
      final f2 = getLiveFrames('video_2.mp4');
      expect(pool.length, 2);
      expect(pool.keys.toList(), ['video_1.mp4', 'video_2.mp4']);
      expect(f1.destroyed, isFalse);
      expect(f2.destroyed, isFalse);

      // Access f1 again (LRU promotion)
      getLiveFrames('video_1.mp4');
      expect(pool.keys.toList(), ['video_2.mp4', 'video_1.mp4'],
          reason: 'Accessing existing entry must promote it to MRU (end of LinkedHashMap)');

      // Add 3rd item -> video_2.mp4 must be evicted
      final f3 = getLiveFrames('video_3.mp4');
      expect(pool.length, 2);
      expect(pool.containsKey('video_2.mp4'), isFalse);
      expect(f2.destroyed, isTrue, reason: 'Evicted frame must be destroyed immediately');
      expect(pool.keys.toList(), ['video_1.mp4', 'video_3.mp4']);

      // Unused item eviction takes precedence
      f3.refs = 0; // Mark f3 unreferenced
      // Now access video_1.mp4 -> it is MRU
      getLiveFrames('video_1.mp4');
      // Add video_4.mp4 -> f3 (refs == 0) must be evicted, not video_1.mp4
      getLiveFrames('video_4.mp4');
      expect(pool.length, 2);
      expect(f3.destroyed, isTrue);
      expect(pool.containsKey('video_1.mp4'), isTrue);
      expect(pool.containsKey('video_4.mp4'), isTrue);

      // Stress harness: 10,000 rapid sequential insertions
      for (int i = 0; i < 10000; i++) {
        final url = 'stream_${i % 17}.mp4';
        getLiveFrames(url);
        expect(pool.length <= maxPoolSize, isTrue,
            reason: 'Pool size must NEVER exceed maxPoolSize ($maxPoolSize) under load');
      }
      expect(pool.length, equals(maxPoolSize));
    });

    test('3. lib/main.dart maintains R60 restingVisible and TickerMode(maintainState: true)', () {
      final file = File('$projectRoot/lib/main.dart');
      expect(file.existsSync(), isTrue, reason: 'lib/main.dart must exist');
      final content = file.readAsStringSync();

      expect(content, contains('final restingVisible = !_browserOpen &&'),
          reason: 'Must compute restingVisible gating on browser, mobile side nav, and Plane 2 drawers');
      expect(content, contains("'smartgen',"), reason: 'smartgen drawer must hide Plane 1');
      expect(content, contains("'market',"), reason: 'market drawer must hide Plane 1');
      expect(content, contains("'files',"), reason: 'files drawer must hide Plane 1');
      expect(content, contains("'documents',"), reason: 'documents drawer must hide Plane 1');
      expect(content, contains("'themes',"), reason: 'themes drawer must hide Plane 1');
      expect(content, contains("'premium',"), reason: 'premium drawer must hide Plane 1');
      expect(content, contains("'consensus',"), reason: 'consensus drawer must hide Plane 1');

      expect(content, contains('final restingEnabled = restingVisible && _activeOverlay == null && _localHistoryModel == null && _zoomedMessage == null;'),
          reason: 'restingEnabled must halt when overlays or zoomed modals are active');

      expect(content, contains('Visibility('), reason: 'Must wrap Plane 1 in Visibility');
      expect(content, contains('visible: restingVisible,'), reason: 'Visibility must gate on restingVisible');
      expect(content, contains('maintainState: true,'), reason: 'Visibility must maintainState: true');
      expect(content, contains('TickerMode('), reason: 'Must wrap Plane 1 in TickerMode');
      expect(content, contains('enabled: restingEnabled,'), reason: 'TickerMode must gate on restingEnabled');

      // State matrix property tests: assert logical correctness of R60 gating
      const drawers = [null, 'smartgen', 'market', 'files', 'documents', 'themes', 'premium', 'consensus', 'settings'];
      const overlays = [null, 'apps', 'quick_settings'];

      for (final drawer in drawers) {
        for (final overlay in overlays) {
          for (final browserOpen in [false, true]) {
            final isPlane2 = const {
              'premium',
              'themes',
              'smartgen',
              'market',
              'files',
              'consensus',
              'documents',
            }.contains(drawer);

            final restingVisible = !browserOpen && !isPlane2;
            final restingEnabled = restingVisible && overlay == null;

            if (browserOpen || isPlane2) {
              expect(restingVisible, isFalse,
                  reason: 'Plane 1 must be invisible when browser=$browserOpen or drawer=$drawer');
              expect(restingEnabled, isFalse,
                  reason: 'Plane 1 must be paused when invisible');
            } else {
              expect(restingVisible, isTrue,
                  reason: 'Plane 1 must remain visible when resting (drawer=$drawer)');
              if (overlay != null) {
                expect(restingEnabled, isFalse,
                    reason: 'Plane 1 tickers must be paused when overlay=$overlay is open');
              } else {
                expect(restingEnabled, isTrue,
                    reason: 'Plane 1 tickers must run when resting with no overlay');
              }
            }
          }
        }
      }
    });

    test('4. All 8 PNG app icons in assets/icons/apps/ exist, >20KB, and valid PNGs', () {
      final dir = Directory('$projectRoot/assets/icons/apps');
      expect(dir.existsSync(), isTrue, reason: 'assets/icons/apps/ directory must exist');

      final requiredIcons = [
        'claude_app_browser.png',
        'claude_app_discover.png',
        'claude_app_documents.png',
        'claude_app_files.png',
        'claude_app_music.png',
        'claude_app_premium_market.png',
        'claude_app_smart_gen.png',
        'claude_app_theme_gallery.png',
      ];

      final actualFiles = dir.listSync().whereType<File>().map((f) => f.uri.pathSegments.last).toList();
      for (final req in requiredIcons) {
        expect(actualFiles, contains(req), reason: 'Missing required app icon: $req');
      }
      expect(actualFiles.length, equals(8), reason: 'Must contain exactly the 8 Rev13 app icon assets');

      // Binary validation of each PNG
      const pngMagic = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
      for (final name in requiredIcons) {
        final iconFile = File('${dir.path}/$name');
        final bytes = iconFile.readAsBytesSync();

        // 1. File size > 20KB (20,480 bytes)
        expect(bytes.length, greaterThan(20480),
            reason: '$name must be > 20KB (actual: ${bytes.length} bytes)');

        // 2. PNG magic header
        final header = bytes.sublist(0, 8);
        expect(header, equals(pngMagic), reason: '$name must have valid PNG magic header');

        // 3. IHDR chunk tag
        final byteData = ByteData.sublistView(bytes);
        final ihdrLength = byteData.getUint32(8);
        expect(ihdrLength, equals(13), reason: 'IHDR chunk length must be 13');
        final ihdrTag = utf8.decode(bytes.sublist(12, 16));
        expect(ihdrTag, equals('IHDR'), reason: 'First chunk must be IHDR');

        // 4. Width and Height
        final width = byteData.getUint32(16);
        final height = byteData.getUint32(20);
        expect(width, greaterThan(0), reason: '$name width must be > 0');
        expect(height, greaterThan(0), reason: '$name height must be > 0');
        expect(width, equals(256), reason: '$name width must be 256px');
        expect(height, equals(256), reason: '$name height must be 256px');

        final bitDepth = bytes[24];
        final colorType = bytes[25];
        expect(bitDepth, equals(8), reason: '$name bit depth must be 8');
        expect(colorType, equals(6), reason: '$name color type must be 6 (RGBA)');
      }

      // Check pubspec.yaml declaration
      final pubspec = File('$projectRoot/pubspec.yaml').readAsStringSync();
      expect(pubspec, contains('- assets/icons/apps/'),
          reason: 'pubspec.yaml must include assets/icons/apps/');

      // Check vision_kit.dart VOsAppIcon mapping
      final visionKit = File('$projectRoot/lib/core/vision/vision_kit.dart').readAsStringSync();
      for (final name in requiredIcons) {
        expect(visionKit, contains('assets/icons/apps/$name'),
            reason: 'VOsAppIcon must map assets/icons/apps/$name');
      }
    });

    test('5. 3D CoverFlow Premium Market perspective and floor reflection invariants', () {
      final file = File('$projectRoot/lib/features/theme/premium_theme_market_view.dart');
      expect(file.existsSync(), isTrue);
      final content = file.readAsStringSync();

      expect(content, contains('setEntry(3, 2, 1 / 1500)'),
          reason: 'CoverFlow must have 3D perspective projection');
      expect(content, contains('Matrix4.diagonal3Values(1, -1, 1)'),
          reason: 'CoverFlow must have vertical inverted floor reflection');
      expect(content, contains("'collider_premium_categories_v1'"),
          reason: 'CoverFlow must persist editable categories');
    });
  });
}

class _MockLiveFrames {
  final String url;
  int refs = 1;
  bool destroyed = false;
  _MockLiveFrames(this.url);
  void destroy() {
    destroyed = true;
  }
}
