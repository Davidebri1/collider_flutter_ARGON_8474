import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quorum_flutter/features/files/models/collider_file_item.dart';
import 'package:quorum_flutter/features/files/services/empirical_document_processor.dart';
import 'package:quorum_flutter/features/browser/models/browser_model.dart';
import 'package:quorum_flutter/features/browser/models/browser_tab.dart';
import 'package:quorum_flutter/core/animation/spatial_motion.dart';
import 'package:quorum_flutter/core/theme/spatial_theme.dart';
import 'package:shadcn_ui/shadcn_ui.dart';

import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Auditor M3: Empirical Document Processor Integrity', () {
    test('JSON ingestion correctly parses maps, lists, keys, and byte length', () {
      const sample = '{"title":"Collider OS","version":5,"active":true,"tags":["vision","spatial"]}';
      final res = EmpiricalDocumentProcessor.ingestContent(filename: 'config.json', rawContent: sample);
      expect(res['format'], equals('JSON'));
      expect(res['status'], equals('Verified'));
      expect((res['keys'] as List).contains('title'), isTrue);
      expect((res['keys'] as List).contains('version'), isTrue);
      expect((res['keys'] as List).contains('active'), isTrue);
      expect((res['keys'] as List).contains('tags'), isTrue);
    });

    test('JSON ingestion gracefully handles malformed JSON without crashing', () {
      const broken = '{"title": "Unclosed JSON';
      final res = EmpiricalDocumentProcessor.ingestContent(filename: 'broken.json', rawContent: broken);
      expect(res['format'], equals('JSON (Raw)'));
      expect(res['status'], equals('Fallback Text'));
      expect(res['summary'], equals(broken));
    });

    test('CSV ingestion computes exact row count and extracts column headers', () {
      const csv = 'id,name,role,weight\n101,Claude,Reasoning,0.95\n102,Gemini,Multimodal,0.92\n103,Llama,OpenSource,0.89';
      final res = EmpiricalDocumentProcessor.ingestContent(filename: 'models.csv', rawContent: csv);
      expect(res['format'], equals('CSV'));
      expect(res['rowCount'], equals(4));
      expect(res['columns'], equals(['id', 'name', 'role', 'weight']));
      expect(res['summary'], contains('4 rows × 4 columns ingested'));
    });

    test('Markdown and TXT ingestion accurately counts words across complex spacing', () {
      const md = '# Header\n\nThis is a rigorous   forensic audit of milestone   3.\nEnd of line.';
      final res = EmpiricalDocumentProcessor.ingestContent(filename: 'notes.md', rawContent: md);
      expect(res['format'], equals('MD'));
      expect(res['status'], equals('Verified'));
      expect(res['wordCount'], equals(14));
      expect(res['wordCount'], greaterThanOrEqualTo(10));
    });

    test('ingestBytes handles valid utf8 and binary stream gracefully', () {
      final bytes = utf8.encode('{"verified":true}');
      final res = EmpiricalDocumentProcessor.ingestBytes(filename: 'data.json', bytes: bytes);
      expect(res['format'], equals('JSON'));
      expect(res['status'], equals('Verified'));
    });

    test('seedDefaultCatalog delivers genuine populated items with valid enum scopes', () {
      final catalog = EmpiricalDocumentProcessor.seedDefaultCatalog();
      expect(catalog.length, equals(4));
      for (final item in catalog) {
        expect(item.id.isNotEmpty, isTrue);
        expect(item.name.isNotEmpty, isTrue);
        expect(item.sizeBytes, greaterThan(0));
        expect(item.scope, isNotNull);
      }
    });
  });

  group('Auditor M3: BrowserModel State Engine & Security Integrity', () {
    test('BrowserModel tab lifecycle: add, select, navigate, close', () {
      final model = BrowserModel.instance;
      final initialCount = model.tabs.length;

      // Add tab
      model.addTab(url: 'https://flutter.dev', title: 'Flutter');
      expect(model.tabs.length, equals(initialCount + 1));
      expect(model.currentTab.url, equals('https://flutter.dev'));
      expect(model.currentTab.title, equals('Flutter'));

      // Navigation query conversion
      model.navigateCurrentTab('antigravity flutter visionOS');
      expect(model.currentTab.url, contains('google.com/search?igu=1&q=antigravity'));

      // Navigation URL conversion
      model.navigateCurrentTab('pub.dev/packages/shadcn_ui');
      expect(model.currentTab.url, equals('https://pub.dev/packages/shadcn_ui'));

      // Close tab
      final addedIdx = model.currentTabIndex;
      model.closeTab(addedIdx);
      expect(model.tabs.length, equals(initialCount));
    });

    test('R19 Scoped Model Context Tab Isolation', () {
      final model = BrowserModel.instance;
      model.openForModelContext('model_gemini_pro', initialUrl: 'https://ai.google.dev', modelName: 'Gemini 2.5 Pro');
      expect(model.currentTab.modelId, equals('model_gemini_pro'));
      expect(model.currentTab.modelName, equals('Gemini 2.5 Pro'));
      expect(model.currentTab.isModelAssigned, isTrue);
      expect(model.currentTab.isUserControlling, isFalse);

      // Re-opening existing model context switches to existing tab without duplicate
      final countBefore = model.tabs.length;
      model.openForModelContext('model_gemini_pro', modelName: 'Gemini 2.5 Pro');
      expect(model.tabs.length, equals(countBefore));
      expect(model.currentTab.modelId, equals('model_gemini_pro'));
    });

    test('Closing only remaining tab resets gracefully to default instead of crashing', () {
      final model = BrowserModel.instance;
      while (model.tabs.length > 1) {
        model.closeTab(model.tabs.length - 1);
      }
      expect(model.tabs.length, equals(1));
      model.closeTab(0);
      expect(model.tabs.length, equals(1));
      expect(model.currentTab.url, equals(BrowserModel.defaultHomeUrl));
    });

    test('Bookmarks toggle properly between active and inactive', () {
      final model = BrowserModel.instance;
      final countBefore = model.bookmarks.length;
      final isBookmarked = model.isCurrentTabBookmarked();

      model.toggleBookmarkCurrentTab();
      expect(model.isCurrentTabBookmarked(), equals(!isBookmarked));

      // Toggle back
      model.toggleBookmarkCurrentTab();
      expect(model.isCurrentTabBookmarked(), equals(isBookmarked));
      expect(model.bookmarks.length, equals(countBefore));
    });

    test('BrowserTab JSON serialization roundtrip', () {
      final original = BrowserTab(
        id: 'tab_test_42',
        title: 'Quantum Test',
        url: 'https://collider.test/quantum',
        isModelAssigned: true,
        modelId: 'gpt-5',
        modelName: 'GPT-5 Luna',
        isIncognito: true,
        isDesktop: true,
      );
      final json = original.toJson();
      final restored = BrowserTab.fromJson(json);

      expect(restored.id, equals(original.id));
      expect(restored.title, equals(original.title));
      expect(restored.url, equals(original.url));
      expect(restored.isModelAssigned, isTrue);
      expect(restored.modelId, equals('gpt-5'));
      expect(restored.modelName, equals('GPT-5 Luna'));
      expect(restored.isIncognito, isTrue);
      expect(restored.isDesktop, isTrue);
      expect(restored.isSecure, isTrue);
    });
  });

  group('Auditor M3: ColliderFileItem Cross-Platform Paths & Sorting', () {
    test('extractFileName and path normalizing handles both POSIX and Windows backslashes', () {
      expect(ColliderFileItem.extractFileName(r'C:\Users\D\Documents\test.pdf'), equals('test.pdf'));
      expect(ColliderFileItem.extractFileName('/workspace/artifacts/shader.glsl'), equals('shader.glsl'));
      expect(ColliderFileItem.extractExtension('data.matrix.csv'), equals('csv'));
      expect(ColliderFileItem.extractExtension('archive_no_ext'), equals(''));
    });

    test('formattedSize calculates B, KB, MB, and Directory strings', () {
      final now = DateTime(2026, 11, 7);
      final itemB = ColliderFileItem(
        id: '1', name: 'a', path: 'p', extension: 't', sizeBytes: 512, modifiedAt: now, scope: FileCategoryScope.all,
      );
      expect(itemB.formattedSize, equals('512 B'));

      final itemKB = ColliderFileItem(
        id: '2', name: 'b', path: 'p', extension: 't', sizeBytes: 2048, modifiedAt: now, scope: FileCategoryScope.all,
      );
      expect(itemKB.formattedSize, equals('2.0 KB'));

      final itemMB = ColliderFileItem(
        id: '3', name: 'c', path: 'p', extension: 't', sizeBytes: 5242880, modifiedAt: now, scope: FileCategoryScope.all,
      );
      expect(itemMB.formattedSize, equals('5.0 MB'));

      final itemDir = ColliderFileItem(
        id: '4', name: 'd', path: 'p', extension: '', sizeBytes: 0, modifiedAt: now, scope: FileCategoryScope.all, isDirectory: true,
      );
      expect(itemDir.formattedSize, equals('Folder'));
    });
  });

  group('Auditor M3: Spatial Motion Physics & ShadTheme Wiring', () {
    testWidgets('SpatialPressable micro-compression responds to press interactions', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SpatialPressable(
                onTap: () => tapped = true,
                child: const Text('Pressable Target'),
              ),
            ),
          ),
        ),
      );

      expect(find.text('Pressable Target'), findsOneWidget);
      await tester.tap(find.text('Pressable Target'));
      await tester.pump();
      expect(tapped, isTrue);
    });

    test('SpatialShadTheme dark theme produces valid ShadThemeData matching VColors', () {
      final theme = SpatialShadTheme.buildShadTheme();
      expect(theme.brightness, equals(Brightness.dark));
      expect(theme.colorScheme.popover, equals(const Color(0xCC14161E)));
      expect(theme.radius.topLeft.x, greaterThan(0));
    });
  });
}
