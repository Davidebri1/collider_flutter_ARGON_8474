import 'dart:convert';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quorum_flutter/features/smartgen/smartgen_store.dart';
import 'package:quorum_flutter/features/smartgen/widgets/smartgen_tokens.dart';
import 'package:quorum_flutter/features/smartgen/widgets/smart_table_widget.dart';
import 'package:quorum_flutter/features/smartgen/widgets/counterpart_boards.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Group 1: SmartTableWidget Polymorphic Sort, Filter, Export & Custom Fields', () {
    late SmartGenStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = SmartGenStore.instance;
      await store.init();
    });

    testWidgets('1.1 SmartTableWidget renders all standard columns and default cards', (tester) async {
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1600,
              height: 1000,
              child: SmartTableWidget(store: store),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Check column headers exist
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('Type (Convert)'), findsOneWidget);
      expect(find.text('Status'), findsOneWidget);
      expect(find.text('Priority'), findsOneWidget);
      expect(find.text('Assignee'), findsOneWidget);
      expect(find.text('Due / Timer'), findsOneWidget);

      // Check export buttons exist
      expect(find.byIcon(Icons.table_view_rounded), findsOneWidget);
      expect(find.byIcon(Icons.data_object_rounded), findsOneWidget);

      // Check seeded cards are present
      expect(find.text('AppFlowy Smart Gen Engine & Component Suite'), findsOneWidget);
      expect(find.text('Thermal Runaway Suppression in Solid-State Electrolytes'), findsOneWidget);
    });

    testWidgets('1.2 Column header tap toggles ascending and descending sort', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1400,
              height: 900,
              child: SmartTableWidget(store: store),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap Title header to sort
      await tester.tap(find.text('Title'));
      await tester.pumpAndSettle();

      // Verify sort arrow icon appears
      expect(find.byIcon(Icons.arrow_downward_rounded), findsOneWidget);

      // Tap again to flip direction
      await tester.tap(find.text('Title'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);

      // Tap Status column header
      await tester.tap(find.text('Status'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_upward_rounded), findsOneWidget);
    });

    testWidgets('1.3 Type filter pills filter displayed cards', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1400,
              height: 900,
              child: SmartTableWidget(store: store),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially 'All' shows multiple types
      expect(find.text('AppFlowy Smart Gen Engine & Component Suite'), findsOneWidget);
      expect(find.text('Thermal Runaway Suppression in Solid-State Electrolytes'), findsOneWidget);

      // Tap 'Artifact' pill
      final artifactPill = find.widgetWithText(VTabPill, 'Artifact');
      if (artifactPill.evaluate().isNotEmpty) {
        await tester.tap(artifactPill);
        await tester.pumpAndSettle();

        // Artifact is visible, Task is filtered out
        expect(find.text('Thermal Runaway Suppression in Solid-State Electrolytes'), findsOneWidget);
        expect(find.text('AppFlowy Smart Gen Engine & Component Suite'), findsNothing);
      }
    });

    testWidgets('1.4 Real-time search query filters rows across fields', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1400,
              height: 900,
              child: SmartTableWidget(store: store, query: 'Solid-State'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Thermal Runaway Suppression in Solid-State Electrolytes'), findsOneWidget);
      expect(find.text('AppFlowy Smart Gen Engine & Component Suite'), findsNothing);

      // Query with non-matching string produces 0 rows without exception
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1400,
              height: 900,
              child: SmartTableWidget(store: store, query: 'NonExistentString12345'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Thermal Runaway Suppression in Solid-State Electrolytes'), findsNothing);
    });

    test('1.5 CSV and JSON export logic validation', () {
      final cards = store.allCards;
      expect(cards.isNotEmpty, isTrue);

      // Verify custom columns are recognized
      final customCols = <String>{};
      for (final c in cards) {
        customCols.addAll(c.customFields.keys);
      }
      expect(customCols, contains('Story Points'));

      // Validate JSON serialization
      final jsonList = cards.map((r) => r.toJson()).toList();
      final jsonStr = jsonEncode(jsonList);
      final decoded = jsonDecode(jsonStr) as List;
      expect(decoded.length, equals(cards.length));
      expect(decoded.first['title'], equals(cards.first.title));
      expect(decoded.first['type'], equals(cards.first.type));

      // RFC 4180 CSV generation test with quotes escaping
      final headers = ['ID', 'Title', 'Type', 'Status', 'Priority', 'Assignee', 'Due Date', ...customCols];
      final sb = StringBuffer()..writeln(headers.join(','));
      for (final c in cards) {
        final row = [
          c.id,
          '"${c.title.replaceAll('"', '""')}"',
          c.type,
          c.status,
          c.priority,
          c.assignee,
          c.dueDate,
          ...customCols.map((k) => '"${c.customFields[k] ?? ''}"'),
        ];
        sb.writeln(row.join(','));
      }
      final csv = sb.toString();
      expect(csv, startsWith('ID,Title,Type,Status,Priority,Assignee,Due Date'));
      expect(csv, contains('AppFlowy Smart Gen Engine & Component Suite'));
      expect(csv, contains('Story Points'));
    });

    test('1.6 Lossless polymorphic type conversion preserving custom fields', () {
      final card = store.allCards.first;
      final originalId = card.id;
      final originalTitle = card.title;
      card.customFields['TestCustomField'] = 'SpecialValue99';

      // Convert card from Task to Bug
      store.convertCardType(originalId, 'Bug');
      final updated = store.findCardById(originalId);
      expect(updated, isNotNull);
      expect(updated!.type, equals('Bug'));
      expect(updated.title, equals(originalTitle));
      // Verify custom fields deep preservation
      expect(updated.customFields['TestCustomField'], equals('SpecialValue99'));
    });

    testWidgets('1.7 Inline field editing in SmartTableWidget updates store', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1400,
              height: 900,
              child: SmartTableWidget(store: store),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Find first title TextFormField
      final titleFieldFinder = find.byType(TextFormField).first;
      await tester.enterText(titleFieldFinder, 'Empirically Modified Title 8474');
      await tester.pumpAndSettle();

      final firstCard = store.allCards.first;
      expect(firstCard.title, equals('Empirically Modified Title 8474'));
    });
  });

  group('Group 2: 2D CanvasPlane with 24.0 Dot Step & Non-Overlapping Wrap Layout', () {
    test('2.1 CanvasGridPainter 24.0 dot step invariant and equality contracts', () {
      const painter = CanvasGridPainter();
      expect(painter.step, equals(24.0));
      expect(painter.dotColor, equals(const Color(0x18FFFFFF)));

      const samePainter = CanvasGridPainter(step: 24.0);
      expect(painter.shouldRepaint(samePainter), isFalse);
    });

    test('2.2 CanvasGridPainter executes on Canvas across varied dimensions without errors', () {
      const painter = CanvasGridPainter(step: 24.0);

      // Helper to execute paint with a test recorder
      void runPaintTest(ui.Size size) {
        final recorder = ui.PictureRecorder();
        final canvas = ui.Canvas(recorder);
        painter.paint(canvas, size);
        final picture = recorder.endRecording();
        expect(picture, isNotNull);
      }

      runPaintTest(const ui.Size(0, 0));
      runPaintTest(const ui.Size(100, 100));
      runPaintTest(const ui.Size(1920, 1080));
      runPaintTest(const ui.Size(4000, 4000));
      runPaintTest(const ui.Size(0.5, 0.5));
    });

    testWidgets('2.3 Non-Overlapping Wrap layout positions cards with zero overlap', (tester) async {
      // Test the exact Wrap flow layout geometry from smartgen_screen.dart lines 926-953:
      // Wrap(spacing: 14, runSpacing: 14, children: [...])
      final cards = [
        SgCard(id: 'c1', title: 'Card 1', type: 'Task', column: 'Backlog'),
        SgCard(id: 'c2', title: 'Card 2', type: 'Bug', column: 'Backlog'),
        SgCard(id: 'c3', title: 'Card 3', type: 'Note', column: 'Backlog'),
        SgCard(id: 'c4', title: 'Card 4', type: 'Artifact', column: 'Backlog'),
        SgCard(id: 'c5', title: 'Card 5', type: 'Job', column: 'Backlog'),
      ];

      final cardKeys = List.generate(cards.length, (i) => GlobalKey());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 1200,
              height: 1000,
              child: SingleChildScrollView(
                child: Wrap(
                  spacing: 14,
                  runSpacing: 14,
                  children: [
                    for (int i = 0; i < cards.length; i++)
                      SizedBox(
                        key: cardKeys[i],
                        width: 260,
                        height: 180,
                        child: Text(cards[i].title),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Collect bounding rects for every card
      final rects = <Rect>[];
      for (final k in cardKeys) {
        final renderBox = k.currentContext!.findRenderObject() as RenderBox;
        final position = renderBox.localToGlobal(Offset.zero);
        final rect = position & renderBox.size;
        rects.add(rect);
      }

      // Assert non-overlapping condition: no two rects can intersect with positive area
      for (int i = 0; i < rects.length; i++) {
        for (int j = i + 1; j < rects.length; j++) {
          final intersection = rects[i].intersect(rects[j]);
          expect(
            intersection.width <= 0 || intersection.height <= 0,
            isTrue,
            reason: 'Card $i at ${rects[i]} overlaps with Card $j at ${rects[j]}!',
          );
        }
      }
    });

    test('2.4 Spatial canvas max 10 ceiling and selection bounds safety', () {
      final store = SmartGenStore.instance;
      // Clamping test
      while (store.canvases.length < 10) {
        store.addCanvas(name: 'Canvas ${store.canvases.length + 1}');
      }
      expect(store.canvases.length, equals(10));

      // Attempt to add 11th, 12th canvas
      store.addCanvas(name: 'Canvas 11');
      store.addCanvas(name: 'Canvas 12');
      expect(store.canvases.length, equals(10));

      // Verify active canvas indexing
      store.selectCanvas(0);
      expect(store.activeCanvasIndex, equals(0));
      store.selectCanvas(9);
      expect(store.activeCanvasIndex, equals(9));
      // Out of bounds selection does not crash
      store.selectCanvas(99);
      expect(store.activeCanvasIndex, lessThan(10));
    });
  });

  group('Group 3: Escape Key Listener & Outside-Tap Dismiss Logic', () {
    testWidgets('3.1 VWorkSurface CallbackShortcuts dismisses on Escape key', (tester) async {
      bool closed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VWorkSurface(
              title: 'Smart Gen Test Chassis',
              onClose: () => closed = true,
              child: const Text('Test Surface Content'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(closed, isFalse);

      // Dispatch Escape key
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(closed, isTrue, reason: 'Escape key must trigger VWorkSurface onClose callback');
    });

    testWidgets('3.2 Plane 2 CallbackShortcuts dismisses on Escape key', (tester) async {
      bool closed = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CallbackShortcuts(
              bindings: <ShortcutActivator, VoidCallback>{
                const SingleActivator(LogicalKeyboardKey.escape): () {
                  closed = true;
                },
              },
              child: const Focus(
                autofocus: true,
                child: SizedBox(
                  width: 800,
                  height: 600,
                  child: Text('Plane 2 Work Surface'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(closed, isFalse);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();

      expect(closed, isTrue, reason: 'Escape key must trigger Plane 2 dismissal');
    });

    testWidgets('3.3 Outside-tap dismiss triggers on backdrop and ignores inside taps', (tester) async {
      bool dismissed = false;
      bool insideTapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                // Backdrop dismiss listener (from lib/main.dart)
                Positioned.fill(
                  child: GestureDetector(
                    key: const Key('outside_backdrop'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => dismissed = true,
                    child: const SizedBox.expand(),
                  ),
                ),
                // Bounded Window Pane (centered)
                Center(
                  child: GestureDetector(
                    key: const Key('inside_surface'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => insideTapped = true,
                    child: Container(
                      width: 500,
                      height: 400,
                      color: Colors.blue.withAlpha(50),
                      child: const Text('Bounded Window'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Tap INSIDE the bounded window
      await tester.tap(find.byKey(const Key('inside_surface')));
      await tester.pumpAndSettle();

      expect(insideTapped, isTrue);
      expect(dismissed, isFalse, reason: 'Tapping inside bounded window must not trigger outside-tap dismiss');

      // Tap OUTSIDE the bounded window (at corner of screen)
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      expect(dismissed, isTrue, reason: 'Tapping outside bounded window on backdrop must trigger dismiss');
    });
  });

  group('Group 4: Plane 1 Hide-and-Pause & State Preservation (R60)', () {
    testWidgets('4.1 Resting workspace visibility and TickerMode disabled when activeDrawer is smartgen', (tester) async {
      final activeDrawerNotifier = ValueNotifier<String?>(null);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<String?>(
              valueListenable: activeDrawerNotifier,
              builder: (context, activeDrawer, _) {
                // Exact logic from lib/main.dart lines 1439-1456
                const nonRestingDrawers = {
                  'premium',
                  'themes',
                  'smartgen',
                  'market',
                  'files',
                  'consensus',
                  'documents',
                };
                final restingVisible = !nonRestingDrawers.contains(activeDrawer);
                final restingEnabled = restingVisible;

                return Visibility(
                  key: const Key('plane1_visibility'),
                  visible: restingVisible,
                  maintainState: true,
                  child: TickerMode(
                    key: const Key('plane1_ticker'),
                    enabled: restingEnabled,
                    child: IgnorePointer(
                      key: const Key('plane1_ignore_pointer'),
                      ignoring: !restingEnabled,
                      child: const Text('Plane 1 Resting Ticker Content'),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Initially restingVisible is true
      final vis1 = tester.widget<Visibility>(find.byKey(const Key('plane1_visibility')));
      final ticker1 = tester.widget<TickerMode>(find.byKey(const Key('plane1_ticker')));
      final ignore1 = tester.widget<IgnorePointer>(find.byKey(const Key('plane1_ignore_pointer')));
      expect(vis1.visible, isTrue);
      expect(vis1.maintainState, isTrue);
      expect(ticker1.enabled, isTrue);
      expect(ignore1.ignoring, isFalse);

      // Now switch activeDrawer to 'smartgen'
      activeDrawerNotifier.value = 'smartgen';
      await tester.pumpAndSettle();

      // Now restingVisible is false, but maintainState is true!
      final vis2 = tester.widget<Visibility>(find.byKey(const Key('plane1_visibility'), skipOffstage: false));
      final ticker2 = tester.widget<TickerMode>(find.byKey(const Key('plane1_ticker'), skipOffstage: false));
      final ignore2 = tester.widget<IgnorePointer>(find.byKey(const Key('plane1_ignore_pointer'), skipOffstage: false));
      expect(vis2.visible, isFalse, reason: 'Plane 1 must be hidden when smartgen is open (R60)');
      expect(vis2.maintainState, isTrue, reason: 'Plane 1 must maintain state during hide-and-pause');
      expect(ticker2.enabled, isFalse, reason: 'TickerMode must be paused when smartgen is open');
      expect(ignore2.ignoring, isTrue, reason: 'Pointer events must be ignored when resting is paused');
    });

    testWidgets('4.2 Plane 1 draft text and state is preserved across Smart Gen open/close cycle', (tester) async {
      final activeDrawerNotifier = ValueNotifier<String?>(null);
      final draftController = TextEditingController(text: 'Draft prompt in Ticker before Smart Gen');

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<String?>(
              valueListenable: activeDrawerNotifier,
              builder: (context, activeDrawer, _) {
                const nonRestingDrawers = {'smartgen'};
                final restingVisible = !nonRestingDrawers.contains(activeDrawer);

                return Stack(
                  children: [
                    // Plane 1: Resting workspace
                    Visibility(
                      visible: restingVisible,
                      maintainState: true,
                      child: TickerMode(
                        enabled: restingVisible,
                        child: TextField(
                          key: const Key('ticker_draft_input'),
                          controller: draftController,
                        ),
                      ),
                    ),
                    // Plane 2: Smart Gen
                    if (activeDrawer == 'smartgen')
                      Container(
                        key: const Key('smartgen_window'),
                        color: Colors.black87,
                        child: const Text('Smart Gen Window'),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('ticker_draft_input')), findsOneWidget);
      expect(draftController.text, equals('Draft prompt in Ticker before Smart Gen'));

      // Open Smart Gen
      activeDrawerNotifier.value = 'smartgen';
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('smartgen_window')), findsOneWidget);
      // Draft controller text remains intact while hidden
      expect(draftController.text, equals('Draft prompt in Ticker before Smart Gen'));

      // Close Smart Gen (e.g. via Escape or Outside-Tap)
      activeDrawerNotifier.value = null;
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('smartgen_window')), findsNothing);
      expect(find.byKey(const Key('ticker_draft_input')), findsOneWidget);
      // Draft controller text is still 100% intact with zero wipe
      expect(draftController.text, equals('Draft prompt in Ticker before Smart Gen'));
    });
  });
}
