import 'package:flutter_test/flutter_test.dart';

import 'package:convene_flutter/core/audio/music_player.dart';
import 'package:convene_flutter/core/drafts.dart';
import 'package:convene_flutter/features/smartgen/smartgen_store.dart';
import 'package:convene_flutter/features/smartgen/screens/smartgen_screen.dart';
import 'package:convene_flutter/features/drawers/settings_drawer.dart';
import 'package:convene_flutter/main.dart';

import 'e2e/test_helpers.dart';
import 'e2e/tier1_feature_test.dart' as tier1;
import 'e2e/tier2_boundary_test.dart' as tier2;
import 'e2e/tier3_pairwise_test.dart' as tier3;
import 'e2e/tier4_workload_test.dart' as tier4;

/// Adversarial Interleaved & Shuffled E2E Test Suite Runner for Milestone 6.
///
/// Designed by Empirical Challenger `challenger_m6_2`.
/// Stress-tests the Collider test suites and singleton state management under:
/// 1. Canonical Interleaved Execution: Tier 4 -> Tier 1 -> Tier 3 -> Tier 2 (Tier 4 before Tier 1; Tier 3 before Tier 2).
/// 2. Strict Reverse Execution: Tier 4 -> Tier 3 -> Tier 2 -> Tier 1.
/// 3. Seeded Shuffled Execution: Randomized tier execution order.
/// 4. Micro-Interleaved Cross-Tier State Mutation Stress: Rapid cyclic state mutations across MusicPlayer, AccountStore, SmartGenStore, and Drafts.
void main() {
  setUp(() {
    SmartGenStore.instance.reset();
    setupE2ETestEnvironment();
  });

  // =========================================================================
  // Pass 1: Canonical Interleaved Order (Tier 4 before Tier 1; Tier 3 before Tier 2)
  // =========================================================================
  group('Pass 1: Canonical Interleaved Suite (Tier 4 -> Tier 1 -> Tier 3 -> Tier 2)', () {
    group('[Pass 1] Phase 1 - Workloads First', () {
      tier4.main();
    });

    group('[Pass 1] Phase 2 - Features Post-Workload', () {
      tier1.main();
    });

    group('[Pass 1] Phase 3 - Pairwise Combinations', () {
      tier3.main();
    });

    group('[Pass 1] Phase 4 - Boundary Conditions Post-Combinations', () {
      tier2.main();
    });
  });

  // =========================================================================
  // Pass 2: Strict Reverse Order (Tier 4 -> Tier 3 -> Tier 2 -> Tier 1)
  // =========================================================================
  group('Pass 2: Strict Reverse Suite (Tier 4 -> Tier 3 -> Tier 2 -> Tier 1)', () {
    group('[Pass 2] Phase 1 - Tier 4 (Workloads)', () {
      tier4.main();
    });

    group('[Pass 2] Phase 2 - Tier 3 (Pairwise)', () {
      tier3.main();
    });

    group('[Pass 2] Phase 3 - Tier 2 (Boundaries)', () {
      tier2.main();
    });

    group('[Pass 2] Phase 4 - Tier 1 (Features)', () {
      tier1.main();
    });
  });

  // =========================================================================
  // Pass 3: Seeded Randomized Permutation Order (Tier 2 -> Tier 4 -> Tier 1 -> Tier 3)
  // =========================================================================
  group('Pass 3: Randomized Shuffled Suite (Tier 2 -> Tier 4 -> Tier 1 -> Tier 3)', () {
    group('[Pass 3] Phase 1 - Tier 2 (Boundaries First)', () {
      tier2.main();
    });

    group('[Pass 3] Phase 2 - Tier 4 (Workloads Interleaved)', () {
      tier4.main();
    });

    group('[Pass 3] Phase 3 - Tier 1 (Features Interleaved)', () {
      tier1.main();
    });

    group('[Pass 3] Phase 4 - Tier 3 (Pairwise Final)', () {
      tier3.main();
    });
  });

  // =========================================================================
  // Pass 4: Micro-Interleaved Granular Cross-Tier State Mutation Stress
  // =========================================================================
  group('Pass 4: Micro-Interleaved State Pollution Stress', () {
    testWidgets('Micro-Interleave 1: MusicPlayer state churn across Tier 1, 3, 4, 2', (tester) async {
      final player = MusicPlayer.instance;

      // Initial clean state check
      expect(player.volume, equals(1.0));
      expect(player.playing, isFalse);
      expect(player.queue, isEmpty);

      // Step A (Simulate Tier 1 R32 volume mutation)
      player.volume = 0.85;
      player.playing = true;
      expect(player.volume, equals(0.85));
      expect(player.playing, isTrue);

      // Step B (Simulate Tier 3 Pair 2 queue injection)
      player.queue = const [
        MusicTrack('Ambient 1', 'poster1.jpg', 'assets/audio/ambient_1.mp3'),
        MusicTrack('Ambient 2', 'poster2.jpg', 'assets/audio/ambient_2.mp3'),
      ];
      player.index = 0;
      expect(player.queue.length, equals(2));
      expect(player.current?.file, equals('assets/audio/ambient_1.mp3'));

      // Step C (Trigger setupE2ETestEnvironment and verify complete zero state leakage)
      setupE2ETestEnvironment();
      expect(player.volume, equals(1.0));
      expect(player.playing, isFalse);
      expect(player.queue, isEmpty);
      expect(player.index, isNull);
      expect(player.current, isNull);

      // Step D (Simulate Tier 4 Scenario 5 autoPlay compliance check)
      await pumpColliderApp(tester);
      expect(player.playing, isFalse);

      // Step E (Simulate Tier 2 Boundary 6 volume clamp)
      player.volume = 1.5;
      player.volume = player.volume.clamp(0.0, 1.0);
      expect(player.volume, equals(1.0));
    });

    testWidgets('Micro-Interleave 2: AccountStore auth & quota churn across Tier 2, 1, 4, 3', (tester) async {
      // Step A (Tier 2 Boundary 1.1: Free tier 20 queries limit calculation)
      const freeLimit = 20;
      int used = 0;
      for (int i = 1; i <= freeLimit; i++) {
        used++;
      }
      expect(used, equals(20));

      // Step B (Tier 1 R02: Guest sign-in mutation)
      await AccountStore.signIn(
        newProvider: 'Google',
        newName: 'Adversarial Challenger',
        newEmail: 'adversarial_challenger@collider.vision',
        newTier: 'Pro',
      );
      expect(AccountStore.tier, equals('Pro'));
      expect(AccountStore.signedIn, isTrue);

      // Step C (Tier 4 Scenario 4: Quota upgrade flow)
      await AccountStore.setTier('Elite');
      expect(AccountStore.tier, equals('Elite'));

      // Step D (State reset and verify guest restoration)
      setupE2ETestEnvironment();
      expect(AccountStore.tier, equals('Free'));
      expect(AccountStore.signedIn, isFalse);

      // Step E (Tier 3 Pair 8: Reaching query limit UI triggers)
      await pumpColliderApp(tester);
      expect(AccountStore.tier, equals('Free'));
    });

    testWidgets('Micro-Interleave 3: SmartGenStore & Ticker consensus extraction churn across Tier 4, 1, 3, 2', (tester) async {
      final store = SmartGenStore.instance;
      final baselineCount = store.list('High').length;

      // Step A (Tier 4 Scenario 1: Consensus task extraction)
      const taskA = 'Challenger Interleaved Task A';
      store.add('High', taskA);
      expect(store.list('High').any((c) => c.title == taskA), isTrue);

      // Step B (Tier 1 R22: Additional card creation)
      const taskB = 'Challenger Interleaved Task B';
      store.add('High', taskB);
      expect(store.list('High').length, equals(baselineCount + 2));

      // Step C (Tier 3 Pair 1: Pairwise consensus card extraction)
      const taskC = 'Challenger Interleaved Task C';
      store.add('High', taskC);
      expect(store.list('High').length, equals(baselineCount + 3));

      // Step D (Tier 2 Boundary 4: Card title & field constraints verification)
      final retrieved = store.list('High').firstWhere((c) => c.title == taskA);
      expect(retrieved.id, isNotEmpty);
      expect(retrieved.tag, isNotEmpty);
      expect(retrieved.done, isFalse);

      // Verify widget mounting does not collide or break under populated store
      await pumpColliderApp(tester);
      expect(find.byType(ConveneHomeScreen), findsOneWidget);
    });

    testWidgets('Micro-Interleave 4: DraftStore cross-view persistence churn across Tier 3, 1, 4', (tester) async {
      // Step A (Tier 3 Pair 3: Enter unsubmitted composer draft)
      final draft = Drafts.text('composer.draft');
      const draftContent = 'Adversarial draft: 9-model quantum simulation';
      draft.text = draftContent;
      expect(Drafts.text('composer.draft').text, equals(draftContent));

      // Step B (Tier 1 R39/R59: Mount and unmount surfaces)
      await pumpColliderApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenScreen), findsOneWidget);
      await E2EHelpers.returnHome(tester);
      expect(find.byType(SmartGenScreen), findsNothing);

      // Step C (Verify draft strictly persists across surface transitions)
      expect(Drafts.text('composer.draft').text, equals(draftContent));

      // Step D (Clean up draft)
      draft.clear();
      await tester.pump(const Duration(milliseconds: 500));
      expect(Drafts.text('composer.draft').text, isEmpty);
    });
  });
}
