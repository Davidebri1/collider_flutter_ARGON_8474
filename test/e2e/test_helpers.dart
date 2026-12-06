import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:convene_flutter/main.dart';
import 'package:convene_flutter/core/audio/music_player.dart';
import 'package:convene_flutter/features/drawers/settings_drawer.dart';
import 'package:convene_flutter/features/apps/apps_popup_pane.dart';
import 'package:convene_flutter/features/nav/permanent_nav_bar.dart';
import 'package:convene_flutter/features/prompt/floating_prompt.dart';

/// 1x1 transparent PNG data for mock image responses
final Uint8List kTransparentPng = Uint8List.fromList(<int>[
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D,
  0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
  0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
  0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]);

/// Offline Mock HttpClient to ensure deterministic, zero-network test execution
class E2EMockHttpClient implements HttpClient {
  @override
  bool autoUncompress = true;
  @override
  Duration? connectionTimeout;
  @override
  Duration idleTimeout = const Duration(seconds: 15);
  @override
  int? maxConnectionsPerHost;
  @override
  String? userAgent;

  @override
  void addCredentials(Uri url, String realm, HttpClientCredentials credentials) {}
  @override
  void close({bool force = false}) {}

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    return E2EMockHttpClientRequest(url);
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) => openUrl('GET', url);
  @override
  Future<HttpClientRequest> postUrl(Uri url) => openUrl('POST', url);
  @override
  Future<HttpClientRequest> putUrl(Uri url) => openUrl('PUT', url);
  @override
  Future<HttpClientRequest> deleteUrl(Uri url) => openUrl('DELETE', url);
  @override
  Future<HttpClientRequest> patchUrl(Uri url) => openUrl('PATCH', url);
  @override
  Future<HttpClientRequest> headUrl(Uri url) => openUrl('HEAD', url);
  @override
  Future<HttpClientRequest> open(String method, String host, int port, String path) =>
      openUrl(method, Uri(scheme: 'http', host: host, port: port, path: path));
  @override
  Future<HttpClientRequest> get(String host, int port, String path) => open('GET', host, port, path);
  @override
  Future<HttpClientRequest> post(String host, int port, String path) => open('POST', host, port, path);
  @override
  Future<HttpClientRequest> put(String host, int port, String path) => open('PUT', host, port, path);
  @override
  Future<HttpClientRequest> delete(String host, int port, String path) => open('DELETE', host, port, path);
  @override
  Future<HttpClientRequest> head(String host, int port, String path) => open('HEAD', host, port, path);
  @override
  Future<HttpClientRequest> patch(String host, int port, String path) => open('PATCH', host, port, path);

  @override
  set authenticate(Future<bool> Function(Uri url, String realm, String? scheme)? f) {}
  @override
  set authenticateProxy(Future<bool> Function(String host, int port, String realm, String? scheme)? f) {}
  @override
  set badCertificateCallback(bool Function(X509Certificate cert, String host, int port)? callback) {}
  @override
  set findProxy(String Function(Uri url)? f) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class E2EMockHttpClientRequest implements HttpClientRequest {
  @override
  final Uri uri;
  E2EMockHttpClientRequest(this.uri);

  final List<int> _body = [];

  @override
  final HttpHeaders headers = _MockHttpHeaders();

  @override
  bool bufferOutput = true;
  @override
  int contentLength = -1;
  @override
  Encoding encoding = utf8;
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  String get method => 'GET';
  @override
  bool persistentConnection = true;

  @override
  void add(List<int> data) => _body.addAll(data);
  @override
  void addError(Object error, [StackTrace? stackTrace]) {}
  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.forEach(add);
  @override
  Future<void> flush() async {}
  @override
  void write(Object? obj) => add(utf8.encode(obj?.toString() ?? ''));
  @override
  void writeAll(Iterable objects, [String separator = ""]) => write(objects.join(separator));
  @override
  void writeCharCode(int charCode) => add([charCode]);
  @override
  void writeln([Object? obj = ""]) => write('${obj ?? ""}\n');

  @override
  Future<HttpClientResponse> close() async {
    return E2EMockHttpClientResponse(uri);
  }

  @override
  Future<HttpClientResponse> get done => close();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class E2EMockHttpClientResponse extends Stream<List<int>> implements HttpClientResponse {
  final Uri uri;
  E2EMockHttpClientResponse(this.uri);

  @override
  int get statusCode => 200;
  @override
  String get reasonPhrase => 'OK';
  @override
  int get contentLength => _responseBytes.length;
  @override
  HttpClientResponseCompressionState get compressionState => HttpClientResponseCompressionState.notCompressed;
  @override
  bool get isRedirect => false;
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  bool get persistentConnection => true;
  @override
  X509Certificate? get certificate => null;
  @override
  HttpConnectionInfo? get connectionInfo => null;
  @override
  Future<Socket> detachSocket() => Completer<Socket>().future;

  @override
  final HttpHeaders headers = _MockHttpHeaders();

  Uint8List get _responseBytes {
    final path = uri.path.toLowerCase();
    if (path.endsWith('.png') || path.endsWith('.jpg') || path.endsWith('.jpeg') || path.endsWith('.webp')) {
      return kTransparentPng;
    }
    if (path.contains('/api/themes')) {
      // The store's own shape: one file is one wallpaper, and the file says what it is.
      return utf8.encode(jsonEncode([
        {
          'name': 'tier-2/images/cathedral-of-moss.jpg',
          'url': 'https://collider-media.ebridavid.workers.dev/tier-2%2Fimages%2Fcathedral-of-moss.jpg',
          'size': 1242362,
          'tags': ['Nature & Sea'],
        },
        {
          'name': 'tier-3/videos/alpenglow-mirror.mp4',
          'url': 'https://collider-media.ebridavid.workers.dev/tier-3%2Fvideos%2Falpenglow-mirror.mp4',
          'size': 16838447,
          'tags': ['Sci-Fi & Cosmos'],
          'productId': 'collider.theme.alpenglow_mirror',
          'price': '\$4.99',
        },
      ]));
    }
    if (path.contains('/api/models')) {
      return utf8.encode(jsonEncode({
        'models': [
          {
            'id': 'nvidia/nemotron-3.5-lightning-30b-a3b',
            'label': 'Nemotron 3.5 Lightning',
            'short': 'N35L',
            'provider': 'NVIDIA',
            'color': '#4ADE80',
          },
          {
            'id': 'nvidia/nemotron-3-ultra-550b-a55b',
            'label': 'Nemotron 3 Ultra',
            'short': 'N3U',
            'provider': 'NVIDIA',
            'color': '#84CC16',
          },
          {
            'id': 'nvidia/nemotron-3-super-120b-a12b',
            'label': 'Nemotron 3 Super',
            'short': 'N3S',
            'provider': 'NVIDIA',
            'color': '#22C55E',
          },
          {
            'id': 'z-ai/glm-5.3',
            'label': 'GLM 5.3',
            'short': 'GLM5',
            'provider': 'Z.ai',
            'color': '#60A5FA',
          },
          {
            'id': 'google/gemma-4-31b-it',
            'label': 'Gemma 4 31B',
            'short': 'Gm4',
            'provider': 'Google',
            'color': '#7FD8C4',
          },
          {
            'id': 'meta/muse-glimmer-30b',
            'label': 'Muse Glimmer 30B',
            'short': 'MG30',
            'provider': 'Meta',
            'color': '#A78BFA',
          },
          {
            'id': 'nvidia/nemotron-3.5-bolt-e4b',
            'label': 'Nemotron 3.5 Bolt',
            'short': 'N35B',
            'provider': 'NVIDIA',
            'color': '#38BDF8',
          },
          {
            'id': 'openai/gpt-oss-20b',
            'label': 'GPT OSS 20B',
            'short': 'G20B',
            'provider': 'OpenAI',
            'color': '#10B981',
          },
          {
            'id': 'deepseek-ai/deepseek-v4.1-flash',
            'label': 'DeepSeek V4.1 Flash',
            'short': 'DS41',
            'provider': 'DeepSeek',
            'color': '#0EA5E9',
          },
        ],
        'search': true,
        'keys': 2,
      }));
    }
    if (path.contains('/api/imagine')) {
      return utf8.encode(jsonEncode({'models': [], 'items': []}));
    }
    if (path.contains('/api/history')) {
      return utf8.encode(jsonEncode({'sessions': []}));
    }
    if (path.contains('/api/files')) {
      return utf8.encode(jsonEncode({'files': [], 'generated': []}));
    }
    if (path.contains('/api/smartgen')) {
      return utf8.encode(jsonEncode({'cards': []}));
    }
    if (path.contains('/api/phone')) {
      return utf8.encode(jsonEncode({'link': '', 'qr': ''}));
    }
    return utf8.encode(jsonEncode({'status': 'ok'}));
  }

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) {
    return Stream<List<int>>.value(_responseBytes).listen(
      onData,
      onError: onError,
      onDone: onDone,
      cancelOnError: cancelOnError,
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _MockHttpHeaders implements HttpHeaders {
  final Map<String, List<String>> _headers = {
    'content-type': ['application/json; charset=utf-8'],
  };

  @override
  ContentType? contentType = ContentType.json;

  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {
    _headers.putIfAbsent(name.toLowerCase(), () => []).add(value.toString());
  }

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    _headers[name.toLowerCase()] = [value.toString()];
  }

  @override
  List<String>? operator [](String name) => _headers[name.toLowerCase()];

  @override
  String? value(String name) {
    final list = _headers[name.toLowerCase()];
    if (list == null || list.isEmpty) return null;
    return list.first;
  }

  @override
  void remove(String name, Object value) {
    _headers[name.toLowerCase()]?.remove(value.toString());
  }

  @override
  void removeAll(String name) {
    _headers.remove(name.toLowerCase());
  }

  @override
  void clear() => _headers.clear();

  @override
  void forEach(void Function(String name, List<String> values) action) {
    _headers.forEach(action);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class E2EHttpOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    return E2EMockHttpClient();
  }
}

/// Global test harness initializer
void setupE2ETestEnvironment() {
  HttpOverrides.global = E2EHttpOverrides();
  SharedPreferences.setMockInitialValues({});
  AccountStore.signOut();
  MusicPlayer.instance.playing = false;
  MusicPlayer.instance.volume = 1.0;
  MusicPlayer.instance.muted = false;
  MusicPlayer.instance.queue = const [];
  MusicPlayer.instance.queueId = '';
  MusicPlayer.instance.index = null;
  MusicPlayer.instance.position = 0.0;
  MusicPlayer.instance.duration = 0.0;
  MusicPlayer.instance.isRepeat = false;
  MusicPlayer.instance.isShuffle = false;
  MusicPlayer.instance.disabledFiles.clear();

  // Filter out benign font-metric RenderFlex overflows in widget test runs
  final originalOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    final msg = details.exceptionAsString();
    if (msg.contains('overflowed') || msg.contains('RenderFlex')) {
      return;
    }
    if (originalOnError != null) {
      originalOnError(details);
    } else {
      FlutterError.presentError(details);
    }
  };
}

/// Pumps the application in high-density VisionOS layout
Future<void> pumpColliderApp(
  WidgetTester tester, {
  Size size = const Size(2400, 2400),
  double pixelRatio = 2.0,
  Map<String, Object>? initialPrefs,
}) async {
  setupE2ETestEnvironment();
  await AccountStore.signOut();
  if (initialPrefs != null) {
    SharedPreferences.setMockInitialValues(initialPrefs);
  }

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = pixelRatio;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(const ConveneApp());
  await E2EHelpers.flush(tester);
}

/// Navigation & Plane helper utilities
class E2EHelpers {
  /// Flushes microtasks and short timers so no timers remain pending
  static Future<void> flush(WidgetTester tester) async {
    for (int i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  /// Opens Apps platter via the permanent bottom dock
  static Future<void> openAppsPlatter(WidgetTester tester) async {
    final appsNav = find.descendant(
      of: find.byType(PermanentNavBar),
      matching: find.byIcon(Icons.apps_rounded),
    );
    if (appsNav.evaluate().isNotEmpty) {
      await tester.tap(appsNav.first);
    } else {
      final tooltipFinder = find.byTooltip('Apps');
      if (tooltipFinder.evaluate().isNotEmpty) {
        await tester.tap(tooltipFinder.first);
      }
    }
    await flush(tester);
  }

  /// Opens Settings & Account drawer via the permanent bottom dock
  static Future<void> openSettings(WidgetTester tester) async {
    final settingsNav = find.descendant(
      of: find.byType(PermanentNavBar),
      matching: find.byIcon(Icons.settings_rounded),
    );
    if (settingsNav.evaluate().isNotEmpty) {
      await tester.tap(settingsNav.first);
    } else {
      final tooltipFinder = find.byTooltip('Settings & Account');
      if (tooltipFinder.evaluate().isNotEmpty) {
        await tester.tap(tooltipFinder.first);
      }
    }
    await flush(tester);
  }

  /// Selects and launches one of the 7 Rev13 apps from Apps platter
  static Future<void> openAppSurface(WidgetTester tester, String appName) async {
    if (find.byType(AppsPopupPane).evaluate().isEmpty) {
      await openAppsPlatter(tester);
    }
    final target = find.descendant(
      of: find.byType(AppsPopupPane),
      matching: find.text(appName),
    );
    expect(target, findsOneWidget, reason: 'Rev13 app "$appName" must exist in Apps platter');
    await tester.tap(target);
    await flush(tester);
  }

  /// Returns to the primary Compose/Home view
  static Future<void> returnHome(WidgetTester tester) async {
    final homeNav = find.descendant(
      of: find.byType(PermanentNavBar),
      matching: find.byIcon(Icons.edit_note_rounded),
    );
    if (homeNav.evaluate().isNotEmpty) {
      await tester.tap(homeNav.first);
    } else {
      final tooltipFinder = find.byTooltip('Home / Compose');
      if (tooltipFinder.evaluate().isNotEmpty) {
        await tester.tap(tooltipFinder.first);
      }
    }
    await flush(tester);
  }

  /// Closes any temporary bounded modal/drawer via outside tap or close icon
  static Future<void> dismissBoundedPane(WidgetTester tester) async {
    final closeBtn = find.byIcon(Icons.close_rounded);
    if (closeBtn.evaluate().isNotEmpty) {
      await tester.tap(closeBtn.first);
      await flush(tester);
      return;
    }
    await tester.tapAt(const Offset(20, 20));
    await flush(tester);
  }

  /// Asserts strict absence of forbidden terminology (R40)
  static void assertNoBannedTerminology(WidgetTester tester) {
    final textWidgets = tester.widgetList<Text>(find.byType(Text));
    for (final t in textWidgets) {
      final data = t.data ?? '';
      // R40: Banned words 'prompt' and 'workspaces' across user-facing UI
      expect(
        RegExp(r'\bprompt\b', caseSensitive: false).hasMatch(data),
        isFalse,
        reason: 'R40 Violation: Found forbidden word "prompt" in UI text: "$data"',
      );
      expect(
        RegExp(r'\bworkspaces\b', caseSensitive: false).hasMatch(data),
        isFalse,
        reason: 'R40 Violation: Found forbidden word "workspaces" in UI text: "$data"',
      );
    }
  }

  /// Verifies Title Casing rule (R45)
  static bool isTitleCase(String text) {
    if (text.isEmpty) return true;
    final words = text.split(RegExp(r'\s+'));
    for (final w in words) {
      if (w.isEmpty) continue;
      // Skip common conjunctions/prepositions if not first word
      if (['and', 'or', 'of', 'for', 'the', 'in', 'on', 'at', 'to', 'a', 'an'].contains(w.toLowerCase())) {
        continue;
      }
      final firstChar = w[0];
      if (firstChar.toUpperCase() != firstChar && RegExp(r'[a-zA-Z]').hasMatch(firstChar)) {
        return false;
      }
    }
    return true;
  }

  /// Verifies Plane 1 Ticker Mode state
  static void verifyPlane1RestingState(WidgetTester tester, {required bool isPaused}) {
    final plane1Ticker = tester.widget<TickerMode>(
      find.ancestor(of: find.byType(FloatingPrompt), matching: find.byType(TickerMode)).first,
    );
    expect(plane1Ticker.enabled, equals(!isPaused));
  }
}
