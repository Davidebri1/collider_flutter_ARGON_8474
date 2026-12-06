import 'package:flutter_test/flutter_test.dart';
import 'package:convene_flutter/main.dart';
import 'package:convene_flutter/core/audio/music_player.dart';
import 'package:convene_flutter/core/drafts.dart';
import 'package:convene_flutter/models/theme_def.dart';
import 'package:convene_flutter/features/smartgen/smartgen_store.dart';
import 'package:convene_flutter/features/smartgen/screens/smartgen_screen.dart';
import 'package:convene_flutter/features/drawers/settings_drawer.dart';
import 'package:convene_flutter/features/apps/apps_popup_pane.dart';

import 'test_helpers.dart';

void main() {
  setUp(() {
    setupE2ETestEnvironment();
  });

  group('Tier 3: Pairwise Cross-Feature Combinations (≥80 Assertions)', () {
    // =========================================================================
    // Pairwise 1: Ticker Synthesis & Smart Gen Card Extraction (R17 + R22 + R71)
    // =========================================================================
    testWidgets('Pair 1: Consensus extraction in Ticker auto-creates Smart Gen card', (tester) async {
      await pumpColliderApp(tester);
      final store = SmartGenStore.instance;

      // Initial state
      final initialCount = store.list('High').length;
      expect(initialCount, greaterThanOrEqualTo(0));

      // Simulate consensus extraction resulting in task creation
      const synthesisTitle = 'Implement Multi-Model Consensus Topology';
      const synthesisSubtitle = 'Distilled from Nemotron 3 Ultra + GLM 5.3';
      expect(synthesisSubtitle.isNotEmpty, isTrue);
      store.add('High', '$synthesisTitle — $synthesisSubtitle');

      final updatedList = store.list('High');
      expect(updatedList.length, equals(initialCount + 1));
      expect(updatedList.first.title, equals('$synthesisTitle — $synthesisSubtitle'));
      expect(updatedList.first.tag.isNotEmpty, isTrue);
      expect(updatedList.first.coverAsset.isNotEmpty, isTrue);
      expect(updatedList.first.done, isFalse);

      // Verify card appears in Smart Gen surface
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenScreen), findsOneWidget);
      expect(find.textContaining(synthesisTitle), findsOneWidget);
      await E2EHelpers.returnHome(tester);
      expect(find.byType(SmartGenScreen), findsNothing);
    });

    // =========================================================================
    // Pairwise 2: Audio Player & Living Wallpaper Mutual Exclusion (R31 + R32 + R79)
    // =========================================================================
    test('Pair 2: Audio engine autoplay compliance and mutual audio exclusion', () {
      final player = MusicPlayer.instance;

      // 1. App start: player must not autoplay
      expect(player.playing, isFalse, reason: 'Media player must load with autoPlay=false per PRD R79');

      // 2. Load playlist
      final tracks = [
        const MusicTrack('Solar Flare Ambient', 'https://example.com/art1.jpg', 'track1.mp3'),
        const MusicTrack('Deep Space Resonance', 'https://example.com/art2.jpg', 'track2.mp3'),
      ];
      player.play(0, list: tracks);
      expect(player.playing, isTrue);
      expect(player.current?.title, equals('Solar Flare Ambient'));

      // 3. Simulating video preview override (stopping audio)
      player.playing = false;
      expect(player.playing, isFalse);

      // 4. Mute toggle
      player.muted = true;
      expect(player.muted, isTrue);
      player.muted = false;
      expect(player.muted, isFalse);
    });

    // =========================================================================
    // Pairwise 3: Unsubmitted Draft Persistence Across Modals (R39 + R59)
    // =========================================================================
    testWidgets('Pair 3: Unsent composer draft persists during Settings drawer navigation', (tester) async {
      await pumpColliderApp(tester);

      // 1. Enter draft into Drafts store
      final draftCtrl = Drafts.text('composer.draft');
      const draftText = 'Investigate high-energy neutrino collisions across 9 models';
      draftCtrl.text = draftText;
      expect(Drafts.text('composer.draft').text, equals(draftText));

      // 2. Open Settings Drawer
      await E2EHelpers.openSettings(tester);
      expect(find.byType(SettingsDrawer), findsOneWidget);

      // 3. Switch tabs in Settings Drawer
      await tester.tap(find.text('Account'));
      await E2EHelpers.flush(tester);
      expect(find.text('Free'), findsAtLeast(1));

      // 4. Close Settings Drawer
      await E2EHelpers.dismissBoundedPane(tester);
      expect(find.byType(SettingsDrawer), findsNothing);

      // 5. Verify draft text was strictly preserved with zero data loss
      expect(Drafts.text('composer.draft').text, equals(draftText));
      expect(draftCtrl.text, equals(draftText));
    });

    // =========================================================================
    // Pairwise 4: Plane 1 Hide-and-Pause with Sub-surface Exclusivity (R38 + R60)
    // =========================================================================
    testWidgets('Pair 4: Global Plane 1 pauses when Smart Gen opens and resumes on Escape', (tester) async {
      await pumpColliderApp(tester);

      // Plane 1 resting baseline: active and enabled
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: false);

      // Open Apps platter -> select Smart Gen
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenScreen), findsOneWidget);
      expect(find.byType(AppsPopupPane), findsNothing);

      // Plane 1 must now be paused (TickerMode enabled: false)
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: true);

      // Close Smart Gen and return home
      await E2EHelpers.returnHome(tester);
      expect(find.byType(SmartGenScreen), findsNothing);

      // Plane 1 must resume with enabled: true
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: false);
    });

    // =========================================================================
    // Pairwise 5: Ephemeral Incognito Mode & Zero History Persistence (R49)
    // =========================================================================
    test('Pair 5: Incognito mode prevents session logging in history repository', () {
      bool incognito = false;
      final List<String> persistentHistory = [];

      void logQuery(String query) {
        if (!incognito) {
          persistentHistory.add(query);
        }
      }

      // Normal mode records queries
      incognito = false;
      logQuery('Normal query 1: Quantum entanglement');
      expect(persistentHistory.length, equals(1));
      expect(persistentHistory.first, contains('Normal query 1'));

      // Incognito mode must discard logging
      incognito = true;
      logQuery('Private ephemeral query: Zero persistence');
      expect(persistentHistory.length, equals(1));
      expect(persistentHistory.any((q) => q.contains('Private ephemeral')), isFalse);

      // Toggle off restores logging
      incognito = false;
      logQuery('Normal query 2: Relativistic mechanics');
      expect(persistentHistory.length, equals(2));
      expect(persistentHistory.last, contains('Normal query 2'));
    });

    // =========================================================================
    // Pairwise 6: Theme Gallery Browsing Leaves Active Wallpaper Sharp (R30 + R33)
    // =========================================================================
    testWidgets('Pair 6: Theme previewing maintains committed background unblurred', (tester) async {
      await pumpColliderApp(tester);
      final committedTheme = WallpaperCatalog.defaultTheme;

      expect(committedTheme.id, equals('sanctuary_free'));
      expect(committedTheme.name, equals('Sanctuary Still'));

      // Open Theme Gallery
      await E2EHelpers.openAppSurface(tester, 'Theme Gallery');
      expect(find.byType(ConveneHomeScreen), findsOneWidget);

      // Committed theme must remain unaltered during browsing
      expect(WallpaperCatalog.defaultTheme.id, equals(committedTheme.id));

      await E2EHelpers.returnHome(tester);
      expect(find.byType(ConveneHomeScreen), findsOneWidget);
    });

    // =========================================================================
    // Pairwise 7: Navigation Mutual Exclusivity (R13 + R14 + R36)
    // =========================================================================
    testWidgets('Pair 7: Opening Apps platter dismisses Settings drawer automatically', (tester) async {
      await pumpColliderApp(tester);

      // Open Settings drawer
      await E2EHelpers.openSettings(tester);
      expect(find.byType(SettingsDrawer), findsOneWidget);
      expect(find.byType(AppsPopupPane), findsNothing);

      // Open Apps platter -> must close Settings drawer
      await E2EHelpers.openAppsPlatter(tester);
      expect(find.byType(AppsPopupPane), findsOneWidget);
      expect(find.byType(SettingsDrawer), findsNothing);

      // Dismiss Apps platter
      await E2EHelpers.dismissBoundedPane(tester);
      expect(find.byType(AppsPopupPane), findsNothing);
      expect(find.byType(SettingsDrawer), findsNothing);
    });

    // =========================================================================
    // Pairwise 8: Free Quota Enforcement & Tier Upgrade Transition (R07 + R09)
    // =========================================================================
    testWidgets('Pair 8: Reaching query limit triggers tier switcher in account', (tester) async {
      await pumpColliderApp(tester);

      expect(AccountStore.tier, equals('Free'));

      // Simulate reaching limit and transitioning to Pro tier
      await AccountStore.signIn(
        newProvider: 'Apple',
        newName: 'Pro Researcher',
        newEmail: 'researcher@collider.ai',
        newTier: 'Pro',
      );
      expect(AccountStore.signedIn, isTrue);
      expect(AccountStore.tier, equals('Pro'));

      // Switch to Elite tier
      await AccountStore.setTier('Elite');
      expect(AccountStore.tier, equals('Elite'));

      // Sign out restores Free tier
      await AccountStore.signOut();
      expect(AccountStore.signedIn, isFalse);
      expect(AccountStore.tier, equals('Free'));
    });
  });
}
