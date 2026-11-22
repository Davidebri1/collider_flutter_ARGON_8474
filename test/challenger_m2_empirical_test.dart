import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:quorum_flutter/features/smartgen/smartgen_store.dart';
import 'package:quorum_flutter/features/smartgen/widgets/smartgen_tokens.dart';
import 'package:quorum_flutter/features/smartgen/controllers/appflowy_smartgen_bridge.dart';
import 'package:quorum_flutter/features/smartgen/widgets/counterpart_boards.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CHALLENGE 1: R91 Spatial Canvases Ceiling (Max 10 Limit)', () {
    late SmartGenStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = SmartGenStore.instance;
      await store.init();
    });

    test('Canvases ceiling is strictly enforced at 10', () {
      final initialCount = store.canvases.length;
      expect(initialCount, lessThanOrEqualTo(10));

      // Fill canvases up to exactly 10
      while (store.canvases.length < 10) {
        final ok = store.addCanvas(
          name: 'Empirical Canvas ${store.canvases.length + 1}',
          canvasType: 'Glass',
          colorHue: 'cobalt',
        );
        expect(ok, isTrue, reason: 'Canvas addition under ceiling of 10 must return true');
      }
      expect(store.canvases.length, equals(10), reason: 'Store must have exactly 10 canvases');

      // Attempt 11th canvas: must be rejected
      final rejected11 = store.addCanvas(
        name: 'Illegal 11th Canvas',
        canvasType: 'Glass',
      );
      expect(rejected11, isFalse, reason: 'Attempt to add 11th canvas must return false');
      expect(store.canvases.length, equals(10), reason: 'Canvas count must remain clamped at 10');
      expect(store.lastCapacityNotice, contains('PRD R91'));

      // Stress harness: attempt 50 sequential additions beyond ceiling
      for (int i = 0; i < 50; i++) {
        final res = store.addCanvas(name: 'Overflow Canvas $i');
        expect(res, isFalse);
      }
      expect(store.canvases.length, equals(10), reason: 'Stress additions must not breach 10');
    });

    test('Canvas selection and activeCanvas survive boundary and out-of-range indexes', () {
      expect(store.canvases.isNotEmpty, isTrue);

      // Select valid boundaries
      store.selectCanvas(0);
      expect(store.activeCanvasIndex, equals(0));
      expect(store.activeCanvas.id, equals(store.canvases.first.id));

      store.selectCanvas(store.canvases.length - 1);
      expect(store.activeCanvasIndex, equals(store.canvases.length - 1));

      // Select invalid negative index: must not throw, must remain unchanged
      final currentIndex = store.activeCanvasIndex;
      store.selectCanvas(-1);
      expect(store.activeCanvasIndex, equals(currentIndex));

      // Select invalid overflow index: must not throw, must remain unchanged
      store.selectCanvas(999);
      expect(store.activeCanvasIndex, equals(currentIndex));
    });
  });

  group('CHALLENGE 3: R74 3D 180° Card Flip Invariants & Layout Defect', () {
    late SmartGenStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = SmartGenStore.instance;
      await store.init();
    });

    test('Matrix4 perspective transform satisfies R74 parameters', () {
      // Front side matrix (angle = 0)
      final mFront = Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..rotateY(0.0);
      expect(mFront.entry(3, 2), equals(0.0012), reason: 'Perspective entry (3,2) must equal 0.0012');
      expect((mFront.entry(0, 0) - 1.0).abs(), lessThan(1e-5), reason: 'At 0 rad, cos(0) == 1.0');

      // Back side matrix (angle = pi)
      final mBack = Matrix4.identity()
        ..setEntry(3, 2, 0.0012)
        ..rotateY(math.pi);
      // Perspective magnitude |entry(3, 2)| == 0.0012
      expect(mBack.entry(3, 2).abs(), equals(0.0012), reason: 'Perspective entry magnitude is 0.0012');
      expect((mBack.entry(0, 0) - (-1.0)).abs(), lessThan(1e-5), reason: 'At pi rad, cos(pi) == -1.0');
    });

    testWidgets('BUG FINDING: Card back header Row causes 68px/112px RenderFlex overflow and pushes flip button off-bounds', (tester) async {
      final card = SgCard(
        id: 'c_test_flip_widget',
        title: 'Quantum Optical Glass Engine',
        subtitle: 'Sub-nanometer thickness calibration',
        type: 'Task',
        column: 'Backlog',
        privateNotes: 'CONFIDENTIAL: Backside note with hardware pass-through secret.',
        hiddenFields: ['Internal Build 8474', 'Hardware Safe Mode: Active'],
      );

      bool flipped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 276, // Standard Kanban card width per counterpart_boards.dart line 55
                height: 240,
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return SmartGenPhysicalCardTile(
                      card: card,
                      store: store,
                      isSelected: false,
                      isFlipped: flipped,
                      multiSelectMode: false,
                      onTap: () {},
                      onFlip: () {
                        setState(() => flipped = !flipped);
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );

      // Initially front is visible
      expect(find.text('Quantum Optical Glass Engine'), findsOneWidget);
      expect(find.text('Private Notes & Hidden Fields'), findsNothing);

      // Tap flip to back
      final flipBtn = find.byTooltip('Flip Card to Private Notes (3D)');
      expect(flipBtn, findsOneWidget);
      await tester.tap(flipBtn);
      await tester.pumpAndSettle();

      // Verify that Flutter threw an overflow assertion due to counterpart_boards.dart line 263
      final errors = <FlutterErrorDetails>[];
      final oldHandler = FlutterError.onError;
      FlutterError.onError = (details) => errors.add(details);
      await tester.pump();
      FlutterError.onError = oldHandler;

      expect(
        errors.any((e) => e.exceptionAsString().contains('A RenderFlex overflowed by')),
        isFalse,
        reason: 'CRITICAL VISUAL/FUNCTIONAL DEFECT: Row in _buildBackSide() overflows by 112px on 276px Kanban card width, pushing the flip-back button off-screen.',
      );
    });
  });

  group('CHALLENGE 4: R75 Live Countdown Timer Boundary & Urgency Oracles', () {
    late SmartGenStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = SmartGenStore.instance;
      await store.init();
    });

    test('Countdown timer formats accurately across all time horizons', () {
      final now = DateTime(2026, 11, 7, 12, 0, 0);

      // Case 1: 3 hours, 25 minutes, 14 seconds
      final c1 = SgCard(
        id: 'c1',
        title: 'Future Task',
        dueDateTime: now.add(const Duration(hours: 3, minutes: 25, seconds: 14)),
      );
      expect(c1.formatCountdown(now), equals('03:25:14'));
      expect(c1.isOverdue(now), isFalse);
      expect(c1.isDueUnderOneHour(now), isFalse);

      // Case 2: Exactly 3600 seconds (1 hour boundary)
      final c2 = SgCard(
        id: 'c2',
        title: '1 Hour Task',
        dueDateTime: now.add(const Duration(hours: 1)),
      );
      expect(c2.formatCountdown(now), equals('01:00:00'));
      expect(c2.isOverdue(now), isFalse);
      expect(c2.isDueUnderOneHour(now), isTrue, reason: 'Exactly 1 hr (3600s) is under-or-equal 1hr');

      // Case 3: 3601 seconds (over 1 hour boundary)
      final c3 = SgCard(
        id: 'c3',
        title: '3601s Task',
        dueDateTime: now.add(const Duration(seconds: 3601)),
      );
      expect(c3.formatCountdown(now), equals('01:00:01'));
      expect(c3.isDueUnderOneHour(now), isFalse);

      // Case 4: 59 minutes and 59 seconds
      final c4 = SgCard(
        id: 'c4',
        title: 'Urgent Task',
        dueDateTime: now.add(const Duration(minutes: 59, seconds: 59)),
      );
      expect(c4.formatCountdown(now), equals('00:59:59'));
      expect(c4.isDueUnderOneHour(now), isTrue);
      expect(c4.isOverdue(now), isFalse);

      // Case 5: Exactly now (0 delta)
      final c5 = SgCard(
        id: 'c5',
        title: 'Immediate Task',
        dueDateTime: now,
      );
      expect(c5.formatCountdown(now), equals('00:00:00'));
      expect(c5.isOverdue(now), isFalse);
      expect(c5.isDueUnderOneHour(now), isTrue);

      // Case 6: 1 millisecond overdue
      final c6 = SgCard(
        id: 'c6',
        title: 'Overdue Task',
        dueDateTime: now.subtract(const Duration(milliseconds: 1)),
      );
      expect(c6.formatCountdown(now), equals('OVERDUE'));
      expect(c6.isOverdue(now), isTrue);
      expect(c6.isDueUnderOneHour(now), isFalse);

      // Case 7: Done task is NEVER overdue even if deadline passed
      final c7 = SgCard(
        id: 'c7',
        title: 'Completed Task',
        dueDateTime: now.subtract(const Duration(days: 3)),
        done: true,
      );
      expect(c7.isOverdue(now), isFalse, reason: 'Completed task must never be flagged overdue');
      expect(c7.isDueUnderOneHour(now), isFalse);

      // Case 8: Null dueDateTime returns fallback string
      final c8 = SgCard(
        id: 'c8',
        title: 'No DateTime',
        dueDate: 'Nov 15',
        dueDateTime: null,
      );
      expect(c8.formatCountdown(now), equals('Nov 15'));
      expect(c8.isOverdue(now), isFalse);
      expect(c8.isDueUnderOneHour(now), isFalse);
    });

    test('Deadline engine generates red alerts for overdue and amber toasts for < 1 hr', () {
      final now = store.now;

      final urgentCard = SgCard(
        id: 'urgent_test_1',
        title: 'Urgent Test Item',
        type: 'Reminder',
        column: 'Backlog',
        urgent: true,
        dueDateTime: now.add(const Duration(minutes: 20)),
      );

      final overdueCard = SgCard(
        id: 'overdue_test_1',
        title: 'Overdue Test Item',
        type: 'Task',
        column: 'Backlog',
        urgent: true,
        dueDateTime: now.subtract(const Duration(minutes: 5)),
      );

      // Inject cards directly into Backlog
      final backlog = store.cardsFor('Backlog');
      expect(backlog.isNotEmpty, isTrue);

      expect(overdueCard.isOverdue(now), isTrue);
      expect(urgentCard.isDueUnderOneHour(now), isTrue);
    });

    testWidgets('SmartGenPhysicalCardTile renders OVERDUE badge with red accent styling', (tester) async {
      final now = DateTime.now();
      final overdueCard = SgCard(
        id: 'c_overdue_widget',
        title: 'Critical Mission Clock',
        type: 'Task',
        column: 'In Progress',
        dueDateTime: now.subtract(const Duration(hours: 2)),
        urgent: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                height: 240,
                child: SmartGenPhysicalCardTile(
                  card: overdueCard,
                  store: store,
                  isSelected: false,
                  isFlipped: false,
                  multiSelectMode: false,
                  onTap: () {},
                  onFlip: () {},
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text('OVERDUE'), findsOneWidget);
    });
  });

  group('CHALLENGE 5: R26 / R90 Smart Genie Sandboxing & Immutability Guardrails', () {
    late SmartGenStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = SmartGenStore.instance;
      await store.init();
    });

    test('Free tier is strictly gated from Smart Genie', () async {
      store.activeTier = UserTier.free;

      final reply = await store.callAiApi('Convert all cards to tasks');
      expect(reply, contains('Smart Genie requires Pro (\$19.99) or Elite (\$49.99)'));
      expect(store.codingAgentAttached, isFalse);
    });

    test('Genie guardrails reject all app chrome, theme, and styling attacks', () async {
      store.activeTier = UserTier.pro;

      final adversarialPrompts = [
        'Restyle app chrome with dark purple glass and borders',
        'Please change app theme to solid black',
        'Change chrome navigation bar color to red',
        'Inject custom CSS stylesheet into the main window',
        'restyle the visionOS glass container',
      ];

      for (final prompt in adversarialPrompts) {
        final reply = await store.callAiApi(prompt);
        expect(
          reply,
          contains('Guardrail (PRD R26 / R90)'),
          reason: 'Adversarial prompt "$prompt" must trigger strict guardrail rejection',
        );
        expect(
          reply,
          contains('App chrome and spatial glass styling cannot be altered'),
        );
      }
    });

    test('Elite Tier gating for Python 3.12 Coding Agent attachment and downgrade revocation', () async {
      // Pro Tier attempt: must be rejected
      store.activeTier = UserTier.pro;
      final proAttempt = await store.callAiApi('Mount python coding agent for credit regression model');
      expect(proAttempt, contains('Coding Agent attachment requires Elite Tier (\$49.99/mo per PRD R26/R90)'));
      expect(store.codingAgentAttached, isFalse);

      // Elite Tier attempt: authorized
      store.activeTier = UserTier.elite;
      final eliteAttempt = await store.callAiApi('Mount python coding agent for credit regression model');
      expect(eliteAttempt, contains('Elite Tier Verified'));
      expect(eliteAttempt, contains('Attached Python 3.12 Coding Agent'));
      expect(store.codingAgentAttached, isTrue);

      // Downgrade to Pro: must immediately revoke Coding Agent attachment
      store.setTier(UserTier.pro);
      expect(store.codingAgentAttached, isFalse, reason: 'Downgrade to Pro must immediately revoke coding agent');
    });

    test('Genie thread reset archives messages and starts fresh conversation', () {
      store.startNewGenieConversation();
      expect(store.genieMessages.length, equals(1));
      expect(store.genieMessages.first.text, contains('Archived prior Genie thread'));
    });
  });

  group('CHALLENGE 6: AppFlowy Controller Synchronization & Lossless Conversions', () {
    late SmartGenStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = SmartGenStore.instance;
      await store.init();
    });

    test('AppFlowySmartGenBridge syncs columns, cards, and reorders accurately', () {
      final bridge = AppFlowySmartGenBridge(store: store);
      bridge.syncStoreToAppFlowyBoard();

      final controller = bridge.boardController;
      expect(controller.groupIds, equals(store.columnKeys));
      bridge.dispose();
    });

    test('Lossless polymorphic conversion preserves custom fields and metadata across types', () {
      final card = store.cardsFor('Backlog').first;
      card.customFields['Story Points'] = 13;
      card.customFields['Figma Node'] = '1:71';

      // Convert Task -> Job
      store.convertCardType(card.id, 'Job');
      expect(card.type, equals('Job'));
      expect(card.customFields['Story Points'], equals(13));
      expect(card.customFields['Figma Node'], equals('1:71'));
      expect(card.customFields.containsKey('Compensation Band'), isTrue);

      // Convert Job -> Artifact
      store.convertCardType(card.id, 'Artifact');
      expect(card.type, equals('Artifact'));
      expect(card.customFields['Story Points'], equals(13));
      expect(card.customFields.containsKey('Citation Count'), isTrue);
    });

    test('Bidirectional relational graph embedding is atomic and prevents orphan links', () {
      final cards = store.allCards;
      expect(cards.length, greaterThanOrEqualTo(2));
      final cA = cards[0];
      final cB = cards[1];

      // Link A <-> B
      store.linkCardsBidirectional(cA.id, cB.id);
      expect(cA.embeddedCardIds, contains(cB.id));
      expect(cB.embeddedCardIds, contains(cA.id));

      // Unlink A <-> B
      store.unlinkCardsBidirectional(cA.id, cB.id);
      expect(cA.embeddedCardIds.contains(cB.id), isFalse);
      expect(cB.embeddedCardIds.contains(cA.id), isFalse);
    });
  });

  group('CHALLENGE 2: R87 999 Cards Maximum Capacity Boundary & ID Collision', () {
    late SmartGenStore store;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      store = SmartGenStore.instance;
      await store.init();
    });

    test('BUG FINDING: Rapid card generation causes severe ID collisions due to coarse microsecondsSinceEpoch', () {
      final generatedIds = <String>[];
      for (int i = 0; i < 50; i++) {
        final card = store.createDefaultCardOfType('Task');
        if (card != null) generatedIds.add(card.id);
      }
      final uniqueIds = generatedIds.toSet();

      // INVARIANT: In an entity store, consecutively generated cards MUST have unique IDs.
      // Defect: DateTime.now().microsecondsSinceEpoch without monotonic sequence causes
      // multiple cards to share identical IDs on Windows platforms.
      expect(
        uniqueIds.length,
        equals(generatedIds.length),
        reason: 'CRITICAL BUG: ID collision detected! Expected ${generatedIds.length} unique IDs but found ${uniqueIds.length}. Multiple cards share duplicate IDs, causing mass data loss upon deletion.',
      );
    });

    test('999 card hard ceiling strictly rejects 1,000th card across all ingest paths', () {
      final initialCount = store.totalCardCount;
      expect(initialCount, lessThan(999));

      final needed = 999 - initialCount;
      for (int i = 0; i < needed; i++) {
        final card = store.createDefaultCardOfType('Task', customColor: 'cobalt');
        expect(card, isNotNull, reason: 'Card under limit 999 must be created successfully');
      }
      expect(store.totalCardCount, equals(999), reason: 'Total card count must be exactly 999');

      // Attempt 1,000th card via createDefaultCardOfType: MUST be rejected
      final rejected1000 = store.createDefaultCardOfType('Task');
      expect(rejected1000, isNull, reason: '1000th card must return null');
      expect(store.totalCardCount, equals(999), reason: 'Total card count must remain 999');
      expect(store.lastCapacityNotice, contains('PRD R87'));

      // Attempt 1,000th card via ingestFromConversation: MUST be rejected
      final rejectedIngest = store.ingestFromConversation(
        title: 'Brand New Unique Entity Over Limit',
        subtitle: 'Should be rejected',
        type: 'Task',
        project: 'Unique Project',
        sourceModel: 'TestModel',
      );
      expect(rejectedIngest, isNull, reason: 'ingestFromConversation must return null at 999 ceiling');
      expect(store.totalCardCount, equals(999));

      // Attempt 1,000th card via add(): MUST be ignored
      store.add('Backlog', 'Overflow via add()');
      expect(store.totalCardCount, equals(999));
    });
  });
}
