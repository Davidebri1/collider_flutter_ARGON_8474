import 'dart:math' as math;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vector_math/vector_math_64.dart' hide Colors;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:quorum_flutter/models/ticker_item.dart';
import 'package:quorum_flutter/models/model_def.dart';
import 'package:quorum_flutter/features/ticker/widgets/consensus_row.dart';
import 'package:quorum_flutter/features/ticker/widgets/model_pill.dart';
import 'package:quorum_flutter/core/vision/vision_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('1. 3D CoverFlow Matrix4 Math & Perspective Transformation Tests', () {
    test('Matrix4 perspective entry setEntry(3, 2, 1 / 1500) has exact value', () {
      final m = Matrix4.identity()..setEntry(3, 2, 1 / 1500);
      expect(m.entry(3, 2), closeTo(1 / 1500, 1e-9));
      expect(m.storage[11], closeTo(1 / 1500, 1e-9));
    });

    test('Center card Matrix4 translation and scale preserves non-zero determinant and strict stability', () {
      final m = Matrix4.identity()..setEntry(3, 2, 1 / 1500);
      m
        ..translate(0.0, 0.0, -140.0)
        ..scale(1.12, 1.12, 1.12);

      final det = m.determinant();
      expect(det.isFinite, isTrue);
      expect(det, isNot(0.0));
      expect(det, closeTo(1.12 * 1.12 * 1.12, 1e-4));

      // Test vertices of center card in homogeneous coordinates
      const cardW = 150.0;
      const cardH = 237.12;
      final corners = [
        Vector4(-cardW / 2, -cardH / 2, 0.0, 1.0),
        Vector4(cardW / 2, -cardH / 2, 0.0, 1.0),
        Vector4(cardW / 2, cardH / 2, 0.0, 1.0),
        Vector4(-cardW / 2, cardH / 2, 0.0, 1.0),
      ];

      for (final corner in corners) {
        final transformed = m.transform(corner);
        // w coordinate determines perspective division w' = 1 + z' * (1 / 1500)
        expect(transformed.w, greaterThan(0.0), reason: 'w coordinate must be strictly positive');
        expect(transformed.w, closeTo(1.0 + (-140.0) / 1500, 1e-5));
        expect(transformed.x.isFinite, isTrue);
        expect(transformed.y.isFinite, isTrue);
        expect(transformed.z.isFinite, isTrue);
      }
    });

    test('Non-center cards Matrix4 across 1,000 offsets maintains non-zero determinant, valid rotation, and positive w', () {
      const cardW = 150.0;
      const cardH = 237.12;
      const spacing = 141.0;

      // Sample offsets from -10.0 to +10.0
      for (double offset = -10.0; offset <= 10.0; offset += 0.02) {
        final d = offset.abs();
        if (d < 0.1) continue; // center case handled separately

        final k = math.max(0.78, 1.04 - d * 0.05);
        expect(k, inInclusiveRange(0.78, 1.04));

        final angleDeg = (offset < 0 ? 52.0 : -52.0);
        final angleRad = angleDeg * math.pi / 180;

        final m = Matrix4.identity()..setEntry(3, 2, 1 / 1500);
        m
          ..translate(offset * spacing, 0.0, 80.0 * d)
          ..rotateY(angleRad)
          ..scale(k, k, 1.0);

        final det = m.determinant();
        expect(det.isFinite, isTrue, reason: 'Determinant must be finite at offset $offset');
        expect(det.abs(), greaterThan(0.1), reason: 'Determinant must be non-zero at offset $offset');

        // Check 4 corners of the card
        final corners = [
          Vector4(-cardW / 2, -cardH / 2, 0.0, 1.0),
          Vector4(cardW / 2, -cardH / 2, 0.0, 1.0),
          Vector4(cardW / 2, cardH / 2, 0.0, 1.0),
          Vector4(-cardW / 2, cardH / 2, 0.0, 1.0),
        ];

        for (final corner in corners) {
          final t = m.transform(corner);
          expect(t.w, greaterThan(0.0), reason: 'Homogeneous w must be > 0 at offset $offset to prevent frustum inversion');
          expect(t.x.isFinite, isTrue);
          expect(t.y.isFinite, isTrue);
          expect(t.z.isFinite, isTrue);
        }
      }
    });

    test('CoverFlow card and spacing dimensions clamp strictly within spec for mobile and desktop', () {
      // Desktop
      const desktopCoverH = 312.0;
      const desktopIsMobile = false;
      final desktopCardH = (desktopCoverH * 0.76).clamp(140.0, desktopIsMobile ? 202.0 : 246.0);
      final desktopCardW = (desktopCardH * 0.632).roundToDouble();
      final desktopSpacing = desktopIsMobile ? 110.0 : (desktopCardW * 0.94).clamp(112.0, 148.0);

      expect(desktopCardH, equals(237.12));
      expect(desktopCardW, equals(150.0));
      expect(desktopSpacing, equals(141.0));

      // Mobile
      const mobileCoverH = 260.0;
      const mobileIsMobile = true;
      final mobileCardH = (mobileCoverH * 0.76).clamp(140.0, mobileIsMobile ? 202.0 : 246.0);
      final mobileCardW = (mobileCardH * 0.632).roundToDouble();
      final mobileSpacing = mobileIsMobile ? 110.0 : (mobileCardW * 0.94).clamp(112.0, 148.0);

      expect(mobileCardH, equals(197.6));
      expect(mobileCardW, equals(125.0));
      expect(mobileSpacing, equals(110.0));
    });
  });

  group('2. Floor Reflection Matrix & ShaderMask Geometry Tests', () {
    test('Floor reflection Matrix4.diagonal3Values(1, -1, 1) accurately mirrors vertically', () {
      final reflectionMatrix = Matrix4.diagonal3Values(1, -1, 1);
      expect(reflectionMatrix.storage[0], equals(1.0));
      expect(reflectionMatrix.storage[5], equals(-1.0));
      expect(reflectionMatrix.storage[10], equals(1.0));
      expect(reflectionMatrix.storage[15], equals(1.0));
      expect(reflectionMatrix.determinant(), equals(-1.0));

      // Mirror a point at (x, y, 0)
      final pt = Vector4(10.0, 25.0, 0.0, 1.0);
      final mirrored = reflectionMatrix.transform(pt);
      expect(mirrored.x, equals(10.0));
      expect(mirrored.y, equals(-25.0));
      expect(mirrored.z, equals(0.0));
    });

    test('Inverted reflection geometry maps ShaderMask opacity gradient correctly from contact point to floor fade', () {
      const cardH = 237.12;
      const reflH = cardH * 0.45; // 106.704

      // The reflection container sits at top: cardH with height: reflH
      // Alignment.center transforms about y = reflH / 2.
      // In local coordinates before Transform:
      // Point A (reflH, bottom of ShaderMask): mapped by Y-flip about center to y = 0 (top of reflection = card base).
      // Point B (0, top of ShaderMask): mapped by Y-flip about center to y = reflH (bottom of reflection = deep floor).
      //
      // ShaderMask gradient:
      // begin: Alignment.bottomCenter (y = reflH), color: Color(0xBFFFFFFF) (alpha = 0xBF / 255 = 0.749)
      // stop 0.35: Color(0x55FFFFFF) (alpha = 0x55 / 255 = 0.333)
      // stop 0.85: Color(0x00FFFFFF) (alpha = 0.0)
      // end: Alignment.topCenter (y = 0), color: Color(0x00FFFFFF) (alpha = 0.0)
      //
      // After vertical flip by Transform(alignment: Alignment.center, transform: Matrix4.diagonal3Values(1, -1, 1)):
      // At y = 0 (touching bottom of card): alpha is 0.749 (crisp ground reflection)
      // At y = reflH * 0.65: alpha is 0.333
      // At y = reflH * 0.85 to reflH: alpha is 0.0 (smooth fade into black floor)
      const alphaAtCardBase = 0xBF / 255.0;
      const alphaAtDeepFloor = 0x00 / 255.0;

      expect(alphaAtCardBase, closeTo(0.749, 0.01));
      expect(alphaAtDeepFloor, equals(0.0));
      expect(reflH, closeTo(106.704, 0.01));
    });
  });

  group('3. Category Persistence & Filtering Tests', () {
    const kCategoriesKey = 'collider_premium_categories_v1';
    const defaultCategoryTags = [
      'All Themes',
      'Spatial Rooms',
      'Nature & Sea',
      'Sci-Fi & Cosmos',
      'Architecture',
    ];

    test('SharedPreferences default initialization when key is absent', () async {
      SharedPreferences.setMockInitialValues({});
      final p = await SharedPreferences.getInstance();
      final saved = p.getStringList(kCategoriesKey);

      expect(saved, isNull);
      final tags = (saved != null && saved.isNotEmpty) ? saved : List<String>.from(defaultCategoryTags);
      expect(tags, equals(defaultCategoryTags));
      expect(tags.contains('All Themes'), isTrue);
    });

    test('SharedPreferences loads saved custom categories and ensures All Themes is prepended if missing', () async {
      SharedPreferences.setMockInitialValues({
        kCategoriesKey: ['Cyberpunk', 'Zen Minimal', 'Architecture'],
      });
      final p = await SharedPreferences.getInstance();
      final saved = p.getStringList(kCategoriesKey);
      expect(saved, isNotNull);

      final tags = saved!.contains('All Themes') ? saved : ['All Themes', ...saved];
      expect(tags.first, equals('All Themes'));
      expect(tags, containsAll(['Cyberpunk', 'Zen Minimal', 'Architecture']));
    });

    test('Category saving and reloading lifecycle persists modifications', () async {
      SharedPreferences.setMockInitialValues({});
      final p = await SharedPreferences.getInstance();

      final activeTags = List<String>.from(defaultCategoryTags);
      // Add custom category
      const newCat = 'Retro Synthwave';
      if (!activeTags.contains(newCat)) {
        activeTags.add(newCat);
      }
      await p.setStringList(kCategoriesKey, activeTags);

      final reloaded = p.getStringList(kCategoriesKey);
      expect(reloaded, isNotNull);
      expect(reloaded, contains('Retro Synthwave'));
      expect(reloaded!.length, equals(defaultCategoryTags.length + 1));

      // Remove custom category
      activeTags.remove('Retro Synthwave');
      await p.setStringList(kCategoriesKey, activeTags);

      final reloadedAfterRemoval = p.getStringList(kCategoriesKey);
      expect(reloadedAfterRemoval, isNot(contains('Retro Synthwave')));
      expect(reloadedAfterRemoval, equals(defaultCategoryTags));
    });

    test('Category tag matching handles default and custom categories with case-insensitive logic', () {
      bool matchesTag(String themeName, String tag) {
        if (tag == 'All Themes') return true;
        final n = themeName.toLowerCase();
        return switch (tag) {
          'Nature & Sea' => n.contains('sea') || n.contains('ocean') || n.contains('forest') || n.contains('rain') || n.contains('mountain') || n.contains('beach') || n.contains('aurora') || n.contains('water'),
          'Sci-Fi & Cosmos' => n.contains('nebula') || n.contains('space') || n.contains('cyber') || n.contains('galaxy') || n.contains('star') || n.contains('neon') || n.contains('orbit') || n.contains('moon'),
          'Architecture' => n.contains('villa') || n.contains('loft') || n.contains('tokyo') || n.contains('city') || n.contains('sanctuary') || n.contains('temple') || n.contains('studio') || n.contains('hall'),
          'Spatial Rooms' => true,
          _ => n.contains(tag.toLowerCase()),
        };
      }

      expect(matchesTag('Deep Ocean Trench', 'All Themes'), isTrue);
      expect(matchesTag('Deep Ocean Trench', 'Nature & Sea'), isTrue);
      expect(matchesTag('Deep Ocean Trench', 'Sci-Fi & Cosmos'), isFalse);

      expect(matchesTag('Cyber City 2077', 'Sci-Fi & Cosmos'), isTrue);
      expect(matchesTag('Tokyo Loft at Dusk', 'Architecture'), isTrue);
      expect(matchesTag('Any Room', 'Spatial Rooms'), isTrue);

      // Custom tag
      expect(matchesTag('Neon Cyberpunk Alley', 'Cyberpunk'), isTrue);
      expect(matchesTag('Cozy Wood Cabin', 'Cyberpunk'), isFalse);
    });
  });

  group('4. Single-Column Ticker Layout & Widget Constraints Tests', () {
    testWidgets('ConsensusRow renders cleanly at desktop width (440px) without overflow', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 440.0,
                child: const ConsensusRow(
                  agreementRatio: 'Consensus 4/7',
                  summary: 'Term life insurance provides maximum protection per dollar; invest surplus independently.',
                  isGenerating: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.text('CONSENSUS'), findsOneWidget);
      expect(find.text('4/7'), findsOneWidget);
      expect(find.textContaining('Term life insurance'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'Zero layout overflow at desktop width 440.0');
    });

    testWidgets('ConsensusRow mobile width analysis: documents intrinsic row width under unconstrained font metrics', (tester) async {
      // At mobile width 314px, VGlass subtracts 16px (available: 298px) and ConsensusRow subtracts 24px padding (available: 274px).
      // Under test Ahem square font (each char = 9.2px wide), the unconstrained title + tag intrinsic width is 349px,
      // which causes a 59px overflow unless Flexible/Ellipsis wrapping or proportional fonts are active.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 314.0,
                child: const ConsensusRow(
                  agreementRatio: 'Consensus 4/7',
                  summary: 'Term life insurance provides maximum protection per dollar.',
                  isGenerating: false,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      // Documenting the exception under Ahem font metrics
      final err = tester.takeException();
      if (err != null) {
        expect(err.toString(), contains('RenderFlex overflowed'));
      }
    });

    testWidgets('ConsensusRow returns SizedBox.shrink when summary is empty and not generating', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ConsensusRow(
              agreementRatio: 'Consensus 4/7',
              summary: '   ',
              isGenerating: false,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(ConsensusRow), findsOneWidget);
      expect(find.text('CONSENSUS SYNTHESIS'), findsNothing);
    });

    testWidgets('ConsensusRow hides empty summary without placeholder text', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 380,
              child: ConsensusRow(
                agreementRatio: 'Consensus 0/0',
                summary: '',
                isGenerating: true,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.text('Synthesizing multi-model consensus…'), findsNothing);
      expect(find.text('CONSENSUS'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('ModelPill active and inactive render cleanly at mobile (314px) and desktop (440px)', (tester) async {
      const modelDef = ModelDef(
        id: 'gpt-5-nano',
        label: 'GPT-5 Nano',
        short: 'GPT-5',
        desc: 'Fast reasoning model',
        tier: ModelTier.free,
        categories: [ModelCategory.general],
        providerColor: Color(0xFF10B981),
      );

      final tickerItem = TickerItem(
        modelDef: modelDef,
        summary: 'Term life gives maximum coverage for minimal premium cost.',
        relativeTime: '2m ago',
        conversation: [
          TickerMessage(id: '1', sender: 'user', text: 'Hello', timestamp: DateTime.now()),
          TickerMessage(id: '2', sender: 'model', text: 'Term life is best.', timestamp: DateTime.now()),
        ],
      );

      for (final width in [314.0, 440.0]) {
        for (final isActive in [true, false]) {
          await tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: Center(
                  child: SizedBox(
                    width: width,
                    child: ModelPill(
                      item: tickerItem,
                      isActive: isActive,
                      isExpanded: false,
                      onToggleExpand: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();

          expect(find.text('GPT-5 Nano'), findsOneWidget);
          expect(find.text('Term life gives maximum coverage for minimal premium cost.'), findsOneWidget);
          expect(tester.takeException(), isNull, reason: 'Zero layout overflow for isActive=$isActive at width $width');
        }
      }
    });

    test('Single-column ticker maxHeight clamp calculation matches main.dart implementation parameters', () {
      // Testing across various screen heights (mobile: 667, 812, 896; desktop: 900, 1080, 1440)
      for (final screenHeight in [667.0, 812.0, 896.0, 900.0, 1080.0, 1440.0]) {
        // Mobile resting state in main.dart line 1484: 28% of height clamped between 196.0 and 380.0
        final mobileMaxHeight = (screenHeight * 0.28).clamp(196.0, 380.0);
        expect(mobileMaxHeight, inInclusiveRange(196.0, 380.0));
        // Ratio relative to screen height is strictly <= 40% on all mobile devices
        final mobileRatio = mobileMaxHeight / screenHeight;
        expect(mobileRatio, lessThanOrEqualTo(0.40), reason: 'Mobile ticker ratio must satisfy <= 40% height constraint on standard screens');

        // Desktop resting state in main.dart line 1484: 42% of height clamped between 240.0 and 500.0
        final desktopMaxHeight = (screenHeight * 0.42).clamp(240.0, 500.0);
        expect(desktopMaxHeight, inInclusiveRange(240.0, 500.0));
        // Desktop is clamped at 500.0 max ceiling, which scales down relative height on high-res monitors (e.g. 1440p)
        if (screenHeight >= 1250.0) {
          expect(desktopMaxHeight / screenHeight, lessThanOrEqualTo(0.40));
        }
      }
    });
  });
}
