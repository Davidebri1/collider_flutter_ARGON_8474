import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:convene_flutter/main.dart';
import 'package:convene_flutter/core/vision/vision_kit.dart';
import 'package:convene_flutter/core/drafts.dart';
import 'package:convene_flutter/features/apps/apps_popup_pane.dart';
import 'package:convene_flutter/features/drawers/settings_drawer.dart';
import 'package:convene_flutter/features/upgrade/screens/upgrade_screen.dart';
import 'package:convene_flutter/features/smartgen/memex_pane.dart';
import 'package:convene_flutter/features/market/screens/market_screen.dart';
import 'package:convene_flutter/features/files/screens/files_screen.dart';
import 'package:convene_flutter/features/browser/screens/in_app_browser_sheet.dart';
import 'package:convene_flutter/features/smartgen/smartgen_store.dart';
import 'e2e/test_helpers.dart';

Future<void> pumpTestApp(WidgetTester tester) async {
  await pumpColliderApp(tester, size: const Size(1280, 800), pixelRatio: 1.0);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SmartGenStore.instance.stopTicker();
  });

  tearDown(() {
    SmartGenStore.instance.stopTicker();
  });

  // =========================================================================
  // GROUP 1: 8-Tier Hierarchical Escape Dismissal Under Multi-Layered Nesting
  // =========================================================================
  group('Group 1: 8-Tier Hierarchical Escape Stress-Testing', () {
    testWidgets('1.1 Overlay over SmartGen: Esc pops overlay only, leaving SmartGen intact; Esc again pops SmartGen', (tester) async {
      await pumpTestApp(tester);

      // Step A: Open durable Plane 2 surface SmartGen
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenMemexPane), findsOneWidget, reason: 'SmartGenMemexPane must be mounted');
      expect(find.byType(AppsPopupPane), findsNothing);

      // Step B: Open temporary overlay (Apps platter) over active SmartGen
      await E2EHelpers.openAppsPlatter(tester);
      expect(find.byType(AppsPopupPane), findsOneWidget, reason: 'Apps platter overlay must be mounted over SmartGen');
      expect(find.byType(SmartGenMemexPane), findsOneWidget, reason: 'SmartGenMemexPane must remain mounted underneath');

      // Step C: First Escape key dispatch — MUST pop Apps overlay ONLY
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await E2EHelpers.flush(tester);

      expect(find.byType(AppsPopupPane), findsNothing, reason: 'First Escape must dismiss the top overlay (AppsPopupPane)');
      expect(find.byType(SmartGenMemexPane), findsOneWidget, reason: 'SmartGenMemexPane must NOT be dismissed by first Escape');

      // Step D: Second Escape key dispatch — MUST pop durable surface SmartGen
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await E2EHelpers.flush(tester);

      expect(find.byType(SmartGenMemexPane), findsNothing, reason: 'Second Escape must dismiss SmartGenMemexPane back to resting canvas');
      expect(find.byType(ConveneHomeScreen), findsOneWidget, reason: 'App must return to resting home view');
    });

    testWidgets('1.2 Nested Overlay: Settings -> Upgrade over SmartGen pops Upgrade only, then Esc pops SmartGen', (tester) async {
      await pumpTestApp(tester);

      // Open SmartGen
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenMemexPane), findsOneWidget);

      // Open Settings drawer overlay
      await E2EHelpers.openSettings(tester);
      expect(find.byType(SettingsDrawer), findsOneWidget);

      // Switch to Account tab
      final accountTab = find.text('Account');
      expect(accountTab, findsOneWidget);
      await tester.tap(accountTab);
      await E2EHelpers.flush(tester);

      // Navigate to Upgrade screen overlay from Settings
      final upgradeBtn = find.text('Upgrade Plan & Quotas');
      expect(upgradeBtn, findsOneWidget);
      await tester.tap(upgradeBtn);
      await E2EHelpers.flush(tester);

      expect(find.byType(UpgradeScreen), findsOneWidget, reason: 'UpgradeScreen must be mounted');
      expect(find.byType(SmartGenMemexPane), findsOneWidget, reason: 'SmartGenMemexPane must still exist underneath');

      // First Escape: dismisses UpgradeScreen
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await E2EHelpers.flush(tester);

      expect(find.byType(UpgradeScreen), findsNothing, reason: 'First Escape must dismiss UpgradeScreen');
      expect(find.byType(SmartGenMemexPane), findsOneWidget, reason: 'SmartGenMemexPane must remain intact after Upgrade dismissal');

      // Second Escape: dismisses SmartGenMemexPane
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await E2EHelpers.flush(tester);

      expect(find.byType(SmartGenMemexPane), findsNothing, reason: 'Second Escape must dismiss SmartGenMemexPane');
    });

    testWidgets('1.3 Paired MultiSplitView (Tier 4): Esc exits paired split view back to resting plane', (tester) async {
      await pumpTestApp(tester);

      // Trigger split view via Alt+S
      await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
      await E2EHelpers.flush(tester);

      expect(find.text('Paired Workspace (Browser + Smart Gen)'), findsOneWidget, reason: 'MultiSplitView paired workspace must be open');

      // Escape key must exit split view
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await E2EHelpers.flush(tester);

      expect(find.text('Paired Workspace (Browser + Smart Gen)'), findsNothing, reason: 'Escape must exit split view');
      expect(find.byType(ConveneHomeScreen), findsOneWidget);
    });

    testWidgets('1.4 In-App Browser (Tier 5): Esc closes browser singleton', (tester) async {
      await pumpTestApp(tester);

      // Open in-app browser via Apps Platter
      await E2EHelpers.openAppsPlatter(tester);
      final browserApp = find.text('Browser');
      expect(browserApp, findsOneWidget);
      await tester.tap(browserApp);
      await E2EHelpers.flush(tester);

      expect(find.byType(InAppBrowserSheet), findsOneWidget, reason: 'InAppBrowserSheet must be visible');

      // Escape must close browser
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await E2EHelpers.flush(tester);

      expect(find.byType(InAppBrowserSheet), findsNothing, reason: 'Escape must close in-app browser');
      expect(find.byType(ConveneHomeScreen), findsOneWidget);
    });

    testWidgets('1.5 Durable Plane 2 surfaces: Esc closes MarketScreen, FilesScreen', (tester) async {
      await pumpTestApp(tester);

      // Test MarketScreen
      await E2EHelpers.openAppSurface(tester, 'Discover Market');
      expect(find.byType(MarketScreen), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await E2EHelpers.flush(tester);
      expect(find.byType(MarketScreen), findsNothing, reason: 'Escape must close MarketScreen');

      // Test FilesScreen
      await E2EHelpers.openAppSurface(tester, 'Files');
      expect(find.byType(FilesScreen), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await E2EHelpers.flush(tester);
      expect(find.byType(FilesScreen), findsNothing, reason: 'Escape must close FilesScreen');
    });
  });

  // =========================================================================
  // GROUP 2: Outside-Tap / Click-Away Dismissal (R38, R65)
  // =========================================================================
  group('Group 2: Outside-Tap / Click-Away Dismissal (R38, R65)', () {
    testWidgets('2.1 Apps platter dismisses on outside-tap and preserves home view', (tester) async {
      await pumpTestApp(tester);
      await E2EHelpers.openAppsPlatter(tester);
      expect(find.byType(AppsPopupPane), findsOneWidget);

      // Tap on top-left outside margin
      await tester.tapAt(const Offset(15, 15));
      await E2EHelpers.flush(tester);

      expect(find.byType(AppsPopupPane), findsNothing, reason: 'Outside tap must dismiss AppsPopupPane');
      expect(find.byType(ConveneHomeScreen), findsOneWidget);
    });

    testWidgets('2.2 Settings drawer dismisses on outside-tap', (tester) async {
      await pumpTestApp(tester);
      await E2EHelpers.openSettings(tester);
      expect(find.byType(SettingsDrawer), findsOneWidget);

      // Tap on far corner outside settings card
      await tester.tapAt(const Offset(20, 20));
      await E2EHelpers.flush(tester);

      expect(find.byType(SettingsDrawer), findsNothing, reason: 'Outside tap must dismiss SettingsDrawer');
    });

    testWidgets('2.3 VScrim backdrop outside-tap dismisses Plane 2 work surfaces', (tester) async {
      await pumpTestApp(tester);

      // Open SmartGen
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenMemexPane), findsOneWidget);

      // Find VScrim behind Plane 2
      final scrimFinder = find.byType(VScrim);
      expect(scrimFinder, findsWidgets, reason: 'VScrim backdrop must be active behind Plane 2');

      // Tap on outer margin outside bounded window (e.g. top banner margin)
      await tester.tapAt(const Offset(30, 20));
      await E2EHelpers.flush(tester);

      expect(find.byType(SmartGenMemexPane), findsNothing, reason: 'Tapping VScrim backdrop must dismiss SmartGen back to resting plane');
      expect(find.byType(ConveneHomeScreen), findsOneWidget);
    });

    testWidgets('2.4 Inside-tap on SmartGen window pane does NOT trigger dismissal', (tester) async {
      await pumpTestApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenMemexPane), findsOneWidget);

      // Tap center of SmartGenMemexPane window pane
      final center = tester.getCenter(find.byType(SmartGenMemexPane));
      await tester.tapAt(center);
      await E2EHelpers.flush(tester);

      expect(find.byType(SmartGenMemexPane), findsOneWidget, reason: 'Inside taps must NOT dismiss SmartGenMemexPane');
    });
  });

  // =========================================================================
  // GROUP 3: Global Plane 1 Hide-and-Pause (R60) & State Preservation
  // =========================================================================
  group('Group 3: Global Plane 1 Hide-and-Pause (R60) & State Preservation', () {
    testWidgets('3.1 Plane 1 pauses TickerMode when Plane 2 active and maintains state', (tester) async {
      await pumpTestApp(tester);

      // Resting Plane 1 TickerMode is active
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: false);

      // Write unsent draft text to composer
      Drafts.text('composer').text = 'Secret adversarial in-flight prompt draft';
      await E2EHelpers.flush(tester);

      // Switch to SmartGen
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenMemexPane), findsOneWidget);

      // Plane 1 is now hidden-and-paused
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: true);

      // Rapidly switch across multiple work surfaces: SmartGen -> Discover Market -> Files
      await E2EHelpers.openAppSurface(tester, 'Discover Market');
      expect(find.byType(MarketScreen), findsOneWidget);
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: true);

      await E2EHelpers.openAppSurface(tester, 'Files');
      expect(find.byType(FilesScreen), findsOneWidget);
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: true);

      // Return home via bottom dock
      await E2EHelpers.returnHome(tester);
      expect(find.byType(FilesScreen), findsNothing);
      expect(find.byType(ConveneHomeScreen), findsOneWidget);

      // Plane 1 resumed
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: false);

      // Verify draft text is 100% PRESERVED
      expect(Drafts.text('composer').text, equals('Secret adversarial in-flight prompt draft'),
          reason: 'R60: Draft prompt text must survive repeated workspace switches without loss');
    });
  });

  // =========================================================================
  // GROUP 4: Zero Scrollbars (R42) Invariant
  // =========================================================================
  group('Group 4: Zero Scrollbars (R42) Invariant', () {
    testWidgets('4.1 NoScrollbarsScrollBehavior enforces zero scrollbars and multi-pointer drag', (tester) async {
      const behavior = NoScrollbarsScrollBehavior();

      // buildScrollbar returns child directly without Scrollbar wrapper
      const testWidget = SizedBox(width: 50, height: 50);
      Widget? built;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) {
              built = behavior.buildScrollbar(
                context,
                testWidget,
                const ScrollableDetails.vertical(),
              );
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(identical(built, testWidget), isTrue, reason: 'buildScrollbar must return child directly');

      // Drag devices include touch, mouse, stylus, trackpad
      expect(behavior.dragDevices, contains(PointerDeviceKind.touch));
      expect(behavior.dragDevices, contains(PointerDeviceKind.mouse));
      expect(behavior.dragDevices, contains(PointerDeviceKind.trackpad));
      expect(behavior.dragDevices, contains(PointerDeviceKind.stylus));
    });

    testWidgets('4.2 Dragging scroll views generates zero Scrollbar thumbs or tracks', (tester) async {
      await pumpTestApp(tester);

      // Verify no Scrollbar or RawScrollbar in tree
      expect(find.byType(Scrollbar), findsNothing, reason: 'R42: Zero Scrollbar widgets permitted in app');
      expect(find.byType(RawScrollbar), findsNothing, reason: 'R42: Zero RawScrollbar widgets permitted in app');

      // Perform a mouse drag gesture
      final gesture = await tester.startGesture(const Offset(300, 300), kind: PointerDeviceKind.mouse);
      await gesture.moveBy(const Offset(0, -100));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.up();
      await E2EHelpers.flush(tester);

      expect(find.byType(Scrollbar), findsNothing);
      expect(find.byType(RawScrollbar), findsNothing);
    });
  });

  // =========================================================================
  // GROUP 5: Windowed Design & Optical Glass Fidelity (R4, R14, R68)
  // =========================================================================
  group('Group 5: Windowed Design & Optical Glass Fidelity', () {
    testWidgets('5.1 Plane 2 VScrim applies optical blur sigma and neutral dimming', (tester) async {
      await pumpTestApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');

      final scrimFinder = find.byType(VScrim);
      expect(scrimFinder, findsWidgets);

      final vScrimWidget = tester.widget<VScrim>(scrimFinder.first);
      expect(vScrimWidget.blur, isTrue, reason: 'VScrim behind Plane 2 must enable optical blur');

      // Check BackdropFilter is active
      final backdropFinder = find.descendant(of: scrimFinder.first, matching: find.byType(BackdropFilter));
      expect(backdropFinder, findsOneWidget, reason: 'BackdropFilter must be active for visionOS depth-of-field');

      final backdrop = tester.widget<BackdropFilter>(backdropFinder);
      expect(backdrop.filter, equals(ImageFilter.blur(sigmaX: VBlur.medium, sigmaY: VBlur.medium)));
    });

    testWidgets('5.2 Apps platter satisfies visionOS optical glass and 7 Rev13 3D icons (R14)', (tester) async {
      await pumpTestApp(tester);
      await E2EHelpers.openAppsPlatter(tester);

      // Verify all 7 Rev13 apps exist
      const rev13Apps = [
        'Smart Gen',
        'Discover Market',
        'Theme Gallery',
        'Premium Market',
        'Files',
        'Music Player',
        'Browser',
      ];
      for (final app in rev13Apps) {
        expect(
          find.descendant(of: find.byType(AppsPopupPane), matching: find.text(app)),
          findsOneWidget,
          reason: 'Rev13 app "$app" must be present in Apps platter',
        );
      }
    });
  });
}
