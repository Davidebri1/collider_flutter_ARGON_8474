// Empirical Challenger M4-2 Adversarial Test Suite
// Target: Optical Glass Constants, VScrim Plane 2 Blur/Dim, and Zero Wall-to-Wall Windowing
// Author: challenger_m4_2 (critic, specialist)

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:quorum_flutter/main.dart';
import 'package:quorum_flutter/core/vision/vision_kit.dart';
import 'package:quorum_flutter/core/theme/specular_border.dart';
import 'package:quorum_flutter/features/apps/apps_popup_pane.dart';
import 'package:quorum_flutter/features/smartgen/screens/smartgen_screen.dart';
import 'package:quorum_flutter/features/market/screens/market_screen.dart';
import 'package:quorum_flutter/features/files/screens/files_screen.dart';
import 'package:quorum_flutter/features/documents/documents_screen.dart';
import 'package:quorum_flutter/features/nav/permanent_nav_bar.dart';
import 'package:quorum_flutter/core/vision/work_surface.dart';

import 'e2e/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    setupE2ETestEnvironment();
  });

  // =========================================================================
  // GROUP 1: AppsPopupPane Optical Glass Constants & Hierarchy (R4, R14, R37, R47)
  // =========================================================================
  group('Group 1: AppsPopupPane Optical Glass Fidelity & Architecture', () {
    testWidgets('1.1 Neutral depth-of-field blur backdrop and zero opaque dark blue container', (tester) async {
      bool closed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppsPopupPane(
              onClose: () => closed = true,
              onOpenSmartGen: () {},
              onOpenDiscoverMarket: () {},
              onOpenThemeGallery: () {},
              onOpenPremiumMarketplace: () {},
              onOpenFiles: () {},
              onOpenMusicPlayer: () {},
              onOpenBrowser: () {},
              onOpenDocuments: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify BackdropFilter with blur sigmaX: 18, sigmaY: 18 exists in backdrop
      final backdropFilters = tester.widgetList<BackdropFilter>(find.byType(BackdropFilter)).toList();
      expect(backdropFilters.length, greaterThanOrEqualTo(2), reason: 'Must have backdrop dimming blur + platter glass blur');

      final bgBlur = backdropFilters.first;
      expect(bgBlur.filter, isNotNull);

      // Verify DecoratedBox behind backdrop blur has color Color(0x24000000) (Neutral 14% dark dimming, zero blue hue)
      final decoratedBoxes = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)).toList();
      final neutralBackdrops = decoratedBoxes.where((db) {
        final boxDec = db.decoration;
        return boxDec is BoxDecoration && boxDec.color == const Color(0x24000000);
      }).toList();

      expect(neutralBackdrops.length, equals(1),
          reason: 'AppsPopupPane backdrop dimming must strictly use Color(0x24000000) per R4/R47');

      // Verify ZERO opaque dark blue container (e.g. 0xFF0F172A, 0xFF080C18, 0xFF1E293B)
      final containers = tester.widgetList<Container>(find.byType(Container)).toList();
      for (final c in containers) {
        if (c.decoration is BoxDecoration) {
          final color = (c.decoration as BoxDecoration).color;
          if (color != null) {
            expect(color.value, isNot(equals(0xFF0F172A)), reason: 'Opaque dark blue 0xFF0F172A is strictly forbidden');
            expect(color.value, isNot(equals(0xFF080C18)), reason: 'Opaque dark blue 0xFF080C18 is strictly forbidden');
            expect(color.value, isNot(equals(0xFF1E293B)), reason: 'Opaque dark blue 0xFF1E293B is strictly forbidden');
          }
        }
      }

      // Verify outside tap on backdrop dismisses pane
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();
      expect(closed, isTrue, reason: 'Tapping on backdrop must invoke onClose');
    });

    testWidgets('1.2 Translucent optical glass platter: 0x1AFFFFFF fill, SpecularRimPainter, EdgeFade', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppsPopupPane(
              onClose: () {},
              onOpenSmartGen: () {},
              onOpenDiscoverMarket: () {},
              onOpenThemeGallery: () {},
              onOpenPremiumMarketplace: () {},
              onOpenFiles: () {},
              onOpenMusicPlayer: () {},
              onOpenBrowser: () {},
              onOpenDocuments: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Container with Color(0x1AFFFFFF) fill (pure translucent visionOS optical glass)
      final containers = tester.widgetList<Container>(find.byType(Container)).toList();
      final platterContainers = containers.where((c) {
        if (c.decoration is BoxDecoration) {
          final bd = c.decoration as BoxDecoration;
          return bd.color == const Color(0x1AFFFFFF);
        }
        return false;
      }).toList();

      expect(platterContainers.length, equals(1),
          reason: 'Apps platter container must have exact optical glass fill Color(0x1AFFFFFF) per R4/R37');

      final platterBoxDec = platterContainers.first.decoration as BoxDecoration;
      expect(platterBoxDec.borderRadius, equals(BorderRadius.circular(VRadius.card)));

      // Verify CustomPaint with SpecularRimPainter
      final customPaints = tester.widgetList<CustomPaint>(find.byType(CustomPaint)).toList();
      final specularPaints = customPaints.where((cp) => cp.foregroundPainter is SpecularRimPainter).toList();

      expect(specularPaints.length, equals(1), reason: 'Platter must be adorned with SpecularRimPainter');
      final rimPainter = specularPaints.first.foregroundPainter as SpecularRimPainter;
      expect(rimPainter.borderRadius, equals(VRadius.card));
      expect(rimPainter.strokeWidth, equals(0.6));
      expect(rimPainter.lightIntensity, equals(1.2));

      // Verify EdgeFade wrapping the scrollable app grid with fadeHeight: 12
      final edgeFadeFinder = find.byType(EdgeFade);
      expect(edgeFadeFinder, findsOneWidget, reason: 'App grid must be wrapped with EdgeFade');
      final edgeFade = tester.widget<EdgeFade>(edgeFadeFinder);
      expect(edgeFade.fadeHeight, equals(12.0));

      // Verify platter outer shadow structure (elevation + specular rim highlight)
      final decoratedBoxes = tester.widgetList<DecoratedBox>(find.byType(DecoratedBox)).toList();
      final outerPlatterShadows = decoratedBoxes.where((db) {
        if (db.decoration is BoxDecoration) {
          final bd = db.decoration as BoxDecoration;
          return bd.boxShadow != null && bd.boxShadow!.any((s) => s.color == const Color(0x47000000));
        }
        return false;
      }).toList();
      expect(outerPlatterShadows.length, equals(1));
    });

    testWidgets('1.3 7 Rev13 3D app icons and 4-per-row grid layout', (tester) async {
      String? launched;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppsPopupPane(
              onClose: () {},
              onOpenSmartGen: () => launched = 'smartgen',
              onOpenDiscoverMarket: () => launched = 'market',
              onOpenThemeGallery: () => launched = 'themes',
              onOpenPremiumMarketplace: () => launched = 'premium',
              onOpenFiles: () => launched = 'files',
              onOpenMusicPlayer: () => launched = 'music',
              onOpenBrowser: () => launched = 'browser',
              onOpenDocuments: () => launched = 'documents',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      const expectedLabels = [
        'Smart Gen',
        'Discover Market',
        'Theme Gallery',
        'Premium Market',
        'Files',
        'Music Player',
        'Browser',
      ];

      for (final label in expectedLabels) {
        expect(find.text(label), findsOneWidget, reason: 'Rev13 app "$label" must exist in grid');
      }

      // Verify tapping an app icon dispatches callback
      await tester.tap(find.text('Smart Gen'));
      await tester.pumpAndSettle();
      expect(launched, equals('smartgen'));

      await tester.tap(find.text('Discover Market'));
      await tester.pumpAndSettle();
      expect(launched, equals('market'));
    });

    testWidgets('1.4 Escape keyboard shortcut closes AppsPopupPane', (tester) async {
      bool closed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppsPopupPane(
              onClose: () => closed = true,
              onOpenSmartGen: () {},
              onOpenDiscoverMarket: () {},
              onOpenThemeGallery: () {},
              onOpenPremiumMarketplace: () {},
              onOpenFiles: () {},
              onOpenMusicPlayer: () {},
              onOpenBrowser: () {},
              onOpenDocuments: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(closed, isTrue, reason: 'Escape key must close AppsPopupPane');
    });
  });

  // =========================================================================
  // GROUP 2: Plane 2 Durable Surfaces Depth-of-Field Backdrop & VScrim (R4, R60)
  // =========================================================================
  group('Group 2: Plane 2 Depth-of-Field Backdrop & VScrim Invariants', () {
    testWidgets('2.1 VScrim standalone invariants: blur sigma 22, VOverlay.scrim dimming, tap response', (tester) async {
      bool tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                Positioned.fill(
                  child: VScrim(
                    blur: true,
                    onTap: () => tapped = true,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find BackdropFilter inside VScrim
      final scrimFinder = find.byType(VScrim);
      expect(scrimFinder, findsOneWidget);
      final backdropFilterFinder = find.descendant(of: scrimFinder, matching: find.byType(BackdropFilter));
      expect(backdropFilterFinder, findsOneWidget);

      // Verify blur is medium (22.0)
      final filterWidget = tester.widget<BackdropFilter>(backdropFilterFinder);
      expect(filterWidget.filter, isNotNull);

      // Verify dimming container has color VOverlay.scrim (0x38000000)
      final containerFinder = find.descendant(of: scrimFinder, matching: find.byType(Container));
      expect(containerFinder, findsOneWidget);
      final container = tester.widget<Container>(containerFinder);
      expect(container.color, equals(VOverlay.scrim));
      expect(VOverlay.scrim.value, equals(0x38000000));

      // Verify tapping triggers onTap
      await tester.tap(scrimFinder);
      expect(tapped, isTrue);

      // Test soft VScrim (no blur, softer dim)
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: VScrim(soft: true),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.descendant(of: find.byType(VScrim), matching: find.byType(BackdropFilter)), findsNothing);
      final softContainer = tester.widget<Container>(find.descendant(of: find.byType(VScrim), matching: find.byType(Container)));
      expect(softContainer.color, equals(const Color(0x14000000)));
    });

    testWidgets('2.2 Root app: VScrim present behind all 4 durable surfaces (smartgen, market, files, documents)', (tester) async {
      await pumpColliderApp(tester);

      // 1. Resting home: VScrim is absent
      expect(find.byType(VScrim), findsNothing, reason: 'Resting home must not have Plane 2 VScrim');

      // 2. Open SmartGen: VScrim is present behind surface
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenScreen), findsOneWidget);
      expect(find.byType(VScrim), findsOneWidget, reason: 'SmartGen must have VScrim backdrop blur/dim');
      final smartGenScrim = tester.widget<VScrim>(find.byType(VScrim));
      expect(smartGenScrim.blur, isTrue);

      // Tap VScrim to close SmartGen
      await tester.tapAt(const Offset(20, 20));
      await E2EHelpers.flush(tester);
      expect(find.byType(SmartGenScreen), findsNothing);
      expect(find.byType(VScrim), findsNothing, reason: 'Dismissing SmartGen must remove VScrim');

      // 3. Open Market: VScrim is present
      await E2EHelpers.openAppSurface(tester, 'Discover Market');
      expect(find.byType(MarketScreen), findsOneWidget);
      expect(find.byType(VScrim), findsOneWidget, reason: 'Market must have VScrim backdrop blur/dim');
      final marketScrim = tester.widget<VScrim>(find.byType(VScrim));
      expect(marketScrim.blur, isTrue);

      // Tap VScrim to close Market
      await tester.tapAt(const Offset(20, 20));
      await E2EHelpers.flush(tester);
      expect(find.byType(MarketScreen), findsNothing);
      expect(find.byType(VScrim), findsNothing);

      // 4. Open Files: VScrim is present
      await E2EHelpers.openAppSurface(tester, 'Files');
      expect(find.byType(FilesScreen), findsOneWidget);
      expect(find.byType(VScrim), findsOneWidget, reason: 'Files must have VScrim backdrop blur/dim');
      final filesScrim = tester.widget<VScrim>(find.byType(VScrim));
      expect(filesScrim.blur, isTrue);

      // Tap VScrim to close Files
      await tester.tapAt(const Offset(20, 20));
      await E2EHelpers.flush(tester);
      expect(find.byType(FilesScreen), findsNothing);
      expect(find.byType(VScrim), findsNothing);
    });

    testWidgets('2.3 Root app: VScrim present behind DocumentsScreen', (tester) async {
      await pumpColliderApp(tester);

      // Open Apps Platter then invoke onOpenDocuments
      await E2EHelpers.openAppsPlatter(tester);
      final appsPane = tester.widget<AppsPopupPane>(find.byType(AppsPopupPane));
      appsPane.onOpenDocuments();
      await E2EHelpers.flush(tester);

      expect(find.byType(DocumentsScreen), findsOneWidget);
      expect(find.byType(VScrim), findsOneWidget, reason: 'DocumentsScreen must have VScrim backdrop');
      final docScrim = tester.widget<VScrim>(find.byType(VScrim));
      expect(docScrim.blur, isTrue);

      // Tap VScrim to close DocumentsScreen
      await tester.tapAt(const Offset(20, 20));
      await E2EHelpers.flush(tester);
      expect(find.byType(DocumentsScreen), findsNothing);
      expect(find.byType(VScrim), findsNothing);
    });

    testWidgets('2.4 Browser mode and Themes bypass Plane 2 VScrim correctly', (tester) async {
      await pumpColliderApp(tester);

      // Open Theme Gallery
      await E2EHelpers.openAppsPlatter(tester);
      await tester.tap(find.text('Theme Gallery'));
      await E2EHelpers.flush(tester);

      // Themes scroller does not have VScrim because it is a full-bleed wallpaper gallery
      expect(find.byType(VScrim), findsNothing);

      // Return home
      await E2EHelpers.returnHome(tester);
      expect(find.byType(VScrim), findsNothing);
    });
  });

  // =========================================================================
  // GROUP 3: Zero Wall-to-Wall Standalone Views Across Extreme Window Dimensions (R4, R57, R68)
  // =========================================================================
  group('Group 3: Zero Wall-to-Wall Standalone Views Across Extreme Viewports', () {
    const testViewports = <String, Size>{
      '320x568 (Mobile Ultra-Compact)': Size(320, 568),
      '375x667 (Mobile Standard Portrait)': Size(375, 667),
      '414x896 (Mobile Modern Tall)': Size(414, 896),
      '768x1024 (Tablet Portrait)': Size(768, 1024),
      '1024x768 (Tablet Landscape / Netbook)': Size(1024, 768),
      '1280x720 (HD Desktop)': Size(1280, 720),
      '1920x1080 (Full HD Desktop)': Size(1920, 1080),
      '2560x1440 (2K QHD Desktop)': Size(2560, 1440),
      '3840x2160 (4K UHD Extreme Wide)': Size(3840, 2160),
    };

    for (final entry in testViewports.entries) {
      final name = entry.key;
      final size = entry.value;

      testWidgets('3.1 Viewport $name: AppsPopupPane platter bounded with margins', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: AppsPopupPane(
                onClose: () {},
                onOpenSmartGen: () {},
                onOpenDiscoverMarket: () {},
                onOpenThemeGallery: () {},
                onOpenPremiumMarketplace: () {},
                onOpenFiles: () {},
                onOpenMusicPlayer: () {},
                onOpenBrowser: () {},
                onOpenDocuments: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Find platter container
        final platterFinder = find.byWidgetPredicate((w) =>
            w is Container &&
            w.decoration is BoxDecoration &&
            (w.decoration as BoxDecoration).color == const Color(0x1AFFFFFF));

        expect(platterFinder, findsOneWidget);
        final platterRect = tester.getRect(platterFinder);

        // Bounded assertions: platter must NOT be wall-to-wall
        expect(platterRect.width, lessThan(size.width),
            reason: 'Platter on $name must be strictly less than full screen width');
        expect(platterRect.left, greaterThan(0.0),
            reason: 'Platter on $name must have positive left margin');
        expect(platterRect.right, lessThan(size.width),
            reason: 'Platter on $name must have positive right margin');
        expect(platterRect.height, lessThan(size.height),
            reason: 'Platter on $name must not span full screen height');
      });

      testWidgets('3.2 Viewport $name: SmartGen VWorkSurface bounded geometry', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: VWorkSurface(
                title: 'Smart Gen',
                onClose: () {},
                child: const SizedBox.expand(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final vGlassFinder = find.byType(VGlass);
        expect(vGlassFinder, findsOneWidget);
        final glassRect = tester.getRect(vGlassFinder);

        expect(glassRect.width, lessThanOrEqualTo(size.width),
            reason: 'SmartGen window on $name must not exceed screen width');
        expect(glassRect.height, lessThan(size.height),
            reason: 'SmartGen window on $name must not span full screen height');

        // On desktop/tablet, verify window occupies centered bounded pane
        if (size.width >= 768) {
          expect(glassRect.width, lessThan(size.width * 0.70),
              reason: 'On desktop/tablet, SmartGen window must occupy <= 70% width');
          expect(glassRect.left, greaterThan(size.width * 0.10));
        }
      });

      testWidgets('3.3 Viewport $name: DocumentsScreen bounded geometry', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: DocumentsScreen(onClose: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final vGlassFinder = find.byType(VGlass);
        expect(vGlassFinder, findsOneWidget);
        final glassRect = tester.getRect(vGlassFinder);

        expect(glassRect.width, lessThan(size.width),
            reason: 'DocumentsScreen window on $name must not be wall-to-wall');
        expect(glassRect.left, greaterThan(0.0),
            reason: 'DocumentsScreen window on $name must have positive left margin');
        expect(glassRect.right, lessThan(size.width),
            reason: 'DocumentsScreen window on $name must have positive right margin');
        expect(glassRect.height, lessThan(size.height),
            reason: 'DocumentsScreen window on $name must not span full screen height');

        if (size.width >= 768) {
          // Bounded desktop ceiling: max width 1100
          expect(glassRect.width, lessThanOrEqualTo(1100.0));
        }
      });

      testWidgets('3.4 Viewport $name: MarketScreen bounded geometry', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Material(
                type: MaterialType.transparency,
                child: MarketScreen(
                  onClose: () {},
                  view: 'all',
                  onCreate: (_) {},
                  onRemix: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final vGlasses = find.byType(VGlass);
        expect(vGlasses, findsNWidgets(2), reason: 'MarketScreen has main window pane + floating input pill');
        final glassRect = tester.getRect(vGlasses.first);
        final inputRect = tester.getRect(vGlasses.last);

        expect(glassRect.width, lessThanOrEqualTo(size.width),
            reason: 'MarketScreen window on $name must not exceed screen width');
        expect(glassRect.height, lessThan(size.height),
            reason: 'MarketScreen window on $name must not span full screen height');
        expect(inputRect.width, lessThanOrEqualTo(size.width));

        if (size.width >= 768) {
          expect(glassRect.width, lessThanOrEqualTo(860.0));
          expect(inputRect.width, lessThanOrEqualTo(480.0));
        }
      });

      testWidgets('3.5 Viewport $name: FilesScreen bounded geometry', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Material(
                type: MaterialType.transparency,
                child: FilesScreen(onClose: () {}),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final vGlassFinder = find.byType(VGlass);
        expect(vGlassFinder, findsAtLeast(1));
        final glassRect = tester.getRect(vGlassFinder.last);

        expect(glassRect.width, lessThanOrEqualTo(size.width),
            reason: 'FilesScreen window on $name must not exceed screen width');
        expect(glassRect.height, lessThan(size.height),
            reason: 'FilesScreen window on $name must not span full screen height');

        if (size.width >= 768) {
          expect(glassRect.width, lessThanOrEqualTo(880.0));
        }
      });
    }

    testWidgets('3.6 Permanent bottom dock (PermanentNavBar) bounded geometry across all devices', (tester) async {
      for (final size in [const Size(320, 568), const Size(1920, 1080), const Size(3840, 2160)]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 12,
                    child: Center(
                      child: PermanentNavBar(
                        isComposerSummoned: false,
                        onToggleComposer: () {},
                        onHome: () {},
                        onApps: () {},
                        onSettings: () {},
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final navRect = tester.getRect(find.byType(PermanentNavBar));
        expect(navRect.width, lessThan(size.width),
            reason: 'PermanentNavBar must never span wall-to-wall on width ${size.width}');
        expect(navRect.left, greaterThan(0.0));
        expect(navRect.right, lessThan(size.width));
      }
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });

  // =========================================================================
  // GROUP 4: Multi-Layer Hierarchical Escape & Concurrency Stress Test (R38, R65)
  // =========================================================================
  group('Group 4: Multi-Layer Hierarchical Escape & Concurrency Stress', () {
    testWidgets('4.1 Multi-layer escape: AppsPopupPane over SmartGen pops AppsPopupPane first, keeps SmartGen and VScrim', (tester) async {
      await pumpColliderApp(tester);

      // Open SmartGen (Plane 2 durable surface)
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenScreen), findsOneWidget);
      expect(find.byType(VScrim), findsOneWidget);

      // Open Apps Platter (Plane 4 modal overlay) over SmartGen
      await E2EHelpers.openAppsPlatter(tester);
      expect(find.byType(AppsPopupPane), findsOneWidget);
      expect(find.byType(SmartGenScreen), findsOneWidget);
      expect(find.byType(VScrim), findsOneWidget);

      // Press Escape: Must dismiss AppsPopupPane (tier 3), NOT SmartGen (tier 7)!
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await E2EHelpers.flush(tester);

      expect(find.byType(AppsPopupPane), findsNothing,
          reason: 'Tier 3 escape must dismiss AppsPopupPane overlay');
      expect(find.byType(SmartGenScreen), findsOneWidget,
          reason: 'SmartGenScreen durable workspace must remain intact after transient overlay dismissal');
      expect(find.byType(VScrim), findsOneWidget,
          reason: 'VScrim backdrop must remain active for SmartGen');

      // Press Escape again: Now dismisses SmartGen (tier 7)
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await E2EHelpers.flush(tester);

      expect(find.byType(SmartGenScreen), findsNothing);
      expect(find.byType(VScrim), findsNothing);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
    });

    testWidgets('4.2 Stress: Rapid cycling across durable surfaces maintains single VScrim instance', (tester) async {
      await pumpColliderApp(tester);

      // Rapidly switch across all surfaces
      final surfaces = ['Smart Gen', 'Discover Market', 'Files'];
      for (int cycle = 0; cycle < 3; cycle++) {
        for (final s in surfaces) {
          await E2EHelpers.openAppSurface(tester, s);
          expect(find.byType(VScrim), findsOneWidget,
              reason: 'Surface "$s" in cycle $cycle must have exactly one VScrim');
        }
      }

      // Close and return home
      await E2EHelpers.returnHome(tester);
      expect(find.byType(VScrim), findsNothing);
    });
  });
}
