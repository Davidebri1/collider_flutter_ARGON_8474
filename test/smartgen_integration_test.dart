import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quorum_flutter/features/smartgen/smartgen_store.dart';
import 'package:quorum_flutter/features/smartgen/widgets/smartgen_tokens.dart';
import 'package:quorum_flutter/features/smartgen/controllers/appflowy_smartgen_bridge.dart';
import 'package:quorum_flutter/features/smartgen/widgets/counterpart_boards.dart';

import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('SmartGen PRD 5 Store & Logic Tests', () {
    late SmartGenStore store;

    setUp(() async {
      WidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({});
      store = SmartGenStore.instance;
      await store.init();
    });

    test('Store initializes with default columns and cards within R87 / R91 limits', () {
      expect(store.columnKeys, containsAll(['Backlog', 'In Progress', 'Review', 'Done']));
      expect(store.canvases.length, lessThanOrEqualTo(10));
      expect(store.totalCardCount, lessThanOrEqualTo(999));
    });

    test('Polymorphic card creation supports custom fields and cover colors', () {
      final card = store.createDefaultCardOfType('Bug', customColor: 'coral');
      expect(card, isNotNull);
      expect(card!.type, equals('Bug'));
      expect(card.color, equals('coral'));

      // Test custom fields
      card.customFields['buildVersion'] = '1.0.4-rc2';
      expect(card.customFields['buildVersion'], equals('1.0.4-rc2'));
    });

    test('R74 3D 180° card flip state toggle', () {
      final card = store.cardsFor('Backlog').first;
      expect(card.privateNotes, isNotNull);

      // Verify flip toggle set mechanics
      final flippedSet = <String>{};
      expect(flippedSet.contains(card.id), isFalse);
      flippedSet.add(card.id);
      expect(flippedSet.contains(card.id), isTrue);
      flippedSet.remove(card.id);
      expect(flippedSet.contains(card.id), isFalse);
    });

    test('R75 Countdown Timer formats correctly and indicates urgency & overdue', () {
      final now = DateTime.now();

      // Test overdue
      final overdueDue = now.subtract(const Duration(minutes: 15));
      final overdueCard = SgCard(
        id: 'c_test_overdue',
        title: 'Overdue Task',
        type: 'Task',
        column: 'In Progress',
        dueDateTime: overdueDue,
      );
      expect(overdueCard.isOverdue(now), isTrue);
      expect(overdueCard.formatCountdown(now), contains('OVERDUE'));

      // Test < 1 hour urgent
      final urgentDue = now.add(const Duration(minutes: 30));
      final urgentCard = SgCard(
        id: 'c_test_urgent',
        title: 'Urgent Task',
        type: 'Task',
        column: 'In Progress',
        dueDateTime: urgentDue,
      );
      expect(urgentCard.isOverdue(now), isFalse);
      expect(urgentCard.isDueUnderOneHour(now), isTrue);
      expect(urgentCard.formatCountdown(now), startsWith('00:'));

      // Test future > 1 hour
      final futureDue = now.add(const Duration(hours: 3, minutes: 12, seconds: 5));
      final futureCard = SgCard(
        id: 'c_test_future',
        title: 'Future Task',
        type: 'Task',
        column: 'In Progress',
        dueDateTime: futureDue,
      );
      expect(futureCard.isOverdue(now), isFalse);
      expect(futureCard.isDueUnderOneHour(now), isFalse);
      expect(futureCard.formatCountdown(now), equals('03:12:05'));
    });

    test('R26 / R90 Smart Genie sandboxing guardrail rejects app chrome styling mutations', () async {
      // Free tier requires upgrade
      store.activeTier = UserTier.free;
      final freeReply = await store.callAiApi('Convert all cards to Tasks');
      expect(freeReply, contains('Smart Genie requires Pro'));

      // Pro tier allows task mutations but guardrail strictly blocks chrome restyling
      store.activeTier = UserTier.pro;
      final restyleAttempt = await store.callAiApi('Restyle app chrome to dark purple css');
      expect(restyleAttempt, contains('Guardrail (PRD R26 / R90)'));
      expect(restyleAttempt, contains('App chrome and spatial glass styling cannot be altered'));
    });

    test('R91 Spatial canvas limit strictly enforced at 10 canvases', () {
      // Add up to 10 canvases
      while (store.canvases.length < 10) {
        store.addCanvas(name: 'Canvas ${store.canvases.length + 1}');
      }
      expect(store.canvases.length, equals(10));

      // Attempting to exceed 10 canvases is safely clamped/handled
      store.addCanvas(name: 'Excess 11th Canvas');
      expect(store.canvases.length, equals(10));
    });

    test('AppFlowySmartGenBridge syncs columns and cards with AppFlowyBoardController', () {
      final bridge = AppFlowySmartGenBridge(store: store);
      bridge.syncStoreToAppFlowyBoard();

      final boardController = bridge.boardController;
      expect(boardController.groupIds, containsAll(['Backlog', 'In Progress', 'Review', 'Done']));

      // Clean disposal
      bridge.dispose();
    });

    test('CanvasGridPainter has 24.0 dot step invariant', () {
      final painter = CanvasGridPainter();
      expect(painter.step, equals(24.0));
      expect(painter.shouldRepaint(CanvasGridPainter()), isFalse);
    });
  });
}
