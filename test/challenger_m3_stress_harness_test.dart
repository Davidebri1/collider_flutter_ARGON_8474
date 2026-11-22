// Adversarial Stress Harness & Deep Invariant Verification for M3 Iteration 2
// Author: Challenger M3-2 Iteration 2 (critic, specialist)
// Scope: SpatialPressable micro-compression, MultiSplitView paired panes Material ancestor,
//        SmartGenStore column routing, and BrowserModel tab displacement immunity.

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quorum_flutter/main.dart';
import 'package:quorum_flutter/core/animation/spatial_motion.dart';
import 'package:quorum_flutter/features/smartgen/smartgen_store.dart';
import 'package:quorum_flutter/features/smartgen/screens/smartgen_screen.dart';
import 'package:quorum_flutter/features/browser/screens/in_app_browser_sheet.dart';
import 'package:quorum_flutter/features/browser/models/browser_model.dart';
import 'package:quorum_flutter/features/browser/models/browser_tab.dart';
import 'e2e/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // =========================================================================
  // SUITE 1: SpatialPressable Adversarial Gesture & Micro-Compression Tests
  // =========================================================================
  group('Challenger M3-2 Suite 1: SpatialPressable Adversarial Gesture Mechanics', () {
    testWidgets('1.1 Tap-only configuration compresses to 0.97 on down and restores 1.0 on up', (tester) async {
      int tapCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpatialPressable(
                onTap: () => tapCount++,
                child: const SizedBox(width: 60, height: 60, key: ValueKey('tap_target')),
              ),
            ),
          ),
        ),
      );

      final finder = find.byKey(const ValueKey('tap_target'));
      final scaleFinder = find.descendant(of: find.byType(SpatialPressable), matching: find.byType(AnimatedScale));

      // Pointer down
      final gesture = await tester.startGesture(tester.getCenter(finder));
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(0.97));
      expect(tester.widget<AnimatedOpacity>(find.descendant(of: find.byType(SpatialPressable), matching: find.byType(AnimatedOpacity))).opacity, equals(0.90));

      // Pointer up
      await gesture.up();
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));
      expect(tapCount, equals(1));
    });

    testWidgets('1.2 Long-press-only configuration compresses to 0.97 on down and triggers callback', (tester) async {
      int lpCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpatialPressable(
                onLongPress: () => lpCount++,
                child: const SizedBox(width: 60, height: 60, key: ValueKey('lp_only_target')),
              ),
            ),
          ),
        ),
      );

      final finder = find.byKey(const ValueKey('lp_only_target'));
      final scaleFinder = find.descendant(of: find.byType(SpatialPressable), matching: find.byType(AnimatedScale));

      // Immediate micro-compression at 0ms via onLongPressDown
      final gesture = await tester.startGesture(tester.getCenter(finder));
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(0.97), reason: 'Immediate micro-compression to 0.97 on touch down');

      // Hold past long press duration (500ms threshold) -> triggers onLongPress callback
      await tester.pump(const Duration(milliseconds: 600));
      expect(lpCount, equals(1));

      // Release finger -> restores scale to 1.0 cleanly
      await gesture.up();
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));
    });

    testWidgets('1.3 Dual tap + long-press arena disambiguation: rapid tap vs long press', (tester) async {
      int tapCount = 0;
      int lpCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpatialPressable(
                onTap: () => tapCount++,
                onLongPress: () => lpCount++,
                child: const SizedBox(width: 80, height: 80, key: ValueKey('dual_target')),
              ),
            ),
          ),
        ),
      );

      final finder = find.byKey(const ValueKey('dual_target'));
      final scaleFinder = find.descendant(of: find.byType(SpatialPressable), matching: find.byType(AnimatedScale));

      // Scenario A: Rapid Tap (<100ms)
      final tapGesture = await tester.startGesture(tester.getCenter(finder));
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(0.97));
      await tester.pump(const Duration(milliseconds: 50));
      await tapGesture.up();
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));
      expect(tapCount, equals(1));
      expect(lpCount, equals(0));

      // Scenario B: Long Press (>500ms)
      final lpGesture = await tester.startGesture(tester.getCenter(finder));
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(0.97));
      await tester.pump(const Duration(milliseconds: 600));
      expect(lpCount, equals(1));
      await lpGesture.up();
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));
      expect(tapCount, equals(1)); // Should NOT increment on long press release
    });

    testWidgets('1.4 Dual tap + long-press drag cancellation resets scale without invoking callbacks', (tester) async {
      int tapCount = 0;
      int lpCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpatialPressable(
                onTap: () => tapCount++,
                onLongPress: () => lpCount++,
                child: const SizedBox(width: 80, height: 80, key: ValueKey('drag_cancel_target')),
              ),
            ),
          ),
        ),
      );

      final finder = find.byKey(const ValueKey('drag_cancel_target'));
      final scaleFinder = find.descendant(of: find.byType(SpatialPressable), matching: find.byType(AnimatedScale));

      final gesture = await tester.startGesture(tester.getCenter(finder));
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(0.97));

      // Drag pointer far away from bounds
      await gesture.moveTo(const Offset(900, 900));
      await gesture.cancel();
      await tester.pump();

      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));
      expect(tapCount, equals(0));
      expect(lpCount, equals(0));
    });

    testWidgets('1.5 Inert configuration (null callbacks) compresses on down and restores on up', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpatialPressable(
                child: SizedBox(width: 80, height: 80, key: ValueKey('inert_target')),
              ),
            ),
          ),
        ),
      );

      final finder = find.byKey(const ValueKey('inert_target'));
      final scaleFinder = find.descendant(of: find.byType(SpatialPressable), matching: find.byType(AnimatedScale));

      final gesture = await tester.startGesture(tester.getCenter(finder));
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(0.97));

      await gesture.up();
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));
    });

    testWidgets('1.6 Rapid tap burst stress (20 consecutive presses)', (tester) async {
      int tapCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpatialPressable(
                onTap: () => tapCount++,
                child: const SizedBox(width: 80, height: 80, key: ValueKey('burst_target')),
              ),
            ),
          ),
        ),
      );

      final finder = find.byKey(const ValueKey('burst_target'));
      final scaleFinder = find.descendant(of: find.byType(SpatialPressable), matching: find.byType(AnimatedScale));

      for (int i = 0; i < 20; i++) {
        final g = await tester.startGesture(tester.getCenter(finder));
        await tester.pump();
        expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(0.97));
        await g.up();
        await tester.pump();
        expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));
      }

      expect(tapCount, equals(20));
    });
  });

  // =========================================================================
  // SUITE 2: MultiSplitView Paired Panes Material Ancestor & Split Interaction
  // =========================================================================
  group('Challenger M3-2 Suite 2: MultiSplitView Material Ancestor & Interaction Stress', () {
    setUp(() {
      setupE2ETestEnvironment();
    });

    tearDown(() {
      SmartGenStore.instance.stopTicker();
    });

    testWidgets('2.1 Rapid Alt+S oscillation (5 toggles) does not throw missing Material or state leaks', (tester) async {
      await pumpColliderApp(tester);

      final caughtErrors = <FlutterErrorDetails>[];
      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) => caughtErrors.add(details);

      try {
        for (int i = 0; i < 5; i++) {
          await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
          await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 50));
        }
      } finally {
        FlutterError.onError = originalOnError;
      }

      final missingMaterial = caughtErrors.any((e) => e.exceptionAsString().contains('No Material widget found'));
      expect(missingMaterial, isFalse, reason: 'Zero No Material widget found errors during rapid Alt+S oscillation');

      SmartGenStore.instance.stopTicker();
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    });

    testWidgets('2.2 Split view text fields in both panes (Browser URL & SmartGen search) accept keyboard input without Material errors', (tester) async {
      await pumpColliderApp(tester);

      // Open split view
      await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(MultiSplitView), findsOneWidget);
      expect(find.byType(InAppBrowserSheet), findsOneWidget);
      expect(find.byType(SmartGenScreen), findsOneWidget);

      // Find TextFields within the split view
      final textFields = find.descendant(of: find.byType(MultiSplitView), matching: find.byType(TextField));
      expect(textFields, findsAtLeastNWidgets(1));

      // Enter text into the first available TextField in split view
      await tester.enterText(textFields.first, 'https://collider.internal/test');
      await tester.pump();

      // Verify no assertion error occurred and text was accepted
      final tfWidget = tester.widget<TextField>(textFields.first);
      expect(tfWidget.controller?.text ?? '', contains('test'));

      // Flush debounce timers
      await tester.pump(const Duration(milliseconds: 600));

      SmartGenStore.instance.stopTicker();
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    });

    testWidgets('2.3 Split view close button cleanly dismisses paired panes', (tester) async {
      await pumpColliderApp(tester);

      // Open split view
      await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
      await tester.pump();
      expect(find.byType(MultiSplitView), findsOneWidget);

      // InAppBrowserSheet has a close button: find Close icon or tooltip
      final closeFinder = find.descendant(
        of: find.byType(InAppBrowserSheet),
        matching: find.byIcon(Icons.close_rounded),
      );
      if (closeFinder.evaluate().isNotEmpty) {
        await tester.tap(closeFinder.first);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.byType(MultiSplitView), findsNothing);
      }

      SmartGenStore.instance.stopTicker();
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
  });

  // =========================================================================
  // SUITE 3: SmartGenStore Column Routing & Capacity Boundaries
  // =========================================================================
  group('Challenger M3-2 Suite 3: SmartGenStore Column Routing Integrity', () {
    setUp(() async {
      await SmartGenStore.instance.init();
    });

    tearDown(() {
      SmartGenStore.instance.stopTicker();
    });

    test('3.1 add() correctly places cards into specified target columns', () {
      final store = SmartGenStore.instance;

      store.add('In Progress', 'Challenger Active Work');
      final inProgressList = store.cardsFor('In Progress');
      expect(inProgressList.any((c) => c.title == 'Challenger Active Work'), isTrue);
      final addedCard = inProgressList.firstWhere((c) => c.title == 'Challenger Active Work');
      expect(addedCard.column, equals('In Progress'));
      expect(addedCard.status, equals('In Progress'));

      store.add('Done', 'Challenger Completed Work');
      final doneList = store.cardsFor('Done');
      expect(doneList.any((c) => c.title == 'Challenger Completed Work'), isTrue);
    });

    test('3.2 createDefaultCardOfType forwards column explicitly or falls back cleanly', () {
      final store = SmartGenStore.instance;

      final cardA = store.createDefaultCardOfType('Reminder', column: 'Done');
      expect(cardA, isNotNull);
      expect(cardA!.column, equals('Done'));
      expect(cardA.status, equals('Done'));
      expect(cardA.urgent, isTrue); // Reminders default to urgent

      final cardB = store.createDefaultCardOfType('Artifact');
      expect(cardB, isNotNull);
      expect(cardB!.column, equals(store.columnKeys.first));
    });
  });

  // =========================================================================
  // SUITE 4: BrowserModel Tab Displacement & Resiliency Invariants
  // =========================================================================
  group('Challenger M3-2 Suite 4: BrowserModel Tab Index Shift Resiliency', () {
    test('4.1 Multi-tab sequential closures maintain active tab pointer integrity', () {
      final model = BrowserModel.instance;
      model.syncFromTabs([
        BrowserTab(
          id: 'user_default',
          title: 'Search',
          url: BrowserModel.defaultHomeUrl,
          isUserControlling: true,
        ),
      ], 'user_default');

      // Open 3 additional tabs: Tab1, Tab2, Tab3 -> total 4 tabs
      model.addTab(url: 'https://tab1.com', title: 'Tab 1');
      model.addTab(url: 'https://tab2.com', title: 'Tab 2');
      model.addTab(url: 'https://tab3.com', title: 'Tab 3');

      expect(model.tabs.length, equals(4));
      // Set active tab to Tab2 (index 2)
      model.selectTab(2);
      expect(model.currentTabIndex, equals(2));
      final activeTabId = model.currentTab.id;

      // Close Tab 0 (preceding tab, index < currentTabIndex)
      model.closeTab(0);
      expect(model.tabs.length, equals(3));
      expect(model.currentTabIndex, equals(1));
      expect(model.currentTab.id, equals(activeTabId), reason: 'Active tab object must remain active after closing preceding tab');

      // Close Tab 0 again (which was Tab 1, now preceding active tab at index 1)
      model.closeTab(0);
      expect(model.tabs.length, equals(2));
      expect(model.currentTabIndex, equals(0));
      expect(model.currentTab.id, equals(activeTabId));

      // Close the active tab itself (index 0)
      model.closeTab(0);
      expect(model.tabs.length, equals(1));
      expect(model.currentTabIndex, equals(0));

      // Close the last remaining tab -> resets to defaultHomeUrl
      model.closeTab(0);
      expect(model.tabs.length, equals(1));
      expect(model.currentTabIndex, equals(0));
      expect(model.currentTab.url, equals(BrowserModel.defaultHomeUrl));
    });

    test('4.2 Out-of-bounds indices and non-existent IDs do not crash or corrupt model', () {
      final model = BrowserModel.instance;
      model.syncFromTabs([
        BrowserTab(
          id: 'user_default',
          title: 'Search',
          url: BrowserModel.defaultHomeUrl,
          isUserControlling: true,
        ),
      ], 'user_default');

      model.closeTab(-1);
      model.closeTab(999);
      model.closeTabById('non-existent-guid');

      expect(model.tabs.length, equals(1));
      expect(model.currentTabIndex, equals(0));
    });
  });
}
