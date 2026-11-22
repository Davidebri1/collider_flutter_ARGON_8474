// Empirical Challenge Test Suite for Milestone 3 (R77, R61/R76, R67)
// Author: Challenger M3-2 (critic, specialist)
// Target: Spatial Motion Spring Physics (R77), ShadToaster Deadlines (R61, R76), MultiSplitView (R67)

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shadcn_ui/shadcn_ui.dart';
import 'package:multi_split_view/multi_split_view.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:material_ui/material_ui.dart' as modern;

import 'package:quorum_flutter/main.dart';
import 'package:quorum_flutter/core/animation/spatial_motion.dart';
import 'package:quorum_flutter/core/theme/spatial_theme.dart';
import 'package:quorum_flutter/features/smartgen/smartgen_store.dart';
import 'package:quorum_flutter/features/smartgen/screens/smartgen_screen.dart';
import 'package:quorum_flutter/features/browser/screens/in_app_browser_sheet.dart';
import 'e2e/test_helpers.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // =========================================================================
  // GROUP 1: Spatial Motion Spring Physics & Accessibility Bypass (R77)
  // =========================================================================
  group('Group 1: Spatial Motion Spring Physics (R77)', () {
    testWidgets('1.1 animateWindowEntrance spring physics curves, duration, and transforms', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => const SizedBox(width: 100, height: 100).animateWindowEntrance(context),
          ),
        ),
      );

      final animateFinder = find.byType(Animate);
      expect(animateFinder, findsOneWidget);
      final animateWidget = tester.widget<Animate>(animateFinder);

      // Max duration is 340ms (from scaleXY: 340ms, fadeIn: 260ms, slideY: 280ms)
      expect(animateWidget.duration, equals(const Duration(milliseconds: 340)));

      // Built transition widgets in tree: FadeTransition and SlideTransition
      expect(find.descendant(of: animateFinder, matching: find.byType(FadeTransition)), findsOneWidget);
      expect(find.descendant(of: animateFinder, matching: find.byType(SlideTransition)), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 350));

      // Verify custom delay propagation: delay = 60ms
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => const SizedBox(width: 100, height: 100)
                .animateWindowEntrance(context, delay: const Duration(milliseconds: 60)),
          ),
        ),
      );
      final delayedWidget = tester.widget<Animate>(find.byType(Animate));
      expect(delayedWidget.delay, equals(const Duration(milliseconds: 60)));
      expect(delayedWidget.duration, equals(const Duration(milliseconds: 340)));
      await tester.pump(const Duration(milliseconds: 400));
    });

    testWidgets('1.2 animateComposerSummon spring curve and geometry', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => const SizedBox(width: 200, height: 40).animateComposerSummon(context),
          ),
        ),
      );

      final animateFinder = find.byType(Animate);
      final animateWidget = tester.widget<Animate>(animateFinder);

      // Duration: 280ms (scaleXY 280ms, fadeIn 220ms, slideY 260ms)
      expect(animateWidget.duration, equals(const Duration(milliseconds: 280)));

      // Verifies active transitions built
      expect(find.descendant(of: animateFinder, matching: find.byType(FadeTransition)), findsOneWidget);
      expect(find.descendant(of: animateFinder, matching: find.byType(SlideTransition)), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('1.3 animateStaggeredItem stagger delays, duration, and clamp boundaries', (tester) async {
      Widget buildStagger(int idx) {
        return MaterialApp(
          home: Builder(
            builder: (context) => const SizedBox(width: 50, height: 50).animateStaggeredItem(context, idx),
          ),
        );
      }

      // Index 0: delay 0ms, duration = 240ms (from slideY 240ms, fadeIn 220ms)
      await tester.pumpWidget(buildStagger(0));
      var animFinder = find.byType(Animate);
      var anim = tester.widget<Animate>(animFinder);
      expect(anim.delay, equals(Duration.zero));
      expect(anim.duration, equals(const Duration(milliseconds: 240)));
      expect(find.descendant(of: animFinder, matching: find.byType(FadeTransition)), findsOneWidget);
      expect(find.descendant(of: animFinder, matching: find.byType(SlideTransition)), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 300));

      // Index 3: delay 3 * 28ms = 84ms, duration = 240ms
      await tester.pumpWidget(buildStagger(3));
      anim = tester.widget<Animate>(find.byType(Animate));
      expect(anim.delay, equals(const Duration(milliseconds: 84)));
      expect(anim.duration, equals(const Duration(milliseconds: 240)));
      await tester.pump(const Duration(milliseconds: 400));

      // Index 20: clamped to 12 * 28ms = 336ms delay, duration = 240ms
      await tester.pumpWidget(buildStagger(20));
      anim = tester.widget<Animate>(find.byType(Animate));
      expect(anim.delay, equals(const Duration(milliseconds: 336)));
      expect(anim.duration, equals(const Duration(milliseconds: 240)));
      await tester.pump(const Duration(milliseconds: 600));

      // Negative index clamped to 0ms delay, duration = 240ms
      await tester.pumpWidget(buildStagger(-5));
      anim = tester.widget<Animate>(find.byType(Animate));
      expect(anim.delay, equals(Duration.zero));
      expect(anim.duration, equals(const Duration(milliseconds: 240)));
      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('1.4 Accessibility Bypass: disableAnimations strips scales/slides to gentle fades', (tester) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Builder(
              builder: (context) => Column(
                children: [
                  const SizedBox().animateWindowEntrance(context),
                  const SizedBox().animateComposerSummon(context),
                  const SizedBox().animateStaggeredItem(context, 4),
                ],
              ),
            ),
          ),
        ),
      );

      final animates = tester.widgetList<Animate>(find.byType(Animate)).toList();
      expect(animates.length, equals(3));

      // Window entrance reduced: duration exactly 180ms
      expect(animates[0].duration, equals(const Duration(milliseconds: 180)));

      // Composer summon reduced: duration exactly 150ms
      expect(animates[1].duration, equals(const Duration(milliseconds: 150)));

      // Staggered item reduced: 120ms duration, delay: 4*28 = 112ms
      expect(animates[2].duration, equals(const Duration(milliseconds: 120)));
      expect(animates[2].delay, equals(const Duration(milliseconds: 112)));

      // Crucial physical invariant: with disableAnimations=true, ZERO SlideTransitions exist!
      expect(find.descendant(of: find.byType(Animate), matching: find.byType(SlideTransition)), findsNothing);
      expect(find.descendant(of: find.byType(Animate), matching: find.byType(FadeTransition)), findsNWidgets(3));

      await tester.pump(const Duration(milliseconds: 300));
    });

    testWidgets('1.5 SpatialPressable 0.97x micro-compression scale down and 0.90 opacity on touch', (tester) async {
      int tapCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpatialPressable(
                onTap: () => tapCount++,
                child: const SizedBox(width: 80, height: 80, key: ValueKey('press_target')),
              ),
            ),
          ),
        ),
      );

      final scaleFinder = find.byType(AnimatedScale);
      final opacityFinder = find.byType(AnimatedOpacity);
      expect(scaleFinder, findsOneWidget);
      expect(opacityFinder, findsOneWidget);

      // Initial unpressed state: scale 1.0, opacity 1.0
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));
      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, equals(1.0));

      // Touch down on target
      final target = find.byKey(const ValueKey('press_target'));
      final gesture = await tester.startGesture(tester.getCenter(target));
      await tester.pump();

      // Pressed state: scale 0.97, opacity 0.90
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(0.97));
      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, equals(0.90));

      // Release touch
      await gesture.up();
      await tester.pump();

      // Restored state: scale 1.0, opacity 1.0
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));
      expect(tester.widget<AnimatedOpacity>(opacityFinder).opacity, equals(1.0));
      expect(tapCount, equals(1));
    });

    testWidgets('1.6 SpatialPressable cancellation resets scale; and longPress micro-compression verification', (tester) async {
      int tapCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpatialPressable(
                onTap: () => tapCount++,
                child: Container(
                  width: 80,
                  height: 80,
                  color: Colors.blue,
                  key: const ValueKey('cancel_target'),
                ),
              ),
            ),
          ),
        ),
      );

      final scaleFinder = find.byType(AnimatedScale);
      final target = find.byKey(const ValueKey('cancel_target'));

      // Down and cancel
      final gesture = await tester.startGesture(tester.getCenter(target));
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(0.97));

      await gesture.cancel();
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));
      expect(tapCount, equals(0), reason: 'Cancelled tap must not invoke onTap');

      // Now verify behavior when onLongPress is provided:
      // With onLongPressDown wired, micro-compression triggers immediately on pointer down at 0ms.
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpatialPressable(
                onTap: () {},
                onLongPress: () {},
                child: Container(
                  width: 80,
                  height: 80,
                  color: Colors.red,
                  key: const ValueKey('lp_target'),
                ),
              ),
            ),
          ),
        ),
      );
      final lpGesture = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('lp_target'))));
      await tester.pump();
      final lpScale = tester.widget<AnimatedScale>(scaleFinder).scale;
      // Verified: scale compresses to 0.97 on pointer down even when onLongPress is active
      expect(lpScale, equals(0.97), reason: 'SpatialPressable with onLongPress micro-compresses to 0.97 on pointer down.');
      await lpGesture.cancel();
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));

      // Also verify completed long press release cycle resets scale to 1.0
      final lpGesture2 = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('lp_target'))));
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(0.97));
      await tester.pump(const Duration(milliseconds: 600));
      await lpGesture2.up();
      await tester.pump();
      expect(tester.widget<AnimatedScale>(scaleFinder).scale, equals(1.0));
    });

    testWidgets('1.7 SpatialPressable tooltip wrapper integration', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpatialPressable(
                tooltip: 'Spatial Action',
                child: const SizedBox(width: 40, height: 40),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(Tooltip), findsOneWidget);
      expect(tester.widget<Tooltip>(find.byType(Tooltip)).message, equals('Spatial Action'));
    });
  });

  // =========================================================================
  // GROUP 2: ShadToaster Autonomous Deadlines & Deduplication (R61, R76)
  // =========================================================================
  group('Group 2: ShadToaster Autonomous Deadlines & Deduplication (R61, R76)', () {
    late SmartGenStore store;

    setUp(() async {
      setupE2ETestEnvironment();
      store = SmartGenStore.instance;
      await store.init();
      store.bulkDeleteCards(store.allCards.map((c) => c.id).toSet());
    });

    tearDown(() {
      SmartGenStore.instance.stopTicker();
    });

    testWidgets('2.1 Deadline > 1 hour does NOT trigger alert', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      store.add('Backlog', 'Far Future Research Milestone');
      final added = store.list('Backlog').first;
      added.urgent = true;
      added.dueDateTime = now.add(const Duration(minutes: 90));

      await tester.pumpWidget(
        ShadApp.custom(
          darkTheme: SpatialShadTheme.buildShadTheme(),
          appBuilder: (context) => MaterialApp(
            builder: (context, child) => ShadToaster(child: child!),
            home: Scaffold(
              body: SizedBox(
                width: 1600,
                height: 900,
                child: SmartGenScreen(viewMode: 'cards'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      // Expect no toast alert is displayed
      expect(find.text('Urgent Deadline < 1 Hour'), findsNothing);
      expect(find.text('OVERDUE ALERT'), findsNothing);
      expect(find.byType(ShadToast), findsNothing);
    });

    testWidgets('2.2 Impending deadline < 1 hour triggers amber toast alert', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      store.add('Backlog', 'Urgent Kernel Memory Allocator');
      final urgentCard = store.list('Backlog').first;
      urgentCard.urgent = true;
      urgentCard.dueDateTime = now.add(const Duration(minutes: 35));
      urgentCard.done = false;

      await tester.pumpWidget(
        ShadApp.custom(
          darkTheme: SpatialShadTheme.buildShadTheme(),
          appBuilder: (context) => MaterialApp(
            builder: (context, child) => ShadToaster(child: child!),
            home: Scaffold(
              body: SizedBox(
                width: 1600,
                height: 900,
                child: SmartGenScreen(viewMode: 'cards'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Expect amber toast
      expect(find.text('Urgent Deadline < 1 Hour'), findsOneWidget);
      expect(find.textContaining('is due in'), findsOneWidget);
    });

    testWidgets('2.3 Overdue deadline triggers red destructive alert', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      store.add('Backlog', 'Overdue Satellite Link Handshake');
      final overdueCard = store.list('Backlog').first;
      overdueCard.urgent = true;
      overdueCard.dueDateTime = now.subtract(const Duration(minutes: 20));
      overdueCard.done = false;

      await tester.pumpWidget(
        ShadApp.custom(
          darkTheme: SpatialShadTheme.buildShadTheme(),
          appBuilder: (context) => MaterialApp(
            builder: (context, child) => ShadToaster(child: child!),
            home: Scaffold(
              body: SizedBox(
                width: 1600,
                height: 900,
                child: SmartGenScreen(viewMode: 'cards'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Expect overdue red alert
      expect(find.text('OVERDUE ALERT'), findsOneWidget);
      expect(find.textContaining('is past its deadline'), findsOneWidget);
    });

    testWidgets('2.4 Deduplication: repeated ticks do NOT create duplicate toasts', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      store.add('Backlog', 'Single Alert Constraint Test');
      final card = store.list('Backlog').first;
      card.urgent = true;
      card.dueDateTime = now.add(const Duration(minutes: 25));
      card.done = false;

      await tester.pumpWidget(
        ShadApp.custom(
          darkTheme: SpatialShadTheme.buildShadTheme(),
          appBuilder: (context) => MaterialApp(
            builder: (context, child) => ShadToaster(child: child!),
            home: Scaffold(
              body: SizedBox(
                width: 1600,
                height: 900,
                child: SmartGenScreen(viewMode: 'cards'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      // Exactly one toast
      expect(find.text('Urgent Deadline < 1 Hour'), findsOneWidget);

      // Advance clock through multiple timer ticks (3 seconds)
      for (int i = 0; i < 3; i++) {
        await tester.pump(const Duration(seconds: 1));
      }

      // Assert still exactly one toast, no duplication
      expect(find.text('Urgent Deadline < 1 Hour'), findsOneWidget);
    });

    testWidgets('2.5 Invariant guards: non-urgent, completed, or null-date cards never alert', (tester) async {
      tester.view.physicalSize = const Size(1920, 1080);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();

      // Card 1: Overdue but urgent = false
      store.add('Backlog', 'Non-urgent overdue task');
      final c1 = store.list('Backlog').first;
      c1.urgent = false;
      c1.dueDateTime = now.subtract(const Duration(minutes: 50));

      // Card 2: Overdue and urgent = true, but done = true
      store.add('Backlog', 'Completed overdue task');
      final c2 = store.list('Backlog').first;
      c2.urgent = true;
      c2.done = true;
      c2.dueDateTime = now.subtract(const Duration(minutes: 50));

      // Card 3: Urgent = true, but dueDateTime = null
      store.add('Backlog', 'Undated urgent task');
      final c3 = store.list('Backlog').first;
      c3.urgent = true;
      c3.dueDateTime = null;

      await tester.pumpWidget(
        ShadApp.custom(
          darkTheme: SpatialShadTheme.buildShadTheme(),
          appBuilder: (context) => MaterialApp(
            builder: (context, child) => ShadToaster(child: child!),
            home: Scaffold(
              body: SizedBox(
                width: 1600,
                height: 900,
                child: SmartGenScreen(viewMode: 'cards'),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('OVERDUE ALERT'), findsNothing);
      expect(find.text('Urgent Deadline < 1 Hour'), findsNothing);
    });
  });

  // =========================================================================
  // GROUP 3: MultiSplitView Paired Panes & Root Defect Reproduction (R67, R60)
  // =========================================================================
  group('Group 3: MultiSplitView Paired Panes (R67, R60)', () {
    setUp(() {
      setupE2ETestEnvironment();
    });

    tearDown(() {
      SmartGenStore.instance.stopTicker();
    });

    testWidgets('3.1 Isolated Paired Panes MultiSplitView layout with 8px divider and Material compatibility', (tester) async {
      tester.view.physicalSize = const Size(2560, 1440);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        modern.MaterialApp(
          builder: (context, child) => modern.MaterialUiCompatibilityBridge(
            child: child!,
          ),
          home: modern.Scaffold(
            body: SizedBox(
              width: 2400,
              height: 1200,
              child: MultiSplitViewTheme(
                data: MultiSplitViewThemeData(dividerThickness: 8),
                child: MultiSplitView(
                  initialAreas: [Area(flex: 1), Area(flex: 1)],
                  builder: (context, area) {
                    if (area.index == 0) {
                      return InAppBrowserSheet(
                        onClose: () {},
                      );
                    }
                    return Material(
                      type: MaterialType.transparency,
                      child: SmartGenScreen(
                        onClose: () {},
                        viewMode: 'cards',
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      await E2EHelpers.flush(tester);

      // Verify MultiSplitView exists
      expect(find.byType(MultiSplitView), findsOneWidget);

      // Verify 8px divider thickness
      final themeFinder = find.byType(MultiSplitViewTheme);
      expect(themeFinder, findsOneWidget);
      final theme = tester.widget<MultiSplitViewTheme>(themeFinder);
      expect(theme.data.dividerThickness, equals(8.0));

      // Verify left pane (InAppBrowserSheet) and right pane (SmartGenScreen)
      expect(find.byType(InAppBrowserSheet), findsOneWidget);
      expect(find.byType(SmartGenScreen), findsOneWidget);
    });

    testWidgets('3.2 VERIFIED FIX: Root app Alt+S enters split view cleanly without missing Material in lib/main.dart', (tester) async {
      await pumpColliderApp(tester);

      // Capture all errors caught during split view toggle
      final caughtErrors = <FlutterErrorDetails>[];
      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        caughtErrors.add(details);
      };

      try {
        // Toggle split view via Alt+S in root app
        await tester.sendKeyDownEvent(LogicalKeyboardKey.alt);
        await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.alt);
        await tester.pump();
      } finally {
        FlutterError.onError = originalOnError;
      }

      // Assert verified fix:
      // MultiSplitView in lib/main.dart is wrapped in Material(type: MaterialType.transparency),
      // allowing TextField in SmartGenScreen and InAppBrowserSheet to render without "No Material widget found" exceptions.
      final hasMissingMaterialBug = caughtErrors.any(
        (e) => e.exceptionAsString().contains('No Material widget found') &&
               e.exceptionAsString().contains('TextField'),
      );
      expect(
        hasMissingMaterialBug,
        isFalse,
        reason: 'FIX VERIFICATION: Alt+S enters split view cleanly without missing Material widget exceptions.',
      );
      expect(find.byType(MultiSplitView), findsOneWidget);
      expect(find.byType(InAppBrowserSheet), findsOneWidget);
      expect(find.byType(SmartGenScreen), findsOneWidget);

      // Clean up any remaining timers and flush
      SmartGenStore.instance.stopTicker();
      for (int i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
  });
}
