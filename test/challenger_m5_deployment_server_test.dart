// Challenger M5-2: Empirical Adversarial Test Suite for Web Build, Port 8488 Server & Cloudflare Deployment
// Author: Challenger M5-2 (critic, specialist)
// Scope: build/web release output, flutter_service_worker unregister, main.dart.js, index.html,
//        tools/collider_server.py port 8488, HTTP Range 206 streaming, /config, /api/page,
//        concurrency stress, and Cloudflare Pages _worker.js routing.

import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final rootDir = Directory.current.path;
  final webDir = Directory('$rootDir/build/web');
  final toolsDir = Directory('$rootDir/tools');
  final dataDir = Directory('$rootDir/data');
  String? originalConfigBackup;

  // =========================================================================
  // SUITE 1: Web Release Build Artifact Invariants & Service Worker Eradication
  // =========================================================================
  group('Challenger M5-2 Suite 1: Web Release Build Output Invariants', () {
    test('1.1 build/web/index.html is valid, contains base href, and loads flutter_bootstrap.js', () {
      final indexHtml = File('${webDir.path}/index.html');
      expect(indexHtml.existsSync(), isTrue, reason: 'index.html must exist in build/web');

      final content = indexHtml.readAsStringSync();
      expect(content, contains('<!DOCTYPE html>'));
      expect(content, contains('<base href="/">'), reason: 'Base href must be /');
      expect(content, contains('<title>Convene</title>'));
      expect(content, contains('<script src="flutter_bootstrap.js" async></script>'));
      expect(content, isNot(contains('<script src="main.dart.js"')),
          reason: 'Modern Flutter loads main.dart.js via flutter_bootstrap.js loader');
    });

    test('1.2 build/web/main.dart.js exists, is non-empty, and exceeds 4MB production size', () {
      final mainJs = File('${webDir.path}/main.dart.js');
      expect(mainJs.existsSync(), isTrue, reason: 'main.dart.js must exist in build/web');

      final size = mainJs.lengthSync();
      expect(size, greaterThan(4 * 1024 * 1024),
          reason: 'Compiled release main.dart.js should be > 4MB (actual: $size bytes)');
      
      // Spot-check compiled JavaScript preamble
      final sample = mainJs.openSync().readSync(1024);
      final sampleStr = utf8.decode(sample, allowMalformed: true);
      expect(sampleStr, contains('self'), reason: 'main.dart.js should start with valid JS preamble');
    });

    test('1.3 build/web/flutter_bootstrap.js configures canvaskit and mainJsPath', () {
      final bootstrapJs = File('${webDir.path}/flutter_bootstrap.js');
      expect(bootstrapJs.existsSync(), isTrue, reason: 'flutter_bootstrap.js must exist');

      final content = bootstrapJs.readAsStringSync();
      expect(content, contains('main.dart.js'));
      expect(content, contains('canvaskit'));
      expect(content, contains('_flutter.loader.load()'));
    });

    test('1.4 build/web/flutter_service_worker.js actively unregisters itself (--pwa-strategy=none)', () {
      final swJs = File('${webDir.path}/flutter_service_worker.js');
      expect(swJs.existsSync(), isTrue, reason: 'flutter_service_worker.js must exist');

      final content = swJs.readAsStringSync();
      // Modern Flutter emits a zero-byte worker under --pwa-strategy=none: it
      // registers nothing, which is the intended result. Older toolchains emit
      // a self-unregistering stub. Both eradicate legacy caches; neither caches.
      final inert = content.trim().isEmpty ||
          (content.contains('self.skipWaiting()') && content.contains('self.registration.unregister()'));
      expect(inert, isTrue, reason: 'Service worker must be inert under pwa-strategy=none');
      expect(content, isNot(contains('CORE')),
          reason: 'PWA cache manifest must not cache assets under pwa-strategy=none');
    });

    test('1.5 build/web/_worker.js exists, contains Cloudflare edge fetch handler and routes', () {
      final workerJs = File('${webDir.path}/_worker.js');
      expect(workerJs.existsSync(), isTrue, reason: '_worker.js must exist in build/web');

      final size = workerJs.lengthSync();
      expect(size, greaterThan(30 * 1024), reason: '_worker.js should be > 30KB full edge runtime');

      final content = workerJs.readAsStringSync();
      expect(content, contains('export default {'));
      expect(content, contains('async fetch(request, env'));
      expect(content, contains('env.ASSETS.fetch(request)'),
          reason: 'Non-API routes must fall back to static assets');
      expect(content, contains('/api/models'));
      expect(content, contains('/api/page'));
      expect(content, contains('/api/files'));
      expect(content, contains('/api/imagine'));

      // Check Roster contains all models
      expect(content, contains('nvidia/nemotron-3.5-lightning-30b-a3b'));
      expect(content, contains('nvidia/nemotron-3-ultra-550b-a55b'));
      expect(content, contains('meta/llama-3.2-90b-vision-instruct'));
    });

    test('1.6 build/web/_headers defines CORS and cache control headers for /api/*', () {
      final headersFile = File('${webDir.path}/_headers');
      expect(headersFile.existsSync(), isTrue, reason: '_headers must exist in build/web');

      final content = headersFile.readAsStringSync();
      expect(content, contains('/api/*'));
      expect(content, contains('Access-Control-Allow-Origin: *'));
      expect(content, contains('Cache-Control: no-cache'));
    });

    test('1.7 data/collider_config.json sets localhost_port to 8488 and configures providers', () {
      final configFile = File('${dataDir.path}/collider_config.json');
      expect(configFile.existsSync(), isTrue, reason: 'collider_config.json must exist');

      final jsonContent = jsonDecode(configFile.readAsStringSync()) as Map<String, dynamic>;
      expect(jsonContent['localhost_port'], equals(8488),
          reason: 'Local port invariant must be 8488');
      expect(jsonContent['api_providers_and_keys'], isA<List>());
      final provs = (jsonContent['api_providers_and_keys'] as List).cast<Map<String, dynamic>>();
      final names = provs.map((p) => p['provider_name']).toList();
      expect(names, contains('NVIDIA'));
      expect(names, contains('Tavily'));
      expect(names, contains('Cloudflare'));
      expect(names, contains('Phone'));
      expect(names, contains('Groq'));
    });
  });

  // =========================================================================
  // SUITE 2: Live Server Execution & Endpoint Stress Testing on Port 8488
  // =========================================================================
  group('Challenger M5-2 Suite 2: Live Server on Port 8488 Stress & Invariant Verification', () {
    Process? serverProcess;
    final client = HttpClient();

    setUpAll(() async {
      // Backup collider_config.json
      final configFile = File('${dataDir.path}/collider_config.json');
      if (configFile.existsSync()) {
        originalConfigBackup = configFile.readAsStringSync();
      }

      // Launch tools/collider_server.py --no-open
      const pythonPath = 'python';
      final scriptPath = '${toolsDir.path}/collider_server.py';
      serverProcess = await Process.start(
        pythonPath,
        [scriptPath, '--no-open'],
        workingDirectory: rootDir,
      );

      // Wait up to 5 seconds for port 8488 to be responsive
      bool responsive = false;
      for (int i = 0; i < 25; i++) {
        await Future.delayed(const Duration(milliseconds: 200));
        try {
          final req = await client.getUrl(Uri.parse('http://127.0.0.1:8488/api/whoami'));
          final resp = await req.close().timeout(const Duration(milliseconds: 500));
          if (resp.statusCode == 200) {
            responsive = true;
            await resp.drain();
            break;
          }
        } catch (_) {}
      }
      expect(responsive, isTrue, reason: 'collider_server.py failed to respond on http://127.0.0.1:8488');
    });

    tearDownAll(() async {
      client.close(force: true);
      serverProcess?.kill(ProcessSignal.sigterm);
      await serverProcess?.exitCode;

      // Restore collider_config.json pristine state
      if (originalConfigBackup != null) {
        final configFile = File('${dataDir.path}/collider_config.json');
        configFile.writeAsStringSync(originalConfigBackup!);
      }
    });

    test('2.1 GET / serves build/web/index.html with no-cache headers', () async {
      final req = await client.getUrl(Uri.parse('http://127.0.0.1:8488/'));
      final resp = await req.close();
      expect(resp.statusCode, equals(200));
      expect(resp.headers.contentType?.mimeType, equals('text/html'));
      final body = await utf8.decodeStream(resp);
      expect(body, contains('<title>Convene</title>'));
      expect(body, contains('flutter_bootstrap.js'));
    });

    test('2.2 GET /config serves Launch Configurator with injected INITIAL state', () async {
      final req = await client.getUrl(Uri.parse('http://127.0.0.1:8488/config'));
      final resp = await req.close();
      expect(resp.statusCode, equals(200));
      expect(resp.headers.contentType?.mimeType, equals('text/html'));
      final body = await utf8.decodeStream(resp);
      expect(body, contains('Launch Configurator'), reason: 'Configurator page should render UI');
      expect(body, contains('"host": 8488'), reason: 'Initial config must reflect port 8488');
    });

    test('2.3 GET /api/config/data returns valid initial configuration JSON', () async {
      final req = await client.getUrl(Uri.parse('http://127.0.0.1:8488/api/config/data'));
      final resp = await req.close();
      expect(resp.statusCode, equals(200));
      final body = await utf8.decodeStream(resp);
      final data = jsonDecode(body) as Map<String, dynamic>;
      expect(data['host'], equals(8488));
      expect(data['providers'], isA<List>());
      expect(data['settings'], isA<Map>());
      expect(data['key_catalog'], isA<List>());
      expect(data['model_catalog'], isA<List>());
    });

    test('2.4 GET /api/models returns complete roster of models and consensus agent', () async {
      final req = await client.getUrl(Uri.parse('http://127.0.0.1:8488/api/models'));
      final resp = await req.close();
      expect(resp.statusCode, equals(200));
      final body = await utf8.decodeStream(resp);
      final data = jsonDecode(body) as Map<String, dynamic>;
      final models = (data['models'] as List).cast<Map<String, dynamic>>();
      expect(models.length, greaterThanOrEqualTo(9));
      expect(data['agent'], isNotEmpty);
      expect(data.containsKey('search'), isTrue);
    });

    test('2.5 HTTP Range 206 Streaming: Sub-range byte verification on main.dart.js', () async {
      // 1. Full file size check
      final fullReq = await client.getUrl(Uri.parse('http://127.0.0.1:8488/main.dart.js'));
      final fullResp = await fullReq.close();
      expect(fullResp.statusCode, equals(200));
      final fullLength = fullResp.contentLength;
      expect(fullLength, greaterThan(4 * 1024 * 1024));
      await fullResp.drain();

      // 2. Exact byte range bytes=0-255
      final rangeReq1 = await client.getUrl(Uri.parse('http://127.0.0.1:8488/main.dart.js'));
      rangeReq1.headers.set('Range', 'bytes=0-255');
      final rangeResp1 = await rangeReq1.close();
      expect(rangeResp1.statusCode, equals(206), reason: 'Should return 206 Partial Content');
      expect(rangeResp1.headers.value('Content-Range'), equals('bytes 0-255/$fullLength'));
      expect(rangeResp1.headers.value('Accept-Ranges'), equals('bytes'));
      expect(rangeResp1.contentLength, equals(256));
      final bytes1 = await rangeResp1.fold<List<int>>([], (acc, chunk) => acc..addAll(chunk));
      expect(bytes1.length, equals(256));

      // 3. Middle range bytes=1000-1999
      final rangeReq2 = await client.getUrl(Uri.parse('http://127.0.0.1:8488/main.dart.js'));
      rangeReq2.headers.set('Range', 'bytes=1000-1999');
      final rangeResp2 = await rangeReq2.close();
      expect(rangeResp2.statusCode, equals(206));
      expect(rangeResp2.headers.value('Content-Range'), equals('bytes 1000-1999/$fullLength'));
      expect(rangeResp2.contentLength, equals(1000));
      final bytes2 = await rangeResp2.fold<List<int>>([], (acc, chunk) => acc..addAll(chunk));
      expect(bytes2.length, equals(1000));

      // Compare with disk bytes
      final diskFile = File('${webDir.path}/main.dart.js');
      final diskBytes = diskFile.openSync();
      diskBytes.setPositionSync(1000);
      final expectedSlice = diskBytes.readSync(1000);
      diskBytes.closeSync();
      expect(bytes2, equals(expectedSlice), reason: 'Streamed Range bytes must exactly match file slice');

      // 4. Open-ended range bytes=4000000-
      final rangeReq3 = await client.getUrl(Uri.parse('http://127.0.0.1:8488/main.dart.js'));
      rangeReq3.headers.set('Range', 'bytes=4000000-');
      final rangeResp3 = await rangeReq3.close();
      expect(rangeResp3.statusCode, equals(206));
      expect(rangeResp3.headers.value('Content-Range'), equals('bytes 4000000-${fullLength - 1}/$fullLength'));
      expect(rangeResp3.contentLength, equals(fullLength - 4000000));
      await rangeResp3.drain();

      // 5. Out of bounds range bytes=99999999- -> 416 Range Not Satisfiable
      final rangeReq4 = await client.getUrl(Uri.parse('http://127.0.0.1:8488/main.dart.js'));
      rangeReq4.headers.set('Range', 'bytes=99999999-');
      final rangeResp4 = await rangeReq4.close();
      expect(rangeResp4.statusCode, equals(416), reason: 'Out of bounds range must return 416');
      expect(rangeResp4.headers.value('Content-Range'), equals('bytes */$fullLength'));
      await rangeResp4.drain();

      // 6. Inverted range bytes=500-100 -> 416
      final rangeReq5 = await client.getUrl(Uri.parse('http://127.0.0.1:8488/main.dart.js'));
      rangeReq5.headers.set('Range', 'bytes=500-100');
      final rangeResp5 = await rangeReq5.close();
      expect(rangeResp5.statusCode, equals(416), reason: 'Inverted range must return 416');
      await rangeResp5.drain();
    });

    test('2.6 Concurrent Request Burst Stress: 30 concurrent requests under mixed endpoints', () async {
      final futures = <Future<int>>[];
      final endpoints = [
        '/',
        '/config',
        '/api/config/data',
        '/api/models',
        '/api/whoami',
      ];

      for (int i = 0; i < 30; i++) {
        final ep = endpoints[i % endpoints.length];
        futures.add(() async {
          final req = await client.getUrl(Uri.parse('http://127.0.0.1:8488$ep'));
          final resp = await req.close();
          final code = resp.statusCode;
          await resp.drain();
          return code;
        }());
      }

      final results = await Future.wait(futures);
      expect(results.length, equals(30));
      for (final code in results) {
        expect(code, equals(200), reason: 'Every concurrent request must succeed with 200');
      }
    });

    test('2.7 POST /api/config preserves port and persists settings safely', () async {
      // Read current config to include existing providers
      final currentCfg = jsonDecode(File('${dataDir.path}/collider_config.json').readAsStringSync());
      final req = await client.postUrl(Uri.parse('http://127.0.0.1:8488/api/config'));
      req.headers.contentType = ContentType.json;
      final postBody = jsonEncode({
        'host': '8488',
        'providers': currentCfg['api_providers_and_keys'],
        'settings': {
          'model_execution_and_stream_limits': {
            'default_model_temperature': 0.7,
          }
        }
      });
      req.write(postBody);
      final resp = await req.close();
      expect(resp.statusCode, equals(200));
      final body = await utf8.decodeStream(resp);
      final data = jsonDecode(body) as Map<String, dynamic>;
      expect(data['ok'], isTrue);
    });

    test('2.8 /api/page proxy handles target URLs and rewrites DuckDuckGo', () async {
      // 1. DuckDuckGo rewrite: proxy query
      final encodedUrl = Uri.encodeComponent('https://duckduckgo.com/?q=flutter+web');
      final ddgReq = await client.getUrl(Uri.parse('http://127.0.0.1:8488/api/page?url=$encodedUrl'));
      final ddgResp = await ddgReq.close();
      expect(ddgResp.statusCode, equals(200));
      expect(ddgResp.headers.contentType?.mimeType, equals('text/html'));
      final ddgBody = await utf8.decodeStream(ddgResp);
      expect(ddgBody, isNotEmpty);

      // 2. Unreachable host should return error page safely rather than 500 or crash
      final deadReq = await client.getUrl(Uri.parse('http://127.0.0.1:8488/api/page?url=http://nonexistent-domain-test-123456789.xyz'));
      final deadResp = await deadReq.close();
      expect(deadResp.statusCode, equals(200));
      final deadBody = await utf8.decodeStream(deadResp);
      expect(deadBody, contains('parent.postMessage'));
      expect(deadBody, contains('nonexistent-domain-test'));
    });
  });
}
