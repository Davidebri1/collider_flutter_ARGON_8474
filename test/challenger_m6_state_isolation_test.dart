// E.D. — Collider — Challenger M6-1: Adversarial State Isolation & Singleton Reset Stress Harness
//
// Empirical Verification Objectives:
// 1. Extreme non-default mutation of MusicPlayer.instance (playing=true, volume=0.15, queue=25+ tracks,
//    repeat=true, shuffle=true, position=120.5s, disabledFiles) across 50 rapid cycles, asserting 100%
//    restoration to pristine defaults upon setupE2ETestEnvironment().
// 2. AccountStore sign-in / sign-out state restoration across 50 rapid cycles verifying zero credential or tier leakage.
// 3. Interleaved cross-feature mutation simulating randomized test execution orders.
// 4. Safe operation of player controls (next, prev, toggle, seek) on pristine/empty state with zero crashes.
// 5. Widget-level end-to-end isolation ensuring zero cross-test state leakage across widget pumps.

import 'package:flutter_test/flutter_test.dart';

import 'package:convene_flutter/main.dart';
import 'package:convene_flutter/core/audio/music_player.dart';
import 'package:convene_flutter/features/drawers/settings_drawer.dart';
import 'package:convene_flutter/features/nav/permanent_nav_bar.dart';

import 'e2e/test_helpers.dart';

void main() {
  setUp(() {
    setupE2ETestEnvironment();
  });

  group('Challenger M6-1: MusicPlayer Extreme State Isolation (50 Rapid Cycles)', () {
    test('50 rapid cycles of extreme MusicPlayer mutation and reset verification', () {
      final player = MusicPlayer.instance;

      for (int cycle = 1; cycle <= 50; cycle++) {
        // 1. Construct 25+ non-trivial tracks
        final trackCount = 25 + (cycle % 15);
        final tracks = List<MusicTrack>.generate(
          trackCount,
          (i) => MusicTrack(
            'Adversarial Track $i [Cycle $cycle]',
            'assets/themes/cover_$i.png',
            'https://media.collider.ai/music/track_${cycle}_$i.mp3',
          ),
        );

        // 2. Mutate MusicPlayer into extreme non-default state
        player.queue = tracks;
        player.queueId = 'extreme_adversarial_queue_$cycle';
        player.index = (cycle * 3) % trackCount;
        player.playing = true;
        player.volume = (0.15 + (cycle % 7) * 0.1).clamp(0.05, 0.95);
        player.muted = (cycle % 2 == 1);
        player.isRepeat = true;
        player.isShuffle = true;
        player.position = 120.5 + (cycle * 2.3);
        player.duration = 450.0 + (cycle * 5.1);
        player.disabledFiles.clear();
        player.disabledFiles.addAll({
          tracks[0].file,
          tracks[1].file,
          tracks[5].file,
          tracks[12].file,
        });

        // 3. Assert extreme mutation was registered and is strictly non-default
        expect(player.playing, isTrue, reason: 'Cycle $cycle: playing must be true before reset');
        expect(player.queue.length, equals(trackCount), reason: 'Cycle $cycle: queue must be mutated');
        expect(player.queueId, equals('extreme_adversarial_queue_$cycle'));
        expect(player.index, isNotNull);
        expect(player.current, isNotNull);
        expect(player.volume, isNot(equals(1.0)), reason: 'Cycle $cycle: volume must not be default');
        expect(player.isRepeat, isTrue);
        expect(player.isShuffle, isTrue);
        expect(player.position, greaterThan(120.0));
        expect(player.duration, greaterThan(400.0));
        expect(player.progress, greaterThan(0.0));
        expect(player.disabledFiles.length, equals(4));

        // 4. Trigger setupE2ETestEnvironment()
        setupE2ETestEnvironment();

        // 5. Assert 100% reset to pristine defaults
        expect(player.playing, isFalse, reason: 'Cycle $cycle: playing must be reset to false');
        expect(player.volume, equals(1.0), reason: 'Cycle $cycle: volume must be reset to 1.0');
        expect(player.muted, isFalse, reason: 'Cycle $cycle: muted must be reset to false');
        expect(player.queue, isEmpty, reason: 'Cycle $cycle: queue must be empty');
        expect(player.queueId, equals(''), reason: 'Cycle $cycle: queueId must be empty');
        expect(player.index, isNull, reason: 'Cycle $cycle: index must be null');
        expect(player.current, isNull, reason: 'Cycle $cycle: current must be null');
        expect(player.position, equals(0.0), reason: 'Cycle $cycle: position must be 0.0');
        expect(player.duration, equals(0.0), reason: 'Cycle $cycle: duration must be 0.0');
        expect(player.progress, equals(0.0), reason: 'Cycle $cycle: progress must be 0.0');
        expect(player.isRepeat, isFalse, reason: 'Cycle $cycle: isRepeat must be reset to false');
        expect(player.isShuffle, isFalse, reason: 'Cycle $cycle: isShuffle must be reset to false');
        expect(player.disabledFiles, isEmpty, reason: 'Cycle $cycle: disabledFiles must be empty');
      }
    });

    test('Method-driven mutation via player API followed by pristine reset', () {
      final player = MusicPlayer.instance;

      final testTracks = List<MusicTrack>.generate(
        10,
        (i) => MusicTrack('API Track $i', 'art_$i.png', 'track_$i.mp3'),
      );

      // Play track 4 via API
      player.play(4, list: testTracks, id: 'api_test_id');
      player.setVolume(0.35);
      player.toggleRepeat(); // true
      player.toggleShuffle(); // true
      player.toggleMute(); // true
      player.seek(0.6);
      player.toggleTrack(testTracks[2]); // disable track 2

      expect(player.playing, isTrue);
      expect(player.index, equals(4));
      expect(player.volume, closeTo(0.35, 0.001));
      expect(player.isRepeat, isTrue);
      expect(player.isShuffle, isTrue);
      expect(player.muted, isTrue);
      expect(player.disabledFiles.contains(testTracks[2].file), isTrue);

      // Reset
      setupE2ETestEnvironment();

      expect(player.playing, isFalse);
      expect(player.index, isNull);
      expect(player.volume, equals(1.0));
      expect(player.isRepeat, isFalse);
      expect(player.isShuffle, isFalse);
      expect(player.muted, isFalse);
      expect(player.queue, isEmpty);
      expect(player.disabledFiles, isEmpty);
    });

    test('Safe operation of player controls on pristine empty state', () {
      final player = MusicPlayer.instance;
      setupE2ETestEnvironment();

      // Invoking player controls on pristine state must never throw
      expect(() => player.next(), returnsNormally);
      expect(() => player.previous(), returnsNormally);
      expect(() => player.toggle(), returnsNormally);
      expect(() => player.close(), returnsNormally);
      expect(() => player.seek(0.5), returnsNormally);

      // State remains pristine
      expect(player.playing, isFalse);
      expect(player.index, isNull);
      expect(player.queue, isEmpty);
      expect(player.position, equals(0.0));
    });
  });

  group('Challenger M6-1: AccountStore Sign-In / Sign-Out State Isolation (50 Rapid Cycles)', () {
    test('50 rapid cycles of AccountStore credential mutation and reset verification', () async {
      final providers = ['Google', 'Apple ID', 'Email', 'GitHub', 'SAML SSO'];
      final tiers = ['Pro', 'Elite', 'Free', 'Enterprise'];

      for (int cycle = 1; cycle <= 50; cycle++) {
        final provider = providers[cycle % providers.length];
        final tier = tiers[cycle % tiers.length];
        final name = 'Adversarial Tester $cycle';
        final email = 'user_$cycle@domain${cycle % 3}.org';

        // Mutate account state
        await AccountStore.signIn(
          newProvider: provider,
          newName: name,
          newEmail: email,
          newTier: tier,
        );

        // Verify mutation was applied
        expect(AccountStore.signedIn, isTrue, reason: 'Cycle $cycle: signedIn must be true');
        expect(AccountStore.provider, equals(provider));
        expect(AccountStore.name, equals(name));
        expect(AccountStore.email, equals(email));
        expect(AccountStore.tier, equals(tier));

        // Invoke test harness reset
        setupE2ETestEnvironment();

        // Verify full reset to guest defaults
        expect(AccountStore.signedIn, isFalse, reason: 'Cycle $cycle: signedIn must be false after reset');
        expect(AccountStore.provider, equals('Guest'), reason: 'Cycle $cycle: provider must be Guest');
        expect(AccountStore.name, equals('Guest Session'), reason: 'Cycle $cycle: name must be Guest Session');
        expect(AccountStore.email, equals('Local device storage only'), reason: 'Cycle $cycle: email must be local only');
        expect(AccountStore.tier, equals('Free'), reason: 'Cycle $cycle: tier must be Free');
      }
    });

    test('AccountStore setTier mutation and reset', () async {
      await AccountStore.setTier('Elite');
      expect(AccountStore.tier, equals('Elite'));

      setupE2ETestEnvironment();

      expect(AccountStore.tier, equals('Free'));
      expect(AccountStore.signedIn, isFalse);
    });
  });

  group('Challenger M6-1: Interleaved Cross-Singleton Mutation & Shuffled Execution', () {
    test('Interleaved alternating mutations between MusicPlayer and AccountStore', () async {
      final player = MusicPlayer.instance;

      for (int i = 1; i <= 25; i++) {
        // Step A: Mutate MusicPlayer only
        player.playing = true;
        player.volume = 0.42;
        player.isShuffle = true;
        player.queue = [MusicTrack('T$i', 'A$i', 'F$i')];
        player.index = 0;

        expect(player.playing, isTrue);
        expect(player.queue.isNotEmpty, isTrue);

        setupE2ETestEnvironment();

        expect(player.playing, isFalse);
        expect(player.queue, isEmpty);
        expect(AccountStore.signedIn, isFalse);
        expect(AccountStore.tier, equals('Free'));

        // Step B: Mutate AccountStore only
        await AccountStore.signIn(
          newProvider: 'Apple ID',
          newName: 'Agent $i',
          newEmail: 'agent$i@apple.corp',
          newTier: 'Pro',
        );

        expect(AccountStore.signedIn, isTrue);
        expect(AccountStore.name, equals('Agent $i'));

        setupE2ETestEnvironment();

        expect(AccountStore.signedIn, isFalse);
        expect(AccountStore.tier, equals('Free'));
        expect(player.playing, isFalse);
        expect(player.volume, equals(1.0));

        // Step C: Mutate both singletons simultaneously
        player.playing = true;
        player.volume = 0.12;
        player.isRepeat = true;
        await AccountStore.signIn(
          newProvider: 'Google',
          newName: 'Dual Agent $i',
          newEmail: 'dual$i@google.com',
          newTier: 'Elite',
        );

        expect(player.playing, isTrue);
        expect(AccountStore.signedIn, isTrue);

        setupE2ETestEnvironment();

        expect(player.playing, isFalse);
        expect(player.volume, equals(1.0));
        expect(player.isRepeat, isFalse);
        expect(AccountStore.signedIn, isFalse);
        expect(AccountStore.tier, equals('Free'));
      }
    });
  });

  group('Challenger M6-1: Widget Pump State Isolation & Clean Boundaries', () {
    testWidgets('Widget boundary: UI sign-in does not leak into subsequent pristine test', (tester) async {
      await pumpColliderApp(tester);

      expect(AccountStore.signedIn, isFalse);
      expect(AccountStore.tier, equals('Free'));
      expect(find.byType(ConveneHomeScreen), findsOneWidget);

      // Open settings and sign in via Google
      await E2EHelpers.openSettings(tester);
      await tester.tap(find.text('Account'));
      await E2EHelpers.flush(tester);

      final googleBtn = find.text('Continue with Google');
      expect(googleBtn, findsAtLeast(1));
      await tester.tap(googleBtn.first);
      await E2EHelpers.flush(tester);

      expect(AccountStore.signedIn, isTrue);
      expect(AccountStore.tier, equals('Pro'));
      expect(find.text('Sign Out'), findsAtLeast(1));

      // Close settings
      await E2EHelpers.dismissBoundedPane(tester);
    });

    testWidgets('Widget boundary: New test starts completely clean in guest mode with zero pollution', (tester) async {
      // Must start 100% clean despite previous test performing UI sign-in
      await pumpColliderApp(tester);

      expect(AccountStore.signedIn, isFalse, reason: 'AccountStore must be guest in new test');
      expect(AccountStore.tier, equals('Free'), reason: 'Tier must be Free in new test');
      expect(MusicPlayer.instance.playing, isFalse, reason: 'Player must be stopped in new test');
      expect(MusicPlayer.instance.queue, isEmpty, reason: 'Player queue must be empty');
      expect(MusicPlayer.instance.volume, equals(1.0), reason: 'Player volume must be 1.0');
      expect(find.byType(PermanentNavBar), findsOneWidget);
    });
  });
}
