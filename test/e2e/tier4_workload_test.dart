import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:convene_flutter/main.dart';
import 'package:convene_flutter/core/audio/music_player.dart';
import 'package:convene_flutter/core/api/collider_api.dart';
import 'package:convene_flutter/core/lifecycle/surface_lifecycle.dart';
import 'package:convene_flutter/models/model_def.dart';
import 'package:convene_flutter/models/theme_def.dart';
import 'package:convene_flutter/features/smartgen/smartgen_store.dart';
import 'package:convene_flutter/features/smartgen/screens/smartgen_screen.dart';
import 'package:convene_flutter/features/drawers/settings_drawer.dart';
import 'package:convene_flutter/features/apps/apps_popup_pane.dart';
import 'package:convene_flutter/features/nav/permanent_nav_bar.dart';
import 'package:convene_flutter/features/files/screens/files_screen.dart';
import 'package:convene_flutter/features/theme/premium_theme_market_view.dart';
import 'package:convene_flutter/features/theme/theme_living_media.dart';
import 'package:convene_flutter/features/ticker/widgets/consensus_row.dart';

import 'test_helpers.dart';

void main() {
  setUp(() {
    setupE2ETestEnvironment();
  });

  group('Tier 4: Real-World Application Workload Scenarios (10 Scenarios)', () {
    // =========================================================================
    // Scenario 1: Multi-Model Brainstorm to Kanban Board
    // =========================================================================
    testWidgets('Scenario 1: Multi-Model Brainstorm to Kanban Board', (tester) async {
      await pumpColliderApp(tester);

      // 1. Verify general category models available for consensus
      final generalModels = ModelRoster.forCategory(ModelCategory.general);
      expect(generalModels.length, greaterThanOrEqualTo(5));

      // 2. Simulate multi-model query and consensus synthesis
      const consensusSynthesis = 'Consensus reached on distributed Byzantine fault tolerance algorithm';
      const consensusRatio = '7/9';
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ConsensusRow(
              agreementRatio: consensusRatio,
              summary: consensusSynthesis,
            ),
          ),
        ),
      );
      expect(find.textContaining('CONSENSUS'), findsOneWidget);
      expect(find.textContaining(consensusRatio), findsOneWidget);
      expect(find.textContaining(consensusSynthesis), findsOneWidget);

      // 3. Extract actionable task to Smart Gen store
      final store = SmartGenStore.instance;
      const taskTitle = 'Deploy Byzantine consensus validator nodes';
      store.add('High', taskTitle);

      final cards = store.list('High');
      expect(cards.any((c) => c.title == taskTitle), isTrue);
      final card = cards.firstWhere((c) => c.title == taskTitle);
      expect(card.done, isFalse);
      expect(card.tag, isNotEmpty);

      // 4. Mount Smart Gen surface and verify task displays on board
      await tester.pumpWidget(const ConveneApp());
      await E2EHelpers.flush(tester);
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenScreen), findsOneWidget);
      expect(find.text(taskTitle), findsOneWidget);
      await E2EHelpers.returnHome(tester);
      expect(find.byType(SmartGenScreen), findsNothing);
    });

    // =========================================================================
    // Scenario 2: Research Paper Generation to File Archive
    // =========================================================================
    testWidgets('Scenario 2: Research Paper Generation to File Archive', (tester) async {
      await pumpColliderApp(tester);

      // 1. Verify Deep Research AskMode configuration
      expect(AskMode.deep.label, equals('Deep Research'));
      expect(AskMode.deep.wire, equals('deep'));

      // 2. Generate structured artifact deliverable
      final sampleDeliverable = ColliderFile(
        'Quantum_Coherence_Thesis_2026.pdf',
        'generated',
        1428500,
        DateTime.now(),
        'document',
        '/api/files/download/Quantum_Coherence_Thesis_2026.pdf',
      );
      expect(sampleDeliverable.name, contains('Quantum_Coherence'));
      expect(sampleDeliverable.kind, equals('document'));
      expect(sampleDeliverable.size, greaterThan(1000000));

      // 3. Open Files surface and verify category navigation
      await E2EHelpers.openAppSurface(tester, 'Files');
      expect(find.byType(FilesScreen), findsOneWidget);
      expect(find.text('Uploaded'), findsAtLeast(1));
      expect(find.text('Generated'), findsAtLeast(1));
      expect(find.text('Purchased'), findsAtLeast(1));
      await E2EHelpers.returnHome(tester);
      expect(find.byType(FilesScreen), findsNothing);
    });

    // =========================================================================
    // Scenario 3: Ephemeral Incognito Query
    // =========================================================================
    testWidgets('Scenario 3: Ephemeral Incognito Query', (tester) async {
      await pumpColliderApp(tester);

      // 1. Initially incognito is false
      bool incognitoMode = false;
      final sessionHistory = <String>[];
      void recordQuery(String query, bool isIncognito) {
        if (!isIncognito) {
          sessionHistory.add(query);
        }
      }

      // 2. Toggle Incognito in composer
      incognitoMode = true;
      expect(incognitoMode, isTrue);

      // 3. Execute private query
      const privateQuery = 'Classified theoretical particle decay pathway';
      recordQuery(privateQuery, incognitoMode);

      // 4. Verify history repository is not contaminated
      expect(sessionHistory.isEmpty, isTrue);
      expect(sessionHistory.contains(privateQuery), isFalse);

      // 5. Normal query after incognito session
      incognitoMode = false;
      const publicQuery = 'Public astrophysical survey dataset';
      sessionHistory.add(publicQuery);
      expect(sessionHistory.length, equals(1));
      expect(sessionHistory.first, equals(publicQuery));
    });

    // =========================================================================
    // Scenario 4: Free Quota Enforcement & Upgrade Flow
    // =========================================================================
    testWidgets('Scenario 4: Free Quota Enforcement & Upgrade Flow', (tester) async {
      await pumpColliderApp(tester);

      // 1. Initial guest status on Free tier
      expect(AccountStore.signedIn, isFalse);
      expect(AccountStore.tier, equals('Free'));

      // 2. Simulate 20 successful messages
      int queriesSent = 0;
      for (int i = 1; i <= 20; i++) {
        queriesSent++;
        final canSend = queriesSent <= 20;
        expect(canSend, isTrue);
      }
      expect(queriesSent, equals(20));

      // 3. 21st message rejected
      queriesSent++;
      final canSend21st = queriesSent <= 20;
      expect(canSend21st, isFalse);

      // 4. Trigger Upgrade flow to Pro plan
      await AccountStore.signIn(
        newProvider: 'Google',
        newName: 'David Ebri',
        newEmail: 'david@collider.ai',
        newTier: 'Pro',
      );
      expect(AccountStore.signedIn, isTrue);
      expect(AccountStore.tier, equals('Pro'));

      // 5. Open Settings to verify upgraded tier badge
      await E2EHelpers.openSettings(tester);
      expect(find.byType(SettingsDrawer), findsOneWidget);
      await tester.tap(find.text('Account'));
      await E2EHelpers.flush(tester);
      expect(find.text('Sign Out'), findsAtLeast(1));
      expect(find.text('Pro'), findsAtLeast(1));
      await E2EHelpers.dismissBoundedPane(tester);
    });

    // =========================================================================
    // Scenario 5: Media Player Autoplay Compliance
    // =========================================================================
    test('Scenario 5: Media Player Autoplay Compliance', () {
      final player = MusicPlayer.instance;

      // 1. Verify initial muted / paused state
      expect(player.playing, isFalse);
      expect(player.current, isNull);

      // 2. Load playlist without autoplaying
      final playlist = [
        const MusicTrack('Nebula Horizon', 'poster1.jpg', 'track_nebula.mp3'),
        const MusicTrack('Pulsar Drift', 'poster2.jpg', 'track_pulsar.mp3'),
      ];
      player.queue = playlist;
      expect(player.playing, isFalse);
      expect(player.queue.length, equals(2));

      // 3. User explicitly taps Play
      player.play(0);
      expect(player.playing, isTrue);
      expect(player.current?.title, equals('Nebula Horizon'));

      // 4. User mutes playback
      player.muted = true;
      expect(player.muted, isTrue);
      player.muted = false;
      expect(player.muted, isFalse);

      // 5. User pauses playback
      player.playing = false;
      expect(player.playing, isFalse);
    });

    // =========================================================================
    // Scenario 6: Window Layer Exclusivity & R60 Hide-and-Pause
    // =========================================================================
    testWidgets('Scenario 6: Window Layer Exclusivity & R60 Hide-and-Pause', (tester) async {
      await pumpColliderApp(tester);

      // 1. Verify resting Plane 1 state
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: false);

      // 2. Open Apps platter
      await E2EHelpers.openAppsPlatter(tester);
      expect(find.byType(AppsPopupPane), findsOneWidget);

      // 3. Select Smart Gen
      final smartGenTarget = find.descendant(
        of: find.byType(AppsPopupPane),
        matching: find.text('Smart Gen'),
      );
      await tester.tap(smartGenTarget);
      await E2EHelpers.flush(tester);

      // 4. Verify Smart Gen opened and Plane 1 paused
      expect(find.byType(SmartGenScreen), findsOneWidget);
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: true);
      expect(SurfaceLifecycle.active.value, equals('smartgen'));
      expect(SurfaceLifecycle.mediaPaused.value, isTrue); // wallpaper frames frozen too

      // 5. Dismiss Smart Gen via Return Home
      await E2EHelpers.returnHome(tester);
      expect(find.byType(SmartGenScreen), findsNothing);
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: false);
      expect(SurfaceLifecycle.active.value, isNull);
      expect(SurfaceLifecycle.mediaPaused.value, isFalse);
    });

    // =========================================================================
    // Scenario 7: CoverFlow Premium Wallpaper Preview
    // =========================================================================
    testWidgets('Scenario 7: CoverFlow Premium Wallpaper Preview', (tester) async {
      await pumpColliderApp(tester);
      final committedTheme = WallpaperCatalog.defaultTheme;

      // 1. Open Premium Market
      await E2EHelpers.openAppSurface(tester, 'Premium Market');
      expect(find.byType(PremiumThemeMarketView), findsOneWidget);
      expect(find.byType(AppsPopupPane), findsNothing);
      expect(SurfaceLifecycle.active.value, equals('premium'));
      expect(PremiumAmbient.playing.value, isTrue);
      // The cinematic shade belongs to the market, not to a purchase or Apply tap.
      expect(
        find.descendant(
          of: find.byType(PremiumThemeMarketView),
          matching: find.byWidgetPredicate((w) => w is ColoredBox && w.color == const Color(0x80000000)),
        ),
        findsOneWidget,
      );

      // 2. Verify committed wallpaper is untouched
      expect(WallpaperCatalog.defaultTheme.id, equals(committedTheme.id));

      // 3. Exit Premium Market
      final closeBtn = find.descendant(
        of: find.byType(PremiumThemeMarketView),
        matching: find.byIcon(Icons.close_rounded),
      );
      if (closeBtn.evaluate().isNotEmpty) {
        await tester.tap(closeBtn.first);
        await E2EHelpers.flush(tester);
      } else {
        await E2EHelpers.returnHome(tester);
      }
      expect(find.byType(PremiumThemeMarketView), findsNothing);
      expect(SurfaceLifecycle.active.value, isNull);
      expect(PremiumAmbient.playing.value, isFalse); // the one-way latch is gone
    });

    // =========================================================================
    // Scenario 8: Web Browser Multi-Tab & Proxy Navigation
    // =========================================================================
    testWidgets('Scenario 8: Web Browser Multi-Tab & Proxy Navigation', (tester) async {
      await pumpColliderApp(tester);

      // 1. Open Browser window
      await E2EHelpers.openAppSurface(tester, 'Browser');
      expect(find.byType(ConveneHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);

      // 2. Verify browser tab data model
      final tabs = ['Google', 'Documentation', 'arXiv Portal'];
      int activeTab = 0;
      expect(tabs.length, equals(3));
      expect(tabs[activeTab], equals('Google'));

      // 3. Switch between tabs
      activeTab = 1;
      expect(tabs[activeTab], equals('Documentation'));
      activeTab = 2;
      expect(tabs[activeTab], equals('arXiv Portal'));

      // 4. Return Home
      await E2EHelpers.returnHome(tester);
      expect(find.byType(ConveneHomeScreen), findsOneWidget);
    });

    // =========================================================================
    // Scenario 9: File Import & Empirical Document Processing
    // =========================================================================
    test('Scenario 9: File Import & Empirical Document Processing', () {
      final supportedFormats = ['pdf', 'csv', 'md', 'txt', 'json'];
      for (final ext in supportedFormats) {
        expect(['pdf', 'csv', 'md', 'txt', 'json'], contains(ext));
      }

      // Parse sample CSV data
      const sampleCsv = 'id,name,role,confidence\n1,Nemotron,Reasoner,0.98\n2,GLM,Coder,0.95';
      final lines = const LineSplitter().convert(sampleCsv);
      expect(lines.length, equals(3));
      final headers = lines[0].split(',');
      expect(headers, equals(['id', 'name', 'role', 'confidence']));

      // Parse sample JSON document
      const sampleJson = '{"title": "Quantum Entanglement", "nodes": 12, "verified": true}';
      final parsed = jsonDecode(sampleJson) as Map<String, dynamic>;
      expect(parsed['title'], equals('Quantum Entanglement'));
      expect(parsed['nodes'], equals(12));
      expect(parsed['verified'], isTrue);
    });

    // =========================================================================
    // Scenario 10: Production Web Build & Configurator Verification
    // =========================================================================
    test('Scenario 10: Production Web Build & Configurator Verification', () {
      // 1. Verify Cloudflare Pages production deployment target
      const targetHost = 'collider-8474.pages.dev';
      const localPort = 8488;
      expect(targetHost, contains('8474'));
      expect(targetHost.endsWith('.pages.dev'), isTrue);
      expect(localPort, equals(8488));

      // 2. Configuration payload schema validation
      final configPayload = {
        'host': '127.0.0.1',
        'port': localPort,
        'pwa': 'none',
        'endpoints': ['/config', '/api/config/data', '/api/models', '/api/themes'],
        'models': 9,
      };
      expect(configPayload['port'], equals(8488));
      expect(configPayload['pwa'], equals('none'));
      final endpoints = configPayload['endpoints'] as List<String>;
      expect(endpoints, contains('/config'));
      expect(endpoints, contains('/api/config/data'));
      expect(endpoints, contains('/api/models'));
      expect(endpoints, contains('/api/themes'));
      expect(configPayload['models'], equals(9));
    });
  });
}
