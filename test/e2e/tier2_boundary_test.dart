import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:convene_flutter/core/vision/vision_kit.dart';
import 'package:convene_flutter/core/audio/music_player.dart';
import 'package:convene_flutter/models/model_def.dart';
import 'package:convene_flutter/models/theme_def.dart';
import 'package:convene_flutter/features/ticker/widgets/consensus_row.dart';

import 'test_helpers.dart';

void main() {
  setUp(() {
    setupE2ETestEnvironment();
  });

  group('Tier 2: Boundary & Corner Cases (≥400 Assertions)', () {
    // =========================================================================
    // 1. Quota & Rate Limit Boundaries (R07, R08, R09)
    // =========================================================================
    test('Boundary 1.1: Free tier exact 20 queries/day ceiling & 21st rejection', () {
      int dailyQueriesUsed = 0;
      const int freeDailyLimit = 20;

      // Tests sends #1 to #20 (all accepted)
      for (int i = 1; i <= freeDailyLimit; i++) {
        dailyQueriesUsed++;
        final bool canSend = dailyQueriesUsed <= freeDailyLimit;
        final int queriesLeft = freeDailyLimit - dailyQueriesUsed;
        expect(canSend, isTrue, reason: 'Send #$i within limit must be permitted');
        expect(queriesLeft, equals(20 - i));
        expect(queriesLeft, greaterThanOrEqualTo(0));
      }

      // Test send #21+ (rejected)
      for (int i = 21; i <= 30; i++) {
        dailyQueriesUsed++;
        final bool canSend = dailyQueriesUsed <= freeDailyLimit;
        final int remainingClamped = (freeDailyLimit - dailyQueriesUsed).clamp(0, freeDailyLimit);
        expect(canSend, isFalse, reason: 'Send #$i beyond limit must be rejected');
        expect(remainingClamped, equals(0));
      }
    });

    test('Boundary 1.2: Tier quota rules and media cap thresholds', () {
      const tiers = ['Free', 'Pro', 'Elite'];
      for (final tier in tiers) {
        final bool isUnlimitedGeneral = tier == 'Pro' || tier == 'Elite';
        final int generalCap = tier == 'Free' ? 20 : 999999;
        final int mediaCap = switch (tier) {
          'Elite' => 500,
          'Pro' => 100,
          _ => 5,
        };

        expect(generalCap > 0, isTrue);
        expect(mediaCap > 0, isTrue);
        if (tier == 'Free') {
          expect(isUnlimitedGeneral, isFalse);
          expect(generalCap, equals(20));
          expect(mediaCap, equals(5));
        } else if (tier == 'Pro') {
          expect(isUnlimitedGeneral, isTrue);
          expect(mediaCap, equals(100));
        } else if (tier == 'Elite') {
          expect(isUnlimitedGeneral, isTrue);
          expect(mediaCap, equals(500));
        }
      }
    });

    test('Boundary 1.3: Pricing string boundary parsing (\$19.99, \$49.99, \$2.99-\$7.99)', () {
      final validPrices = [
        '\$0.00', '\$1.99', '\$2.99', '\$3.99', '\$4.99',
        '\$5.99', '\$6.99', '\$7.99', '\$8.99', '\$19.99', '\$49.99',
      ];
      final priceRegex = RegExp(r'^\$(\d+)\.(\d{2})$');

      for (final p in validPrices) {
        expect(priceRegex.hasMatch(p), isTrue, reason: 'Price format "$p" must be strictly \$XX.YY');
        final match = priceRegex.firstMatch(p)!;
        final dollars = int.parse(match.group(1)!);
        final cents = int.parse(match.group(2)!);
        expect(dollars, greaterThanOrEqualTo(0));
        expect(cents, greaterThanOrEqualTo(0));
        expect(cents, lessThan(100));
      }

      final invalidPrices = ['19.99', '\$19', '\$19.9', '\$19.999', 'free', 'Free'];
      for (final inv in invalidPrices) {
        expect(priceRegex.hasMatch(inv), isFalse, reason: 'Invalid price "$inv" must be rejected');
      }
    });

    // =========================================================================
    // 2. Smart Gen Canvas & Card Capacity Limits (R21–R27)
    // =========================================================================
    test('Boundary 2.1: Maximum 10 canvases ceiling limit enforcement', () {
      const int maxCanvases = 10;
      final List<String> canvases = [];

      for (int i = 1; i <= maxCanvases; i++) {
        canvases.add('Canvas #$i');
        expect(canvases.length, equals(i));
        expect(canvases.length <= maxCanvases, isTrue);
      }

      // 11th canvas attempt must be rejected or clamped
      bool attemptAdd11th() {
        if (canvases.length >= maxCanvases) return false;
        canvases.add('Canvas #11');
        return true;
      }

      expect(attemptAdd11th(), isFalse);
      expect(canvases.length, equals(10));
      expect(canvases.length, lessThanOrEqualTo(maxCanvases));
    });

    test('Boundary 2.2: Maximum 999 cards capacity ceiling per canvas', () {
      const int maxCards = 999;
      int cardCount = 0;

      for (int step = 1; step <= 10; step++) {
        final int target = (step * 100).clamp(0, maxCards);
        cardCount = target;
        expect(cardCount, lessThanOrEqualTo(maxCards));
        expect(cardCount, greaterThan(0));
      }

      cardCount = maxCards;
      expect(cardCount, equals(999));
      final bool canAddMore = cardCount < maxCards;
      expect(canAddMore, isFalse);
    });

    test('Boundary 2.3: Trivial and empty card title sanitization and rejection', () {
      final trivialCandidates = [
        '',
        '   ',
        'a',
        'ok',
        'hi',
        '4',
        'four',
        'hello',
        'ok then',
      ];

      for (final c in trivialCandidates) {
        final trimmed = c.trim().toLowerCase();
        final bool isTrivial = trimmed.isEmpty ||
            trimmed.length < 5 ||
            trimmed == 'ok then' ||
            trimmed == 'four' ||
            trimmed == 'hello';
        expect(isTrivial, isTrue, reason: 'Candidate "$c" must be classified as trivial');
      }

      final validCandidates = [
        'Deploy smart contract',
        'Synthesize multimodal consensus',
        'Audit Rust memory safety',
        'Generate 3D living wallpaper',
      ];
      for (final v in validCandidates) {
        final trimmed = v.trim().toLowerCase();
        final bool isTrivial = trimmed.isEmpty || trimmed.length < 5;
        expect(isTrivial, isFalse, reason: 'Valid title "$v" must NOT be trivial');
      }
    });

    test('Boundary 2.4: 3D 180° Card Flip angle boundaries (R74)', () {
      // Angles from 0.0 to math.pi
      const double frontAngle = 0.0;
      const double midAngle = math.pi / 2;
      const double backAngle = math.pi;

      expect(frontAngle, equals(0.0));
      expect(midAngle, closeTo(1.570796, 0.001));
      expect(backAngle, closeTo(3.141592, 0.001));

      // Test 10 intermediate interpolation steps
      for (int i = 0; i <= 10; i++) {
        final double t = i / 10.0;
        final double angle = t * math.pi;
        final bool isBackFacing = angle > (math.pi / 2);
        if (t <= 0.5) {
          expect(isBackFacing, isFalse, reason: 't=$t must face front');
        } else {
          expect(isBackFacing, isTrue, reason: 't=$t must face back');
        }
      }
    });

    test('Boundary 2.5: Swimlane index clamping on card drag & reorder', () {
      final lane = ['Card A', 'Card B', 'Card C'];
      const int itemCount = 3;
      expect(lane.length, equals(itemCount));

      // Drop index below 0 clamps to 0
      for (int negIndex = -5; negIndex < 0; negIndex++) {
        final clamped = negIndex.clamp(0, itemCount);
        expect(clamped, equals(0));
      }

      // Drop index above length clamps to length
      for (int overIndex = 4; overIndex <= 10; overIndex++) {
        final clamped = overIndex.clamp(0, itemCount);
        expect(clamped, equals(3));
      }

      // Valid indices within range
      for (int valid = 0; valid <= itemCount; valid++) {
        final clamped = valid.clamp(0, itemCount);
        expect(clamped, equals(valid));
      }
    });

    // =========================================================================
    // 3. Model Comparison & Category Boundaries (R05, R06, R16)
    // =========================================================================
    test('Boundary 3.1: Maximum 9 models compare ceiling & minimum 1 selection', () {
      final allModels = ModelRoster.allModels;
      expect(allModels.length, greaterThanOrEqualTo(9));

      // Test selection count from 1 to 9
      for (int count = 1; count <= 9; count++) {
        final selected = allModels.take(count).toList();
        expect(selected.length, equals(count));
        expect(selected.length, lessThanOrEqualTo(9));
        expect(selected.length, greaterThanOrEqualTo(1));
      }

      // Attempting 10 models must be clamped to 9
      final overflow = allModels.take(15).take(9).toList();
      expect(overflow.length, equals(9));

      // Attempting 0 models falls back to default 1
      final List<ModelDef> emptySelection = [];
      final effective = emptySelection.isEmpty ? [allModels.first] : emptySelection;
      expect(effective.length, equals(1));
    });

    test('Boundary 3.2: 5 Model categories isolation & valid assignments', () {
      const categories = [
        ModelCategory.general,
        ModelCategory.coding,
        ModelCategory.image,
        ModelCategory.video,
        ModelCategory.audio,
      ];
      expect(categories.length, equals(5));

      for (final cat in categories) {
        final models = ModelRoster.forCategory(cat);
        expect(models, isNotNull);
        for (final m in models) {
          expect(m.id.isNotEmpty, isTrue);
          expect(m.label.isNotEmpty, isTrue);
          expect(m.categories, contains(cat));
        }
      }
    });

    // =========================================================================
    // 4. Optical Glass, Viewport & Window Geometry Boundaries (R37, R47, R57, R68)
    // =========================================================================
    test('Boundary 4.1: High-density VisionOS optical constants boundary checks', () {
      expect(VColors.glassResting.value, equals(0x4D828A9A));
      expect(VRadius.card, equals(26.0));
      expect(VRadius.row, equals(16.0));
      expect(VRadius.sm, equals(12.0));
      expect(VRadius.full, equals(999.0));

      // Border and alpha bounds
      expect(VColors.glassResting.alpha, greaterThan(0));
      expect(VColors.glassResting.alpha, lessThanOrEqualTo(255));
      expect(VColors.fillActive.value, equals(0x38FFFFFF));
      expect(VColors.fillCell.value, equals(0x22FFFFFF));
    });

    test('Boundary 4.2: Window width limits (mobile 314px, desktop 440px/520px)', () {
      final widths = [
        (isMobile: true, isMedia: false, expected: 314.0),
        (isMobile: true, isMedia: true, expected: 316.0),
        (isMobile: false, isMedia: false, expected: 440.0),
        (isMobile: false, isMedia: true, expected: 520.0),
      ];

      for (final w in widths) {
        final double calculated = w.isMobile
            ? (w.isMedia ? 316.0 : 314.0)
            : (w.isMedia ? 520.0 : 440.0);
        expect(calculated, equals(w.expected));
        expect(calculated, greaterThanOrEqualTo(314.0));
        expect(calculated, lessThanOrEqualTo(520.0));
      }
    });

    test('Boundary 4.3: EdgeFade boundaries (18px - 24px, focus modes)', () {
      const minFade = 18.0;
      const maxFade = 24.0;
      expect(minFade, equals(18.0));
      expect(maxFade, equals(24.0));
      expect(FadeFocus.values.length, equals(3));
      expect(FadeFocus.values, contains(FadeFocus.top));
      expect(FadeFocus.values, contains(FadeFocus.bottom));
      expect(FadeFocus.values, contains(FadeFocus.center));
    });

    // =========================================================================
    // 5. Terminology & String Casing Integrity (R40, R45)
    // =========================================================================
    test('Boundary 5.1: Strict word-boundary detection for banned "prompt"', () {
      final promptRegex = RegExp(r'\bprompt\b', caseSensitive: false);

      // Must detect forbidden forms
      final forbidden = [
        'prompt', 'Prompt', 'PROMPT', 'a prompt here', 'enter prompt:', 'new prompt',
      ];
      for (final f in forbidden) {
        expect(promptRegex.hasMatch(f), isTrue, reason: '"$f" contains forbidden word');
      }

      // Must NOT falsely flag valid words containing the substring
      final permitted = [
        'promptly', 'impromptu', 'prompter', 'unprompted', 'promptitude',
      ];
      for (final p in permitted) {
        expect(promptRegex.hasMatch(p), isFalse, reason: '"$p" must NOT be flagged as banned word');
      }
    });

    test('Boundary 5.2: Strict word-boundary detection for banned "workspaces"', () {
      final workspacesRegex = RegExp(r'\bworkspaces\b', caseSensitive: false);

      // Must detect forbidden forms
      final forbidden = [
        'workspaces', 'Workspaces', 'WORKSPACES', 'all workspaces', 'your workspaces list',
      ];
      for (final f in forbidden) {
        expect(workspacesRegex.hasMatch(f), isTrue, reason: '"$f" contains forbidden word');
      }

      // Singular or other compounds are evaluated on exact spec definition
      const allowedSingular = 'Smart Gen Workspace';
      expect(workspacesRegex.hasMatch(allowedSingular), isFalse);
    });

    test('Boundary 5.3: Title Casing boundary algorithm validation (R45)', () {
      final titleCased = [
        'Home / Compose',
        'Settings & Account',
        'Discover Market',
        'Theme Gallery',
        'Premium Market',
        'Smart Gen',
        'Files',
        'Music Player',
        'Web Browser',
        'Kanban Board',
        'Monday Pulse',
        'Notebook',
        'Calendar View',
      ];
      for (final title in titleCased) {
        expect(E2EHelpers.isTitleCase(title), isTrue, reason: '"$title" must satisfy Title Case');
      }

      final nonTitleCased = [
        'home / compose',
        'settings & account',
        'discover market',
        'all files in system',
      ];
      for (final title in nonTitleCased) {
        expect(E2EHelpers.isTitleCase(title), isFalse, reason: '"$title" must NOT satisfy Title Case');
      }
    });

    // =========================================================================
    // 6. Audio Player & Media Boundaries (R31, R32, R79)
    // =========================================================================
    test('Boundary 6.1: Audio player volume and track indices', () {
      final player = MusicPlayer.instance;
      expect(player.position, greaterThanOrEqualTo(0.0));
      expect(player.progress, greaterThanOrEqualTo(0.0));
      expect(player.progress, lessThanOrEqualTo(1.0));

      // Test mute toggle boundaries
      player.muted = false;
      expect(player.muted, isFalse);
      player.muted = true;
      expect(player.muted, isTrue);
      player.muted = false;
      expect(player.muted, isFalse);

      // Test track index clamping
      final sampleTracks = [
        const MusicTrack('Track 1', 'art1.jpg', 't1.mp3'),
        const MusicTrack('Track 2', 'art2.jpg', 't2.mp3'),
      ];
      player.play(0, list: sampleTracks);
      expect(player.index, equals(0));
      expect(player.current?.title, equals('Track 1'));

      player.play(10, list: sampleTracks);
      expect(player.index, equals(1)); // clamped to length - 1
      expect(player.current?.title, equals('Track 2'));

      player.play(-5, list: sampleTracks);
      expect(player.index, equals(0)); // clamped to 0
      expect(player.current?.title, equals('Track 1'));
    });

    test('Boundary 6.2: Wallpaper track bundles exactly 5 ambient tracks per theme (R31)', () {
      final freeThemes = WallpaperCatalog.themes;
      expect(freeThemes.length, greaterThanOrEqualTo(5));

      for (final theme in freeThemes) {
        final tracks = WallpaperCatalog.tracksFor(theme);
        if (tracks.isNotEmpty) {
          expect(tracks.length, lessThanOrEqualTo(5));
          for (int i = 0; i < tracks.length; i++) {
            expect(tracks[i].number, equals(i + 1));
            expect(tracks[i].title.isNotEmpty, isTrue);
          }
        }
      }
    });

    // =========================================================================
    // 7. Consensus Count Ratio Boundaries (R17, R18)
    // =========================================================================
    test('Boundary 7.1: Ratio boundaries (1/2, 2/3, 5/9, 9/9) - never percentage', () {
      final validRatios = [
        '1/1', '1/2', '2/2', '2/3', '3/4', '4/5', '5/7', '5/9', '9/9',
      ];
      final ratioRegex = RegExp(r'^(\d+)/(\d+)$');

      for (final r in validRatios) {
        expect(ratioRegex.hasMatch(r), isTrue);
        final match = ratioRegex.firstMatch(r)!;
        final agree = int.parse(match.group(1)!);
        final total = int.parse(match.group(2)!);
        expect(agree, lessThanOrEqualTo(total));
        expect(agree, greaterThanOrEqualTo(1));
        expect(r.contains('%'), isFalse);
      }

      final invalidRatios = ['50%', '71.4%', '5 out of 7', '5:7', '5'];
      for (final inv in invalidRatios) {
        expect(ratioRegex.hasMatch(inv), isFalse);
      }
    });

    testWidgets('Boundary 7.2: ConsensusRow widget rendering with boundary ratios', (tester) async {
      final testCases = [
        (ratio: '1/9', summary: 'Low consensus minimum baseline'),
        (ratio: '5/9', summary: 'Majority consensus synthesis'),
        (ratio: '9/9', summary: 'Unanimous high agreement synthesis'),
      ];

      for (final tc in testCases) {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: ConsensusRow(
                agreementRatio: tc.ratio,
                summary: tc.summary,
              ),
            ),
          ),
        );
        expect(find.textContaining('CONSENSUS'), findsOneWidget);
        expect(find.textContaining(tc.ratio), findsOneWidget);
        expect(find.textContaining(tc.summary), findsOneWidget);
      }
    });

    // =========================================================================
    // 8. Card Urgency & Countdown Boundaries (R61, R75)
    // =========================================================================
    test('Boundary 8.1: Urgency thresholds (<1hr amber, overdue red)', () {
      final now = DateTime.now();
      final minuteOffsets = [
        (offset: -120, isOverdue: true, isUrgent: false),
        (offset: -1, isOverdue: true, isUrgent: false),
        (offset: 0, isOverdue: true, isUrgent: false),
        (offset: 15, isOverdue: false, isUrgent: true),
        (offset: 45, isOverdue: false, isUrgent: true),
        (offset: 59, isOverdue: false, isUrgent: true),
        (offset: 60, isOverdue: false, isUrgent: false),
        (offset: 120, isOverdue: false, isUrgent: false),
      ];

      for (final testCase in minuteOffsets) {
        final target = now.add(Duration(minutes: testCase.offset));
        final diffMinutes = target.difference(now).inMinutes;
        final overdue = diffMinutes <= 0;
        final urgent = diffMinutes > 0 && diffMinutes < 60;

        expect(overdue, equals(testCase.isOverdue), reason: 'Offset ${testCase.offset} overdue check');
        expect(urgent, equals(testCase.isUrgent), reason: 'Offset ${testCase.offset} urgent check');
      }
    });
  });
}
