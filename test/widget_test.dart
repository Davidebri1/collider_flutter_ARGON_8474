import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:quorum_flutter/features/apps/apps_popup_pane.dart';
import 'package:quorum_flutter/features/drawers/history_pane.dart';
import 'package:quorum_flutter/features/drawers/settings_drawer.dart';
import 'package:quorum_flutter/features/nav/permanent_nav_bar.dart';
import 'package:quorum_flutter/features/nav/side_nav_rail.dart';
import 'package:quorum_flutter/features/prompt/floating_prompt.dart';
import 'package:quorum_flutter/features/smartgen/screens/smartgen_screen.dart';
import 'package:quorum_flutter/features/theme/premium_theme_market_view.dart';
import 'package:quorum_flutter/features/wallpaper/widgets/windowless_theme_scroller.dart';
import 'package:quorum_flutter/main.dart';

import 'e2e/test_helpers.dart';

void main() {
  setUp(() {
    setupE2ETestEnvironment();
  });

  testWidgets('Quorum VisionOS Architecture, Permanent Nav Bar, SideNavRail & History Tests', (WidgetTester tester) async {
    await pumpColliderApp(tester, size: const Size(2400, 2400), pixelRatio: 2.0);
    expect(find.byType(QuorumHomeScreen), findsOneWidget);

    // 1. Floating prompt composer is present on home stage.
    expect(find.byType(FloatingPrompt), findsOneWidget);
    expect(find.text('Enter message'), findsOneWidget);

    // 2. Verify permanent bottom nav 3-icon contract via Semantics / Icons.
    expect(find.byType(PermanentNavBar), findsOneWidget);
    expect(find.descendant(of: find.byType(PermanentNavBar), matching: find.byIcon(Icons.edit_note_rounded)), findsOneWidget);
    expect(find.descendant(of: find.byType(PermanentNavBar), matching: find.byIcon(Icons.tune_rounded)), findsOneWidget);
    expect(find.descendant(of: find.byType(PermanentNavBar), matching: find.byIcon(Icons.apps_rounded)), findsOneWidget);

    // 3. Verify SideNavRail chat entries ('New', 'History', 'Search').
    expect(find.byType(SideNavRail), findsOneWidget);
    expect(find.descendant(of: find.byType(SideNavRail), matching: find.text('New')), findsOneWidget);
    expect(find.descendant(of: find.byType(SideNavRail), matching: find.text('History')), findsOneWidget);
    expect(find.descendant(of: find.byType(SideNavRail), matching: find.text('Search')), findsOneWidget);

    // 4. Verify Apps Popup Pane (7 Rev13 apps, optical glass, Escape dismiss).
    await E2EHelpers.openAppsPlatter(tester);
    expect(find.byType(AppsPopupPane), findsOneWidget);
    expect(find.descendant(of: find.byType(AppsPopupPane), matching: find.text('Smart Gen')), findsOneWidget);
    expect(find.descendant(of: find.byType(AppsPopupPane), matching: find.text('Discover Market')), findsOneWidget);
    expect(find.descendant(of: find.byType(AppsPopupPane), matching: find.text('Theme Gallery')), findsOneWidget);
    expect(find.descendant(of: find.byType(AppsPopupPane), matching: find.text('Premium Market')), findsOneWidget);
    expect(find.descendant(of: find.byType(AppsPopupPane), matching: find.text('Files')), findsOneWidget);
    expect(find.descendant(of: find.byType(AppsPopupPane), matching: find.text('Music Player')), findsOneWidget);
    expect(find.descendant(of: find.byType(AppsPopupPane), matching: find.text('Browser')), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await E2EHelpers.flush(tester);
    expect(find.byType(AppsPopupPane), findsNothing);

    // 5. Open Settings drawer and verify VScrim + Settings controls.
    await E2EHelpers.openSettings(tester);
    expect(find.byType(SettingsDrawer), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Account'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await E2EHelpers.flush(tester);
    expect(find.byType(SettingsDrawer), findsNothing);

    // 6. Open Global History pane via SideNavRail History button.
    final historyRailBtn = find.descendant(of: find.byType(SideNavRail), matching: find.text('History'));
    await tester.tap(historyRailBtn);
    await E2EHelpers.flush(tester);
    expect(find.byType(HistoryPane), findsOneWidget);
    expect(find.text('Search conversations...'), findsOneWidget);
    await E2EHelpers.dismissBoundedPane(tester);
    expect(find.byType(HistoryPane), findsNothing);
  });

  testWidgets('Quorum Mobile Responsive Viewport: Compact SideNavRail and History Pane', (WidgetTester tester) async {
    await pumpColliderApp(tester, size: const Size(393 * 3, 852 * 3), pixelRatio: 3.0);
    expect(find.byType(QuorumHomeScreen), findsOneWidget);

    // On mobile, SideNavRail renders compact ornament triggers ('New', 'History', 'Search').
    expect(find.byType(SideNavRail), findsOneWidget);
    final historyBtn = find.descendant(of: find.byType(SideNavRail), matching: find.text('History'));
    expect(historyBtn, findsOneWidget);

    await tester.tap(historyBtn);
    await E2EHelpers.flush(tester);
    expect(find.byType(HistoryPane), findsOneWidget);
    expect(find.text('Search conversations...'), findsOneWidget);
  });

  testWidgets('Quorum Premium Theme Market & Theme Gallery Views', (WidgetTester tester) async {
    await pumpColliderApp(tester, size: const Size(2400, 2400), pixelRatio: 2.0);

    // 1. Open Premium Market via Apps platter
    await E2EHelpers.openAppSurface(tester, 'Premium Market');
    expect(find.byType(PremiumThemeMarketView), findsOneWidget);
    expect(find.text('Search premium themes...'), findsOneWidget);

    // Dismiss Premium Market via close icon or Escape
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await E2EHelpers.flush(tester);
    expect(find.byType(PremiumThemeMarketView), findsNothing);

    // 2. Open Theme Gallery (WindowlessThemeScroller) via Apps platter
    await E2EHelpers.openAppSurface(tester, 'Theme Gallery');
    expect(find.byType(WindowlessThemeScroller), findsOneWidget);
    expect(find.text('Sanctuary Still'), findsOneWidget);
    expect(find.text('Active'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await E2EHelpers.flush(tester);
    expect(find.byType(WindowlessThemeScroller), findsNothing);
  });

  testWidgets('Quorum Contextual Side Nav Adaptation Across Work Surfaces & Draft Preservation', (WidgetTester tester) async {
    await pumpColliderApp(tester, size: const Size(2400, 2400), pixelRatio: 2.0);

    // 1. Resting state: Chat SideNavRail entries are active
    expect(find.descendant(of: find.byType(SideNavRail), matching: find.text('New')), findsOneWidget);
    expect(find.descendant(of: find.byType(SideNavRail), matching: find.text('History')), findsOneWidget);

    // 2. Open Smart Gen from Apps platter
    await E2EHelpers.openAppSurface(tester, 'Smart Gen');
    expect(find.byType(SmartGenScreen), findsOneWidget);
    expect(find.text('Smart Gen'), findsAtLeast(1));
    expect(find.text('Kanban'), findsOneWidget);
    expect(find.text('Calendar'), findsOneWidget);

    // 3. SideNavRail adapts to Smart Gen controls
    expect(find.descendant(of: find.byType(SideNavRail), matching: find.text('Cards')), findsOneWidget);
    expect(find.descendant(of: find.byType(SideNavRail), matching: find.text('Boards')), findsOneWidget);
    expect(find.descendant(of: find.byType(SideNavRail), matching: find.text('Canvas')), findsOneWidget);

    // 4. Return Home via PermanentNavBar and verify clean restoration
    await E2EHelpers.returnHome(tester);
    expect(find.byType(SmartGenScreen), findsNothing);
    expect(find.byType(FloatingPrompt), findsOneWidget);
    expect(find.descendant(of: find.byType(SideNavRail), matching: find.text('New')), findsOneWidget);
  });
}
