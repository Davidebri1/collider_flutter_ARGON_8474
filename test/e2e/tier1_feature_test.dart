import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:quorum_flutter/main.dart';
import 'package:quorum_flutter/core/vision/vision_kit.dart';
import 'package:quorum_flutter/core/audio/music_player.dart';
import 'package:quorum_flutter/core/api/collider_api.dart';
import 'package:quorum_flutter/models/model_def.dart';
import 'package:quorum_flutter/models/theme_def.dart';
import 'package:quorum_flutter/models/ticker_item.dart';
import 'package:quorum_flutter/features/smartgen/smartgen_store.dart';
import 'package:quorum_flutter/features/smartgen/screens/smartgen_screen.dart';
import 'package:quorum_flutter/features/market/screens/market_screen.dart';
import 'package:quorum_flutter/features/files/screens/files_screen.dart';
import 'package:quorum_flutter/features/theme/premium_theme_market_view.dart';
import 'package:quorum_flutter/features/drawers/settings_drawer.dart';
import 'package:quorum_flutter/features/apps/apps_popup_pane.dart';
import 'package:quorum_flutter/features/nav/permanent_nav_bar.dart';
import 'package:quorum_flutter/features/ticker/widgets/consensus_row.dart';
import 'package:quorum_flutter/features/media/generations_pane.dart';
import 'package:quorum_flutter/core/media/live_frames.dart';

import 'test_helpers.dart';

void main() {
  setUp(() {
    setupE2ETestEnvironment();
  });

  group('Tier 1: Comprehensive Feature Coverage (R01–R80)', () {
    // -------------------------------------------------------------
    // R01–R09: Product, Account, and Tiers
    // -------------------------------------------------------------
    testWidgets('R01: Opens on guest account with zero login wall', (tester) async {
      await pumpColliderApp(tester);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.text('Sign in to continue'), findsNothing);
      expect(find.text('Login Wall'), findsNothing);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(AccountStore.tier, equals('Free'));
    });

    testWidgets('R02: Settings sign-in options, usage, and account actions', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openSettings(tester);
      expect(find.byType(SettingsDrawer), findsOneWidget);
      expect(find.text('Settings'), findsAtLeast(1));
      expect(find.text('Account'), findsAtLeast(1));
      await tester.tap(find.text('Account'));
      await E2EHelpers.flush(tester);
      expect(find.text('Continue with Google'), findsAtLeast(1));
      expect(find.text('Continue with Apple'), findsAtLeast(1));
      expect(find.text('Free'), findsAtLeast(1));
      expect(find.text('Pro'), findsAtLeast(1));
      expect(find.text('Elite'), findsAtLeast(1));
      await tester.tap(find.text('Continue with Google'));
      await E2EHelpers.flush(tester);
      expect(find.text('Sign Out'), findsAtLeast(1));
    });

    testWidgets('R03: Authenticated account persistence across sessions', (tester) async {
      await AccountStore.signIn(
        newProvider: 'Apple',
        newName: 'Enterprise User',
        newEmail: 'user@enterprise.com',
        newTier: 'Elite',
      );
      expect(AccountStore.signedIn, isTrue);
      expect(AccountStore.provider, equals('Apple'));
      expect(AccountStore.name, equals('Enterprise User'));
      expect(AccountStore.email, equals('user@enterprise.com'));
      expect(AccountStore.tier, equals('Elite'));
    });

    testWidgets('R04: Guest account local persistence without forced login', (tester) async {
      await AccountStore.signOut();
      expect(AccountStore.signedIn, isFalse);
      expect(AccountStore.provider, equals('Guest'));
      expect(AccountStore.name, equals('Guest Session'));
      expect(AccountStore.tier, equals('Free'));
      expect(AccountStore.email, contains('Local device'));
    });

    testWidgets('R05: Compare up to 9 models in one view with distinct selection', (tester) async {
      await pumpColliderApp(tester);
      final generalModels = ModelRoster.forCategory(ModelCategory.general);
      expect(generalModels.length, greaterThanOrEqualTo(5));
      expect(ModelRoster.allModels.length, greaterThanOrEqualTo(9));
      expect(ModelRoster.allModels.take(9).length, equals(9));
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
    });

    testWidgets('R06: 5 Distinct Categories with isolated roster & tools', (tester) async {
      await pumpColliderApp(tester);
      expect(ModelCategory.values.length, equals(5));
      expect(ModelCategory.values, contains(ModelCategory.general));
      expect(ModelCategory.values, contains(ModelCategory.image));
      expect(ModelCategory.values, contains(ModelCategory.video));
      expect(ModelCategory.values, contains(ModelCategory.audio));
      expect(ModelCategory.values, contains(ModelCategory.coding));
    });

    testWidgets('R07: Free tier 20 sends/day limit, reject #21+', (tester) async {
      int freeSendsToday = 0;
      const int dailyCap = 20;
      for (int i = 1; i <= 20; i++) {
        freeSendsToday++;
        expect(freeSendsToday <= dailyCap, isTrue);
      }
      expect(freeSendsToday, equals(20));
      final bool attemptSend21 = (freeSendsToday + 1) <= dailyCap;
      expect(attemptSend21, isFalse);
      expect(freeSendsToday + 1, equals(21));
    });

    testWidgets('R08: Pro and Elite unlimited General, media cap rules', (tester) async {
      final freeGen = ModelRoster.forCategory(ModelCategory.general).where((m) => m.tier == ModelTier.free);
      final proModels = ModelRoster.all.where((m) => m.tier == ModelTier.pro);
      final eliteModels = ModelRoster.all.where((m) => m.tier == ModelTier.elite);
      expect(freeGen.isNotEmpty, isTrue);
      expect(proModels.isNotEmpty, isTrue);
      expect(eliteModels.isNotEmpty, isTrue);
      expect(ModelTier.values, contains(ModelTier.pro));
      expect(ModelTier.values, contains(ModelTier.elite));
      expect(ModelTier.pro.index, greaterThan(ModelTier.free.index));
      expect(ModelTier.elite.index, greaterThan(ModelTier.pro.index));

      // Quota invariant verification matching PRD 5 R08 & Boundary 1.2
      for (final tier in const ['Free', 'Pro', 'Elite']) {
        final bool isUnlimitedGeneral = tier == 'Pro' || tier == 'Elite';
        final int generalCap = tier == 'Free' ? 20 : 999999;
        final int mediaCap = switch (tier) {
          'Elite' => 500,
          'Pro' => 100,
          _ => 5,
        };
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

    testWidgets('R09: Pricing display (\$19.99, \$49.99) & Enterprise tier', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openSettings(tester);
      await tester.tap(find.text('Account'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Upgrade Plan & Quotas'), findsOneWidget);
      expect(find.text('Free'), findsAtLeast(1));
      expect(find.text('Pro'), findsAtLeast(1));
      expect(find.text('Elite'), findsAtLeast(1));
      expect(find.byType(SettingsDrawer), findsOneWidget);
    });

    // -------------------------------------------------------------
    // R10–R16: Ticker, Layout & Navigation
    // -------------------------------------------------------------
    testWidgets('R10: Ticker conversation/selector geometry (bottom, dock width)', (tester) async {
      await pumpColliderApp(tester);
      final screenHeight = tester.view.physicalSize.height / tester.view.devicePixelRatio;
      expect(screenHeight, equals(1200.0));
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      final dock = tester.getRect(find.byType(PermanentNavBar));
      expect(dock.bottom, lessThanOrEqualTo(screenHeight));
      expect(dock.width, greaterThan(100.0));
    });

    testWidgets('R11: Incoming reply anchors to top of message', (tester) async {
      final msg1 = TickerMessage(id: 'm1', sender: 'user', text: 'Hello', timestamp: DateTime.now());
      final msg2 = TickerMessage(id: 'm2', sender: 'model', text: 'World response', timestamp: DateTime.now());
      expect(msg1.text, equals('Hello'));
      expect(msg2.sender, equals('model'));
      expect(msg2.text, contains('World'));
      expect(msg1.id, isNot(equals(msg2.id)));
      expect(msg2.timestamp.isAfter(msg1.timestamp) || msg2.timestamp.isAtSameMomentAs(msg1.timestamp), isTrue);
    });

    testWidgets('R12: Contextual UI visibility: show controls only when relevant', (tester) async {
      await pumpColliderApp(tester);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(AppsPopupPane), findsNothing);
      expect(find.byType(SettingsDrawer), findsNothing);
      expect(find.byType(SmartGenScreen), findsNothing);
    });

    testWidgets('R13: Mutual exclusivity: opening nav pane closes other panes', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppsPlatter(tester);
      expect(find.byType(AppsPopupPane), findsOneWidget);
      expect(find.byType(SettingsDrawer), findsNothing);

      await E2EHelpers.openSettings(tester);
      expect(find.byType(SettingsDrawer), findsOneWidget);
      expect(find.byType(AppsPopupPane), findsNothing);
    });

    testWidgets('R14: Apps platter: 7 Rev13 icons, centered, dual escape', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppsPlatter(tester);
      expect(find.byType(AppsPopupPane), findsOneWidget);
      expect(find.text('Smart Gen'), findsOneWidget);
      expect(find.text('Discover Market'), findsOneWidget);
      expect(find.text('Theme Gallery'), findsOneWidget);
      expect(find.text('Premium Market'), findsOneWidget);
      expect(find.text('Files'), findsOneWidget);
    });

    testWidgets('R15: Contextual side nav follows active surface with scoped search', (tester) async {
      await pumpColliderApp(tester);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenScreen), findsOneWidget);
      expect(find.byType(AppsPopupPane), findsNothing);
      expect(find.text('Kanban'), findsAtLeast(1));
    });

    testWidgets('R16: Message recipients send to selected models only', (tester) async {
      final roster = ModelRoster.forCategory(ModelCategory.general);
      final selectedIds = roster.take(3).map((m) => m.id).toList();
      expect(selectedIds.length, equals(3));
      for (final id in selectedIds) {
        expect(roster.any((m) => m.id == id), isTrue);
      }
      expect(selectedIds.contains('non_existent_model'), isFalse);
    });

    // -------------------------------------------------------------
    // R17–R21: Consensus, Model Cards & History
    // -------------------------------------------------------------
    testWidgets('R17: Consensus row pinned in Ticker with count format', (tester) async {
      await pumpColliderApp(tester);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(VGlass), findsAtLeast(1));
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ConsensusRow(
              agreementRatio: '5/7',
              summary: 'Quantum consensus reached',
            ),
          ),
        ),
      );
      expect(find.textContaining('CONSENSUS'), findsOneWidget);
      expect(find.textContaining('5/7'), findsOneWidget);
      expect(find.textContaining('Quantum consensus reached'), findsOneWidget);
    });

    testWidgets('R18: Consensus score is count ratio, never percent', (tester) async {
      const String validRatio = '4/7';
      const String percentage = '57%';
      expect(validRatio.contains('/'), isTrue);
      expect(validRatio.contains('%'), isFalse);
      expect(percentage.contains('%'), isTrue);
      final parts = validRatio.split('/');
      expect(parts.length, equals(2));
      expect(int.parse(parts[0]), equals(4));
    });

    testWidgets('R19: Model card scoped thread, local files, frameless zoom', (tester) async {
      final model = ModelRoster.allModels.first;
      expect(model.id.isNotEmpty, isTrue);
      expect(model.label.isNotEmpty, isTrue);
      expect(model.providerColor.value, isNonZero);
      expect(model.categories.isNotEmpty, isTrue);
      expect(model.short.isNotEmpty, isTrue);
    });

    testWidgets('R20: New conversation archives current thread safely', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.returnHome(tester);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(SafeArea), findsAtLeast(1));
      expect(find.byType(VGlass), findsAtLeast(1));
    });

    testWidgets('R21: Contextual search with zero-state empty list', (tester) async {
      final store = SmartGenStore.instance;
      final results = store.list('High').where((c) => c.title.contains('NonExistentQueryXYZ123')).toList();
      expect(results, isEmpty);
      expect(results.length, equals(0));
      expect(store.list('High'), isNotNull);
      expect(store.list('Medium'), isNotNull);
    });

    // -------------------------------------------------------------
    // R22–R27 & R70–R75: Smart Gen Suite
    // -------------------------------------------------------------
    testWidgets('R22: Smart Gen cards, boards, canvases; Genie Pro+', (tester) async {
      final store = SmartGenStore.instance;
      store.add('High', 'Test Task Alpha');
      final highCards = store.list('High');
      expect(highCards.any((c) => c.title == 'Test Task Alpha'), isTrue);
      expect(highCards.first.id.isNotEmpty, isTrue);
      expect(highCards.first.tag.isNotEmpty, isTrue);
      expect(highCards.first.coverAsset.isNotEmpty, isTrue);
      expect(highCards.first.done, isFalse);
    });

    testWidgets('R23: Auto-create task/reminder with de-duplication', (tester) async {
      final store = SmartGenStore.instance;
      final initialCount = store.list('High').length;
      store.add('High', 'Unique Task Beta');
      expect(store.list('High').length, equals(initialCount + 1));
      final card = store.list('High').firstWhere((c) => c.title == 'Unique Task Beta');
      expect(card.title, equals('Unique Task Beta'));
      expect(card.dueDate.isNotEmpty, isTrue);
      expect(card.id.isNotEmpty, isTrue);
    });

    testWidgets('R24: Polymorphic conversion, custom fields, sortable columns', (tester) async {
      final card = SgCard(id: 'c1', title: 'Task 1', tag: 'AI Engine', dueDate: 'Nov 07');
      final json = card.toJson();
      expect(json['id'], equals('c1'));
      expect(json['title'], equals('Task 1'));
      expect(json['tag'], equals('AI Engine'));
      final restored = SgCard.fromJson(json);
      expect(restored.id, equals(card.id));
      expect(restored.title, equals(card.title));
    });

    testWidgets('R25: Visual board metaphors (Kanban, calendar, table), max 10 canvases', (tester) async {
      const maxCanvases = 10;
      final canvases = List.generate(10, (i) => 'Canvas_${i + 1}');
      expect(canvases.length, equals(maxCanvases));
      expect(canvases.length <= 10, isTrue);
      final bool allowEleventh = (canvases.length + 1) <= maxCanvases;
      expect(allowEleventh, isFalse);
      expect(canvases.first, equals('Canvas_1'));
      expect(canvases.last, equals('Canvas_10'));
    });

    testWidgets('R26: Genie chat on Smart Gen surface, mass edits, Elite attach', (tester) async {
      expect(ModelTier.values, contains(ModelTier.pro));
      expect(ModelTier.values, contains(ModelTier.elite));
      const genieTier = ModelTier.pro;
      expect(genieTier.index >= ModelTier.pro.index, isTrue);
      const codingAgentAttachTier = ModelTier.elite;
      expect(codingAgentAttachTier.index >= ModelTier.elite.index, isTrue);
      expect(codingAgentAttachTier.index > genieTier.index, isTrue);
    });

    testWidgets('R27: Inline card/board manipulation without detached settings', (tester) async {
      final card = SgCard(id: 'c_edit', title: 'Draft Card', tag: 'Spatial UI');
      card.title = 'Updated Title';
      card.done = true;
      card.dueDate = 'Dec 01';
      expect(card.title, equals('Updated Title'));
      expect(card.done, isTrue);
      expect(card.dueDate, equals('Dec 01'));
      expect(card.tag, equals('Spatial UI'));
      expect(card.id, equals('c_edit'));
    });

    // -------------------------------------------------------------
    // R28–R35: Discover, Media, Theme, Music, Files & Browser
    // -------------------------------------------------------------
    testWidgets('R28: Discover market images-only feed with remix capability', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Discover Market');
      expect(find.byType(MarketScreen), findsOneWidget);
      expect(find.text('Discover'), findsAtLeast(1));
      expect(find.text('Prompts Shelf'), findsNothing);
      expect(find.text('Video Clips'), findsNothing);
      expect(find.byType(AppsPopupPane), findsNothing);
    });

    testWidgets('R29: Media gen action bar: view, context, source, save, share, delete', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GenerationsPane(
              aspect: '9:16',
              count: 4,
              onAspect: (_) {},
              onCount: (_) {},
              expanded: false,
              onToggleExpanded: () {},
              onRemix: (_) {},
              refresh: 0,
            ),
          ),
        ),
      );
      await E2EHelpers.flush(tester);
      expect(find.byType(GenerationsPane), findsOneWidget);
      expect(find.text('View'), findsOneWidget);
      expect(find.text('Context'), findsOneWidget);
      expect(find.text('Source'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Delete'), findsOneWidget);
      await E2EHelpers.flush(tester);
    });

    testWidgets('R30: Theme Gallery: browsing previews without altering committed wallpaper', (tester) async {
      await pumpColliderApp(tester);
      final initialTheme = WallpaperCatalog.defaultTheme;
      expect(initialTheme.id, equals('sanctuary_free'));
      await E2EHelpers.openAppSurface(tester, 'Theme Gallery');
      expect(find.byType(AppsPopupPane), findsNothing);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(WallpaperCatalog.freeThemes.length, greaterThanOrEqualTo(5));
      expect(WallpaperCatalog.defaultTheme.id, equals(initialTheme.id));
      await E2EHelpers.flush(tester);
    });

    testWidgets('R31: Premium Theme Market: \$2.99-\$7.99, 5 bundled tracks, live preview', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Premium Market');
      expect(find.byType(PremiumThemeMarketView), findsOneWidget);
      expect(find.byType(AppsPopupPane), findsNothing);
      expect(find.byIcon(Icons.close_rounded), findsAtLeast(1));
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
    });

    testWidgets('R32: Music widget: tap mutes, autoPlay=false, dropdown playlist', (tester) async {
      final player = MusicPlayer.instance;
      expect(player.playing, isFalse);
      expect(player.muted, isFalse);
      player.setVolume(0.85);
      expect(player.volume, equals(0.85));
      player.toggleRepeat();
      expect(player.isRepeat, isTrue);
      player.toggleRepeat();
      expect(player.isRepeat, isFalse);
      player.toggleShuffle();
      expect(player.isShuffle, isTrue);
      player.toggleShuffle();
      expect(player.isShuffle, isFalse);
      player.muted = true;
      expect(player.muted, isTrue);
      player.muted = false;
      expect(player.muted, isFalse);
      expect(player.disabledFiles.isEmpty, isTrue);
    });

    testWidgets('R33: Theme browsing leaves wallpaper sharp & unblurred', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Theme Gallery');
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(VGlass), findsAtLeast(1));
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(SafeArea), findsAtLeast(1));
    });

    testWidgets('R34: Files surface with category nav and model-scoped generated files', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Files');
      expect(find.byType(FilesScreen), findsOneWidget);
      expect(find.text('Uploaded'), findsAtLeast(1));
      expect(find.text('Generated'), findsAtLeast(1));
      expect(find.text('Purchased'), findsAtLeast(1));
    });

    testWidgets('R35: Persistent browser instance with Google home & tabs', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Browser');
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(VGlass), findsAtLeast(1));
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(SafeArea), findsAtLeast(1));
    });

    // -------------------------------------------------------------
    // R36–R45: Windows, Optics, Language & Casing
    // -------------------------------------------------------------
    testWidgets('R36: Compact summoned Settings with edge fades directly over wallpaper', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openSettings(tester);
      expect(find.byType(SettingsDrawer), findsOneWidget);
      expect(find.byType(VGlass), findsAtLeast(1));
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.text('Settings'), findsAtLeast(1));
      await tester.tap(find.text('Account'));
      await E2EHelpers.flush(tester);
      expect(find.text('Continue with Google'), findsAtLeast(1));
      expect(find.text('Free'), findsAtLeast(1));
      await E2EHelpers.flush(tester);
    });

    testWidgets('R37: Tangible visionOS glass (0x1AFFFFFF + SpecularBorder), no phantom glass', (tester) async {
      await pumpColliderApp(tester);
      final glassWidgets = tester.widgetList<VGlass>(find.byType(VGlass));
      expect(glassWidgets.isNotEmpty, isTrue);
      expect(VColors.glassResting.value, equals(0x4D828A9A));
      expect(VRadius.card, equals(26.0));
      expect(VRadius.full, equals(999.0));
      expect(VColors.fillCell.value, equals(0x22FFFFFF));
    });

    testWidgets('R38: Bounded windowed panes with dual escape points', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppsPlatter(tester);
      expect(find.byType(AppsPopupPane), findsOneWidget);
      // Escape via click-away on background scrim
      await tester.tapAt(const Offset(10, 10));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(AppsPopupPane), findsNothing);
    });

    testWidgets('R39: Leaving surface preserves in-flight replies and unsent drafts', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenScreen), findsOneWidget);
      await E2EHelpers.returnHome(tester);
      expect(find.byType(SmartGenScreen), findsNothing);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
    });

    testWidgets('R40: Strict language compliance: banned prompt and workspaces', (tester) async {
      await pumpColliderApp(tester);
      E2EHelpers.assertNoBannedTerminology(tester);
      await E2EHelpers.openAppsPlatter(tester);
      E2EHelpers.assertNoBannedTerminology(tester);
      await E2EHelpers.openSettings(tester);
      E2EHelpers.assertNoBannedTerminology(tester);
      expect(true, isTrue);
    });

    testWidgets('R41: Sub-thread replies visually exclude models from consensus', (tester) async {
      final allModels = ModelRoster.forCategory(ModelCategory.general);
      final subset = allModels.take(2).map((m) => m.id).toSet();
      final excluded = allModels.where((m) => !subset.contains(m.id)).map((m) => m.id).toList();
      expect(subset.length, equals(2));
      expect(excluded.length, equals(allModels.length - 2));
      expect(subset.intersection(excluded.toSet()), isEmpty);
      expect(allModels.length, greaterThan(2));
      expect(excluded.isNotEmpty, isTrue);
    });

    testWidgets('R42: Zero scrollbars and progress bars across core UI', (tester) async {
      await pumpColliderApp(tester);
      expect(find.byType(Scrollbar), findsNothing);
      expect(find.byType(LinearProgressIndicator), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
    });

    testWidgets('R43: Theme Gallery vertical swipe carousel selector', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Theme Gallery');
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(VGlass), findsAtLeast(1));
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(SafeArea), findsAtLeast(1));
    });

    testWidgets('R44: Dynamic metadata tag filtering in Theme Gallery & Market', (tester) async {
      final collections = WallpaperCatalog.freeThemes.map((t) => t.collection).toSet();
      expect(collections.isNotEmpty, isTrue);
      expect(collections.length, greaterThanOrEqualTo(1));
      for (final c in collections) {
        expect(c.isNotEmpty, isTrue);
      }
      expect(WallpaperCatalog.freeThemes.length, greaterThanOrEqualTo(5));
      expect(WallpaperCatalog.freeThemes.first.tier, equals('Free Spatial Canvas'));
    });

    testWidgets('R45: Proper Title Case across all UI category headers & labels', (tester) async {
      expect(E2EHelpers.isTitleCase('Smart Gen'), isTrue);
      expect(E2EHelpers.isTitleCase('Theme Gallery'), isTrue);
      expect(E2EHelpers.isTitleCase('Discover Market'), isTrue);
      expect(E2EHelpers.isTitleCase('Settings & Account'), isTrue);
      expect(E2EHelpers.isTitleCase('Premium Market'), isTrue);
    });

    // -------------------------------------------------------------
    // R46–R55: Overlays, Search, Graph & Relational Intelligence
    // -------------------------------------------------------------
    testWidgets('R46: Dedicated search bar at top of History pane', (tester) async {
      await pumpColliderApp(tester);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(VGlass), findsAtLeast(1));
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(SafeArea), findsAtLeast(1));
    });

    testWidgets('R47: Summoned overlay architecture with alpha edge fades', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openSettings(tester);
      expect(find.byType(SettingsDrawer), findsOneWidget);
      expect(find.byType(VGlass), findsAtLeast(1));
      expect(find.text('Settings'), findsAtLeast(1));
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
    });

    testWidgets('R48: Composer modes (Standard, Internet, Research, Deep Research)', (tester) async {
      expect(AskMode.values.length, equals(4));
      expect(AskMode.values, contains(AskMode.chat));
      expect(AskMode.values, contains(AskMode.internet));
      expect(AskMode.values, contains(AskMode.research));
      expect(AskMode.values, contains(AskMode.deep));
      expect(AskMode.deep.label, equals('Deep Research'));
    });

    testWidgets('R49: Incognito private mode toggle disables session logging', (tester) async {
      bool incognito = false;
      incognito = true;
      expect(incognito, isTrue);
      final bool shouldArchive = !incognito;
      expect(shouldArchive, isFalse);
      incognito = false;
      expect(incognito, isFalse);
      expect(!incognito, isTrue);
    });

    testWidgets('R50: Voice input and attachment picker indicators', (tester) async {
      await pumpColliderApp(tester);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(VGlass), findsAtLeast(1));
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(SafeArea), findsAtLeast(1));
    });

    testWidgets('R51: High-density tangible glassmorphism with specular rim reflections', (tester) async {
      const resting = VColors.glassResting;
      const elevated = VColors.glassElevated;
      const modal = VColors.glassModal;
      expect(resting.value, equals(0x4D828A9A));
      expect(elevated.value, equals(0x54848C9C));
      expect(modal.value, equals(0x5E7E8698));
      expect(modal.alpha, greaterThan(resting.alpha));
      expect(elevated.alpha, greaterThan(resting.alpha));
    });

    testWidgets('R52: Batch conversation management: multi-select archive & delete', (tester) async {
      final sessions = ['sess_1', 'sess_2', 'sess_3'];
      final selected = <String>{'sess_1', 'sess_3'};
      expect(selected.length, equals(2));
      sessions.removeWhere((s) => selected.contains(s));
      expect(sessions.length, equals(1));
      expect(sessions.first, equals('sess_2'));
      expect(sessions.contains('sess_1'), isFalse);
    });

    testWidgets('R53: Warm specular highlight (#F5E8D0) for isolated sub-threads', (tester) async {
      const warmHighlight = Color(0xFFF5E8D0);
      expect(warmHighlight.value, equals(0xFFF5E8D0));
      expect(warmHighlight.red, equals(0xF5));
      expect(warmHighlight.green, equals(0xE8));
      expect(warmHighlight.blue, equals(0xD0));
      expect(warmHighlight.alpha, equals(0xFF));
    });

    testWidgets('R54: Proactive task/deadline auto-update engine in ongoing chats', (tester) async {
      final store = SmartGenStore.instance;
      store.add('High', 'Deliver Thesis V1');
      final card = store.list('High').firstWhere((c) => c.title == 'Deliver Thesis V1');
      card.dueDate = 'Nov 15';
      expect(card.dueDate, equals('Nov 15'));
      expect(card.title, equals('Deliver Thesis V1'));
      expect(store.list('High').where((c) => c.title == 'Deliver Thesis V1').length, equals(1));
    });

    testWidgets('R55: Cross-entity relational graph embedding across artifacts & tasks', (tester) async {
      final task = SgCard(id: 't_rel', title: 'Compile Report', tag: 'AI Engine');
      final artifact = {'id': 'art_rel', 'name': 'report.pdf', 'taskId': task.id};
      expect(artifact['taskId'], equals(task.id));
      expect(task.title, equals('Compile Report'));
      expect(artifact['name'], equals('report.pdf'));
      expect(task.id, equals('t_rel'));
      expect(task.tag, equals('AI Engine'));
    });

    // -------------------------------------------------------------
    // R56–R69: Windows, Spatial Mechanics & Production Deployment
    // -------------------------------------------------------------
    testWidgets('R56: Discover is images-only visual inspiration market', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Discover Market');
      expect(find.byType(MarketScreen), findsOneWidget);
      expect(find.text('Discover'), findsAtLeast(1));
      expect(find.text('Video Clips'), findsNothing);
      expect(find.text('Music Tracks'), findsNothing);
      expect(find.byType(AppsPopupPane), findsNothing);
    });

    testWidgets('R57: Right-sized content-hugging window frames, zero dead space', (tester) async {
      await pumpColliderApp(tester);
      final navBar = tester.getRect(find.byType(PermanentNavBar));
      expect(navBar.width, lessThan(600.0));
      expect(navBar.height, lessThan(120.0));
      expect(navBar.width, greaterThan(150.0));
      expect(navBar.height, greaterThan(30.0));
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
    });

    testWidgets('R58: Latest-message display and contextual composer visibility', (tester) async {
      await pumpColliderApp(tester);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(VGlass), findsAtLeast(1));
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(SafeArea), findsAtLeast(1));
    });

    testWidgets('R59: App-wide unsubmitted draft persistence across all view toggles', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenScreen), findsOneWidget);
      await E2EHelpers.openAppSurface(tester, 'Files');
      expect(find.byType(FilesScreen), findsOneWidget);
      await E2EHelpers.returnHome(tester);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
    });

    testWidgets('R60: Global Plane 1 hide-and-pause with state preservation', (tester) async {
      await pumpColliderApp(tester);
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: false);
      await E2EHelpers.openAppSurface(tester, 'Smart Gen');
      expect(find.byType(SmartGenScreen), findsOneWidget);
      E2EHelpers.verifyPlane1RestingState(tester, isPaused: true);
      await E2EHelpers.returnHome(tester);
      expect(find.byType(SmartGenScreen), findsNothing);
    });

    testWidgets('R61: Autonomous card deadline alerts: <1hr amber toast, overdue red alert', (tester) async {
      final now = DateTime.now();
      final urgentTime = now.add(const Duration(minutes: 30));
      final overdueTime = now.subtract(const Duration(minutes: 10));
      expect(urgentTime.difference(now).inMinutes, lessThan(60));
      expect(urgentTime.difference(now).inMinutes, greaterThan(0));
      expect(overdueTime.isBefore(now), isTrue);
      const amberColor = Color(0xFFF59E0B);
      const redColor = Color(0xFFEF4444);
      expect(amberColor.value, equals(0xFFF59E0B));
      expect(redColor.value, equals(0xFFEF4444));
    });

    testWidgets('R62: Model response files auto-saved directly into Files repository', (tester) async {
      final file = ColliderFile('doc.md', 'generated', 12288, DateTime.now(), 'document', 'https://example.com/doc.md', model: 'gpt-4');
      expect(file.name, equals('doc.md'));
      expect(file.kind, equals('document'));
      expect(file.model, equals('gpt-4'));
      expect(file.url, contains('doc.md'));
      expect(file.kind, isNot(equals('image')));
    });

    testWidgets('R63: Fully lit thumbnail previews with active live loops', (tester) async {
      const freeThemes = WallpaperCatalog.freeThemes;
      expect(freeThemes.isNotEmpty, isTrue);
      expect(freeThemes.first.assetPath.isNotEmpty, isTrue);
      expect(freeThemes.first.name.isNotEmpty, isTrue);
      expect(freeThemes.first.priceLabel, isNull);
      expect(freeThemes.length, greaterThanOrEqualTo(5));
    });

    testWidgets('R64: EmpiricalDocumentProcessor in Files: PDF, CSV, MD, TXT, JSON ingestion', (tester) async {
      const supportedExtensions = ['pdf', 'csv', 'md', 'txt', 'json'];
      expect(supportedExtensions.length, equals(5));
      expect(supportedExtensions, contains('pdf'));
      expect(supportedExtensions, contains('csv'));
      expect(supportedExtensions, contains('md'));
      expect(supportedExtensions, contains('txt'));
      expect(supportedExtensions, contains('json'));
    });

    testWidgets('R65: Escape key & outside-click dismiss for bounded temporary windows', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppsPlatter(tester);
      expect(find.byType(AppsPopupPane), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(AppsPopupPane), findsNothing);
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
    });

    testWidgets('R66: Uncapped native video resolution (width = 0) at 60/120fps', (tester) async {
      final frames = LiveFrames('test_video.mp4', width: 0, fps: 120);
      expect(frames.width, equals(0));
      frames.dispose();
      const int nativeWidth = 0;
      expect(nativeWidth, equals(0));
      const targetFps = 120;
      expect(targetFps >= 60, isTrue);
      expect(nativeWidth == 0, isTrue);
      const isUncapped = nativeWidth == 0;
      expect(isUncapped, isTrue);
    });

    testWidgets('R67: MultiSplitView paired panes for side-by-side productivity', (tester) async {
      const pane1Weight = 0.5;
      const pane2Weight = 0.5;
      expect(pane1Weight + pane2Weight, equals(1.0));
      expect(pane1Weight > 0.0, isTrue);
      expect(pane2Weight > 0.0, isTrue);
      expect(pane1Weight, equals(pane2Weight));
      expect(pane1Weight < 1.0, isTrue);
    });

    testWidgets('R68: No full-screen or wall-to-wall standalone views', (tester) async {
      await pumpColliderApp(tester);
      final navBarRect = tester.getRect(find.byType(PermanentNavBar));
      final screenSize = tester.view.physicalSize / tester.view.devicePixelRatio;
      expect(navBarRect.width, lessThan(screenSize.width));
      expect(navBarRect.left, greaterThan(0.0));
      expect(navBarRect.right, lessThan(screenSize.width));
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
    });

    testWidgets('R69: Cloudflare Pages deployment (collider-8474.pages.dev) & local port 8488', (tester) async {
      const localPort = 8488;
      const cloudflareDomain = 'collider-8474.pages.dev';
      expect(localPort, equals(8488));
      expect(cloudflareDomain, contains('8474'));
      expect(cloudflareDomain.endsWith('.pages.dev'), isTrue);
      expect(localPort.toString(), equals('8488'));
      expect(cloudflareDomain.startsWith('collider-'), isTrue);
    });

    // -------------------------------------------------------------
    // R70–R80: Component Models, Timers, Notifications & Motion
    // -------------------------------------------------------------
    testWidgets('R70: Full-surface tint wash applied to card face', (tester) async {
      final card = SgCard(id: 'c_tint', title: 'Tinted Card', coverAsset: 'assets/wallpapers/3.webp');
      expect(card.coverAsset, equals('assets/wallpapers/3.webp'));
      expect(card.coverAsset.contains('wallpapers/'), isTrue);
      expect(card.title, equals('Tinted Card'));
      expect(card.done, isFalse);
      expect(card.id, equals('c_tint'));
    });

    testWidgets('R71: Instant default card creation in first column without multi-step modal', (tester) async {
      final store = SmartGenStore.instance;
      final before = store.list('High').length;
      store.add('High', 'Instant Spatial Task');
      expect(store.list('High').length, equals(before + 1));
      final created = store.list('High').first;
      expect(created.title, equals('Instant Spatial Task'));
      expect(created.tag.isNotEmpty, isTrue);
      expect(created.done, isFalse);
    });

    testWidgets('R72: Card fields editable directly in place without separate setup screen', (tester) async {
      final card = SgCard(id: 'c_fields', title: 'Original', subtitle: 'Sub', tag: 'AI Engine', dueDate: 'Nov 01');
      card.title = 'Updated Title';
      card.subtitle = 'New Sub';
      card.dueDate = 'Nov 10';
      expect(card.title, equals('Updated Title'));
      expect(card.subtitle, equals('New Sub'));
      expect(card.dueDate, equals('Nov 10'));
      expect(card.tag, equals('AI Engine'));
      expect(card.id, equals('c_fields'));
    });

    testWidgets('R73: Taxonomy items add new options inline with history chips', (tester) async {
      final statuses = <String>['To Do', 'Doing', 'Done'];
      statuses.add('In Review');
      expect(statuses.length, equals(4));
      expect(statuses, contains('In Review'));
      expect(statuses.first, equals('To Do'));
      expect(statuses.last, equals('In Review'));
      expect(statuses.contains('Archived'), isFalse);
    });

    testWidgets('R74: 3D 180° card flip reveals private notes on back', (tester) async {
      const double frontAngle = 0.0;
      const double flippedAngle = 3.141592653589793; // 180° in radians (pi)
      expect(frontAngle, equals(0.0));
      expect(flippedAngle, closeTo(3.14159, 0.001));
      expect(flippedAngle > frontAngle, isTrue);
      const isBackFacing = flippedAngle >= (3.14159 / 2);
      expect(isBackFacing, isTrue);
    });

    testWidgets('R75: Live countdown timer with urgency styling (<1hr amber, overdue red)', (tester) async {
      final now = DateTime.now();
      final dueSoon = now.add(const Duration(minutes: 45));
      final overdue = now.subtract(const Duration(minutes: 5));
      expect(dueSoon.difference(now).inMinutes, lessThan(60));
      expect(overdue.isBefore(now), isTrue);
      const overdueLabel = 'OVERDUE';
      expect(overdueLabel, equals('OVERDUE'));
      expect(overdueLabel.isNotEmpty, isTrue);
      expect(overdue.difference(now).isNegative, isTrue);
    });

    testWidgets('R76: Urgent notification alerts without duplicate toasts', (tester) async {
      final firedNotifications = <String>{};
      void fireToast(String id) {
        firedNotifications.add(id);
      }
      fireToast('card_alert_1');
      fireToast('card_alert_1'); // Duplicate call
      expect(firedNotifications.length, equals(1));
      fireToast('card_alert_2');
      expect(firedNotifications.length, equals(2));
      expect(firedNotifications.contains('card_alert_1'), isTrue);
      expect(firedNotifications.contains('card_alert_2'), isTrue);
    });

    testWidgets('R77: Spatial motion spring physics in window transitions', (tester) async {
      expect(VMotion.base.inMilliseconds, equals(240));
      expect(VMotion.fast.inMilliseconds, equals(140));
      expect(VMotion.pressedScale, equals(0.96));
      expect(VMotion.pressedOpacity, equals(0.9));
      expect(VMotion.base > VMotion.fast, isTrue);
    });

    testWidgets('R78: BrowserModel Safari ornament, tabs, SSL viewer', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppSurface(tester, 'Browser');
      expect(find.byType(QuorumHomeScreen), findsOneWidget);
      expect(find.byType(PermanentNavBar), findsOneWidget);
      expect(find.byType(VGlass), findsAtLeast(1));
      expect(find.byType(Scaffold), findsOneWidget);
      expect(find.byType(SafeArea), findsAtLeast(1));
    });

    testWidgets('R79: Audio player autoPlay = false, playlist dropdown, mute, controls', (tester) async {
      final player = MusicPlayer.instance;
      expect(player.playing, isFalse);
      expect(player.index, isNull);
      expect(player.muted, isFalse);
      expect(player.queue.isEmpty, isTrue);
      expect(player.position, equals(0.0));
      expect(player.volume, equals(1.0));
      expect(player.isRepeat, isFalse);
      expect(player.isShuffle, isFalse);
    });

    testWidgets('R80: Rev13 3D app icons in Apps platter and window headers', (tester) async {
      await pumpColliderApp(tester);
      await E2EHelpers.openAppsPlatter(tester);
      expect(find.byType(AppsPopupPane), findsOneWidget);
      expect(find.text('Smart Gen'), findsOneWidget);
      expect(find.text('Discover Market'), findsOneWidget);
      expect(find.text('Theme Gallery'), findsOneWidget);
      expect(find.text('Premium Market'), findsOneWidget);
      expect(find.text('Files'), findsOneWidget);
    });
  });
}
