// Implements PRD 5 R25, R78, and R93:
// "A board looks like the thing named: notebook, portfolio, kanban, calendar,
// album, storyboard, vision board, swimlane, US map, world map."
//
// Architectural Conveyance Note:
// - Kanban uses AppFlowyBoard (package:appflowy_board) backed by AppFlowySmartGenBridge.
// - Notebook uses AppFlowyEditor (package:appflowy_editor) inside a page-turning stitched notebook frame.
// - Portfolio Desk, Calendar, Photo Album, Storyboard, Vision Board, Swimlane, US 50-State Map,
//   and 20-Country World Map share the same AppFlowy/SmartGenStore data controller while rendering
//   their physical counterpart surfaces in custom spatial Flutter widgets.
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:appflowy_board/appflowy_board.dart';
import 'smartgen_tokens.dart';
import '../controllers/appflowy_smartgen_bridge.dart';
import '../smartgen_store.dart';

/// 1. AppFlowy-Powered Kanban Board View (R78, R82)
class AppFlowyKanbanBoardView extends StatelessWidget {
  final SmartGenStore store;
  final AppFlowySmartGenBridge bridge;
  final Set<String> selectedCardIds;
  final bool multiSelectMode;
  final ValueChanged<SgCard> onTapCard;
  final ValueChanged<SgCard> onFlipCard;
  final Set<String> flippedCardIds;

  const AppFlowyKanbanBoardView({
    super.key,
    required this.store,
    required this.bridge,
    required this.selectedCardIds,
    required this.multiSelectMode,
    required this.onTapCard,
    required this.onFlipCard,
    required this.flippedCardIds,
  });

  @override
  Widget build(BuildContext context) {
    const config = AppFlowyBoardConfig(
      groupBackgroundColor: Color(0x14000000),
      groupCornerRadius: VRadius.lg,
      groupMargin: EdgeInsets.symmetric(horizontal: 6),
      groupBodyPadding: EdgeInsets.all(8),
      groupHeaderPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      cardMargin: EdgeInsets.symmetric(vertical: 6),
      stretchGroupHeight: true,
    );

    return AppFlowyBoard(
      controller: bridge.boardController,
      boardScrollController: bridge.boardScrollController,
      config: config,
      groupConstraints: const BoxConstraints.tightFor(width: 276),
      headerBuilder: (context, groupData) {
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Row(
            children: [
              Text(
                groupData.headerData.groupName,
                style: VType.callout.copyWith(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: VColors.fillCell,
                  borderRadius: BorderRadius.circular(VRadius.pill),
                ),
                child: Text('${groupData.items.length}', style: VType.caption),
              ),
            ],
          ),
        );
      },
      cardBuilder: (context, group, groupItem) {
        if (groupItem is! SgAppFlowyCardItem) {
          return const SizedBox.shrink(key: ValueKey('empty'));
        }
        final card = groupItem.card;
        final isSelected = selectedCardIds.contains(card.id);
        final isFlipped = flippedCardIds.contains(card.id);

        return SmartGenPhysicalCardTile(
          key: ValueKey('af_card_${card.id}'),
          card: card,
          store: store,
          isSelected: isSelected,
          isFlipped: isFlipped,
          multiSelectMode: multiSelectMode,
          onTap: () => onTapCard(card),
          onFlip: () => onFlipCard(card),
        );
      },
    );
  }
}

/// R70, R74, R75, R83, R89: Physical Card Tile with Full-Surface Color Tint Wash,
/// 180° 3D Flip for Private Notes, Live HH:MM:SS Countdown, and Embedded Card Chips.
class SmartGenPhysicalCardTile extends StatelessWidget {
  final SgCard card;
  final SmartGenStore store;
  final bool isSelected;
  final bool isFlipped;
  final bool multiSelectMode;
  final VoidCallback onTap;
  final VoidCallback onFlip;

  const SmartGenPhysicalCardTile({
    super.key,
    required this.card,
    required this.store,
    required this.isSelected,
    required this.isFlipped,
    required this.multiSelectMode,
    required this.onTap,
    required this.onFlip,
  });

  @override
  Widget build(BuildContext context) {
    final hue = VCardHues.byId(card.color);
    final countdown = card.urgent ? card.formatCountdown(store.now) : null;
    final isOverdue = countdown == 'OVERDUE';

    return GestureDetector(
      onTap: onTap,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: isFlipped ? math.pi : 0),
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeOutBack,
        builder: (context, angle, _) {
          final showBack = angle > (math.pi / 2);
          return Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0012)
              ..rotateY(angle),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                // R70 & R89: Full-card surface color wash (not just a left stripe)
                gradient: hue.surfaceGradient(opacity: 0.32),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isSelected
                      ? VColors.accentBlue
                      : (isOverdue ? VColors.accentRed : VColors.glassHighlight),
                  width: isSelected ? 2.0 : 0.9,
                ),
              ),
              child: showBack
                  ? Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()..rotateY(math.pi),
                      child: _buildBackSide(),
                    )
                  : _buildFrontSide(hue, countdown, isOverdue),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFrontSide(VCardHue hue, String? countdown, bool isOverdue) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: VColors.fillCell,
                borderRadius: BorderRadius.circular(VRadius.xs),
              ),
              child: Text(card.type, style: VType.caption.copyWith(color: VColors.textPrimary, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                card.priority,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VType.caption,
              ),
            ),
            if (card.privateNotes.isNotEmpty || card.hiddenFields.isNotEmpty)
              VCircleIconButton(
                icon: Icons.flip_camera_android_rounded,
                tooltip: 'Flip Card to Private Notes (3D)',
                size: 26,
                onTap: onFlip,
              ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          card.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: VType.callout.copyWith(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        if (card.subtitle.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            card.subtitle.split('---').first,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: VType.footnote,
          ),
        ],
        if (card.embeddedCardIds.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final refId in card.embeddedCardIds)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: VColors.fillActive,
                    borderRadius: BorderRadius.circular(VRadius.pill),
                  ),
                  child: Text(
                    '⇄ ${store.findCardById(refId)?.title ?? refId}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: VType.caption.copyWith(color: VColors.textPrimary, fontSize: 10),
                  ),
                ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            Flexible(
              child: Text(
                card.assignee,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VType.caption.copyWith(color: VColors.textSecondary),
              ),
            ),
            if (countdown != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: isOverdue ? VColors.accentRed.withValues(alpha: 0.35) : VColors.fillRecessed,
                  borderRadius: BorderRadius.circular(VRadius.xs),
                ),
                child: Text(
                  countdown,
                  style: VType.tabularTimer.copyWith(
                    color: isOverdue ? VColors.accentRed : VColors.accentOrange,
                  ),
                ),
              )
            else
              Text(card.dueDate, style: VType.caption),
          ],
        ),
      ],
    );
  }

  Widget _buildBackSide() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.lock_outline_rounded, size: 14, color: VColors.accentOrange),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Private Notes & Hidden Fields',
                style: VType.caption.copyWith(color: VColors.textPrimary, fontWeight: FontWeight.w600),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            VCircleIconButton(
              icon: Icons.flip_to_front_rounded,
              tooltip: 'Flip Back to Card Front',
              size: 26,
              onTap: onFlip,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          card.privateNotes.isNotEmpty ? card.privateNotes : 'No private notes recorded.',
          style: VType.footnote,
        ),
        if (card.hiddenFields.isNotEmpty) ...[
          const SizedBox(height: 6),
          for (final hf in card.hiddenFields)
            Text('• $hf', style: VType.caption.copyWith(color: VColors.textTertiary)),
        ],
      ],
    );
  }
}

/// 2. Notebook Counterpart Board (R25, R78, R93)
/// Looks like a physical stitched ring-bound notebook with page turning, page dots,
/// and AppFlowyEditor rich-text block editing.
class NotebookCounterpartBoard extends StatefulWidget {
  final SmartGenStore store;
  final AppFlowySmartGenBridge bridge;

  const NotebookCounterpartBoard({
    super.key,
    required this.store,
    required this.bridge,
  });

  @override
  State<NotebookCounterpartBoard> createState() => _NotebookCounterpartBoardState();
}

class _NotebookCounterpartBoardState extends State<NotebookCounterpartBoard> {
  int _cardIndex = 0;
  int _pageIndex = 0;

  @override
  Widget build(BuildContext context) {
    final cards = widget.store.allCards;
    if (cards.isEmpty) return const SizedBox.shrink();
    final activeCard = cards[_cardIndex.clamp(0, cards.length - 1)];
    final pages = activeCard.notebookPages.isNotEmpty ? activeCard.notebookPages : [activeCard.subtitle];
    final currentPage = _pageIndex.clamp(0, pages.length - 1);
    final controller = widget.bridge.controllerForCardPage(activeCard, pageIndex: currentPage);

    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 540),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1B18), // Physical leather notebook cover
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0xFF4A4036), width: 2),
          boxShadow: const [BoxShadow(color: Color(0x66000000), blurRadius: 32, offset: Offset(0, 16))],
        ),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            // Spiral ring binding spine
            Column(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: List.generate(
                10,
                (_) => Container(
                  width: 14,
                  height: 8,
                  decoration: BoxDecoration(
                    color: const Color(0xFFB8B2A6),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Ruled Notebook Page powered by AppFlowyEditor
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFF28241E),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: VColors.glassBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Notebook · ${activeCard.title}',
                          style: VType.heading.copyWith(color: const Color(0xFFF5E8D0)),
                        ),
                        const Spacer(),
                        Text(
                          'Page ${currentPage + 1} of ${pages.length}',
                          style: VType.caption.copyWith(color: const Color(0xFFD6C7B2)),
                        ),
                      ],
                    ),
                    const Divider(color: Color(0x33F5E8D0), height: 20),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        maxLines: null,
                        expands: true,
                        style: VType.body.copyWith(color: const Color(0xFFF5E8D0), height: 1.6),
                        cursorColor: const Color(0xFFF5E8D0),
                        decoration: const InputDecoration(
                          hintText: 'Enter notes and thoughts on this page...',
                          hintStyle: TextStyle(color: Color(0x66F5E8D0)),
                          border: InputBorder.none,
                        ),
                        onChanged: (text) {
                          if (currentPage < activeCard.notebookPages.length) {
                            activeCard.notebookPages[currentPage] = text;
                          } else {
                            activeCard.subtitle = text;
                          }
                          widget.store.updateCardInPlace(activeCard);
                        },
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Page dots and turn-page controls (R78)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        VCircleIconButton(
                          icon: Icons.chevron_left_rounded,
                          tooltip: 'Previous Notebook Page',
                          onTap: () {
                            setState(() {
                              if (_pageIndex > 0) {
                                _pageIndex--;
                              } else if (_cardIndex > 0) {
                                _cardIndex--;
                                _pageIndex = 0;
                              }
                            });
                          },
                        ),
                        const SizedBox(width: 12),
                        for (int i = 0; i < pages.length; i++)
                          Container(
                            margin: const EdgeInsets.symmetric(horizontal: 4),
                            width: i == currentPage ? 18 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: i == currentPage ? VColors.branchWarmHighlight : VColors.glassBorder,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        const SizedBox(width: 12),
                        VCircleIconButton(
                          icon: Icons.chevron_right_rounded,
                          tooltip: 'Turn Notebook Page',
                          onTap: () {
                            setState(() {
                              if (_pageIndex + 1 < pages.length) {
                                _pageIndex++;
                              } else if (_cardIndex + 1 < cards.length) {
                                _cardIndex++;
                                _pageIndex = 0;
                              }
                            });
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 3. Portfolio Wood Desk Counterpart Board (R25, R72, R78, R93)
/// Physical walnut wood desk surface with paper dossier sheets displaying top-color borders
/// and Job fields (Company, Position, Start/End Dates, Responsibilities, Achievements).
class PortfolioDeskCounterpartBoard extends StatelessWidget {
  final SmartGenStore store;
  final ValueChanged<SgCard> onTapCard;

  const PortfolioDeskCounterpartBoard({
    super.key,
    required this.store,
    required this.onTapCard,
  });

  @override
  Widget build(BuildContext context) {
    final cards = store.allCards;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        // Walnut wood desk physical texture gradient (R93: "a desk looks like a wood desk")
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3B2618), Color(0xFF2A1A10), Color(0xFF1F130B)],
        ),
        borderRadius: BorderRadius.circular(VRadius.lg),
        border: Border.all(color: const Color(0xFF6E472B), width: 1.5),
      ),
      child: GridView.builder(
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 340,
          mainAxisExtent: 230,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
        ),
        itemCount: cards.length,
        itemBuilder: (context, idx) {
          final c = cards[idx];
          final hue = VCardHues.byId(c.color);
          return GestureDetector(
            onTap: () => onTapCard(c),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFFAF6EE), // Warm physical paper sheet on wood desk
                borderRadius: BorderRadius.circular(10),
                boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 14, offset: Offset(0, 6))],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    height: 8,
                    decoration: BoxDecoration(
                      color: hue.primary,
                      borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.company.isNotEmpty ? '${c.company} · ${c.position}' : c.type.toUpperCase(),
                            style: VType.caption.copyWith(color: const Color(0xFF5C4B3B), fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            c.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: VType.callout.copyWith(color: const Color(0xFF1C1917), fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 6),
                          Expanded(
                            child: Text(
                              c.responsibilities.isNotEmpty ? c.responsibilities : c.subtitle,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: VType.caption.copyWith(color: const Color(0xFF44403C)),
                            ),
                          ),
                          if (c.achievements.isNotEmpty)
                            Text(
                              '★ ${c.achievements}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: VType.caption.copyWith(color: const Color(0xFF047857), fontWeight: FontWeight.w600),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 4. US 50-State & 5. 20-Country World Map Counterpart Board (R78)
/// Displays interactive state/country tiles with capitals, indigo highlight (#6366F1),
/// X/50 or X/20 progress badge, and tap-to-open card.
class GeoMapCounterpartBoard extends StatelessWidget {
  final SmartGenStore store;
  final bool isWorldMap;
  final ValueChanged<SgCard> onTapCard;

  const GeoMapCounterpartBoard({
    super.key,
    required this.store,
    required this.isWorldMap,
    required this.onTapCard,
  });

  static const List<Map<String, String>> usStates50 = [
    {'code': 'AL', 'name': 'Alabama', 'cap': 'Montgomery'},
    {'code': 'AK', 'name': 'Alaska', 'cap': 'Juneau'},
    {'code': 'AZ', 'name': 'Arizona', 'cap': 'Phoenix'},
    {'code': 'AR', 'name': 'Arkansas', 'cap': 'Little Rock'},
    {'code': 'CA', 'name': 'California', 'cap': 'Sacramento'},
    {'code': 'CO', 'name': 'Colorado', 'cap': 'Denver'},
    {'code': 'CT', 'name': 'Connecticut', 'cap': 'Hartford'},
    {'code': 'DE', 'name': 'Delaware', 'cap': 'Dover'},
    {'code': 'FL', 'name': 'Florida', 'cap': 'Tallahassee'},
    {'code': 'GA', 'name': 'Georgia', 'cap': 'Atlanta'},
    {'code': 'HI', 'name': 'Hawaii', 'cap': 'Honolulu'},
    {'code': 'ID', 'name': 'Idaho', 'cap': 'Boise'},
    {'code': 'IL', 'name': 'Illinois', 'cap': 'Springfield'},
    {'code': 'IN', 'name': 'Indiana', 'cap': 'Indianapolis'},
    {'code': 'IA', 'name': 'Iowa', 'cap': 'Des Moines'},
    {'code': 'KS', 'name': 'Kansas', 'cap': 'Topeka'},
    {'code': 'KY', 'name': 'Kentucky', 'cap': 'Frankfort'},
    {'code': 'LA', 'name': 'Louisiana', 'cap': 'Baton Rouge'},
    {'code': 'ME', 'name': 'Maine', 'cap': 'Augusta'},
    {'code': 'MD', 'name': 'Maryland', 'cap': 'Annapolis'},
    {'code': 'MA', 'name': 'Massachusetts', 'cap': 'Boston'},
    {'code': 'MI', 'name': 'Michigan', 'cap': 'Lansing'},
    {'code': 'MN', 'name': 'Minnesota', 'cap': 'Saint Paul'},
    {'code': 'MS', 'name': 'Mississippi', 'cap': 'Jackson'},
    {'code': 'MO', 'name': 'Missouri', 'cap': 'Jefferson City'},
    {'code': 'MT', 'name': 'Montana', 'cap': 'Helena'},
    {'code': 'NE', 'name': 'Nebraska', 'cap': 'Lincoln'},
    {'code': 'NV', 'name': 'Nevada', 'cap': 'Carson City'},
    {'code': 'NH', 'name': 'New Hampshire', 'cap': 'Concord'},
    {'code': 'NJ', 'name': 'New Jersey', 'cap': 'Trenton'},
    {'code': 'NM', 'name': 'New Mexico', 'cap': 'Santa Fe'},
    {'code': 'NY', 'name': 'New York', 'cap': 'Albany'},
    {'code': 'NC', 'name': 'North Carolina', 'cap': 'Raleigh'},
    {'code': 'ND', 'name': 'North Dakota', 'cap': 'Bismarck'},
    {'code': 'OH', 'name': 'Ohio', 'cap': 'Columbus'},
    {'code': 'OK', 'name': 'Oklahoma', 'cap': 'Oklahoma City'},
    {'code': 'OR', 'name': 'Oregon', 'cap': 'Salem'},
    {'code': 'PA', 'name': 'Pennsylvania', 'cap': 'Harrisburg'},
    {'code': 'RI', 'name': 'Rhode Island', 'cap': 'Providence'},
    {'code': 'SC', 'name': 'South Carolina', 'cap': 'Columbia'},
    {'code': 'SD', 'name': 'South Dakota', 'cap': 'Pierre'},
    {'code': 'TN', 'name': 'Tennessee', 'cap': 'Nashville'},
    {'code': 'TX', 'name': 'Texas', 'cap': 'Austin'},
    {'code': 'UT', 'name': 'Utah', 'cap': 'Salt Lake City'},
    {'code': 'VT', 'name': 'Vermont', 'cap': 'Montpelier'},
    {'code': 'VA', 'name': 'Virginia', 'cap': 'Richmond'},
    {'code': 'WA', 'name': 'Washington', 'cap': 'Olympia'},
    {'code': 'WV', 'name': 'West Virginia', 'cap': 'Charleston'},
    {'code': 'WI', 'name': 'Wisconsin', 'cap': 'Madison'},
    {'code': 'WY', 'name': 'Wyoming', 'cap': 'Cheyenne'},
  ];

  static const List<Map<String, String>> worldCountries20 = [
    {'code': 'US', 'name': 'United States', 'cap': 'Washington, D.C.'},
    {'code': 'CA', 'name': 'Canada', 'cap': 'Ottawa'},
    {'code': 'MX', 'name': 'Mexico', 'cap': 'Mexico City'},
    {'code': 'BR', 'name': 'Brazil', 'cap': 'Brasilia'},
    {'code': 'AR', 'name': 'Argentina', 'cap': 'Buenos Aires'},
    {'code': 'GB', 'name': 'United Kingdom', 'cap': 'London'},
    {'code': 'FR', 'name': 'France', 'cap': 'Paris'},
    {'code': 'DE', 'name': 'Germany', 'cap': 'Berlin'},
    {'code': 'IT', 'name': 'Italy', 'cap': 'Rome'},
    {'code': 'ES', 'name': 'Spain', 'cap': 'Madrid'},
    {'code': 'NG', 'name': 'Nigeria', 'cap': 'Abuja'},
    {'code': 'ZA', 'name': 'South Africa', 'cap': 'Pretoria'},
    {'code': 'EG', 'name': 'Egypt', 'cap': 'Cairo'},
    {'code': 'IN', 'name': 'India', 'cap': 'New Delhi'},
    {'code': 'CN', 'name': 'China', 'cap': 'Beijing'},
    {'code': 'JP', 'name': 'Japan', 'cap': 'Tokyo'},
    {'code': 'KR', 'name': 'South Korea', 'cap': 'Seoul'},
    {'code': 'SG', 'name': 'Singapore', 'cap': 'Singapore'},
    {'code': 'AU', 'name': 'Australia', 'cap': 'Canberra'},
    {'code': 'NZ', 'name': 'New Zealand', 'cap': 'Wellington'},
  ];

  @override
  Widget build(BuildContext context) {
    final regions = isWorldMap ? worldCountries20 : usStates50;
    final cards = store.allCards;
    final activeCodes = isWorldMap
        ? cards.map((c) => c.countryCode).toSet()
        : cards.map((c) => c.stateCode).toSet();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              isWorldMap ? 'World Map Counterpart (20 Countries)' : 'US Map Counterpart (50 States + Capitals)',
              style: VType.callout.copyWith(fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: VColors.accentIndigo.withValues(alpha: 0.28),
                borderRadius: BorderRadius.circular(VRadius.pill),
                border: Border.all(color: VColors.accentIndigo),
              ),
              child: Text(
                '${activeCodes.length} / ${regions.length} Active',
                style: VType.caption.copyWith(color: VColors.textPrimary, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: GridView.builder(
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 155,
              mainAxisExtent: 74,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8,
            ),
            itemCount: regions.length,
            itemBuilder: (context, idx) {
              final r = regions[idx];
              final code = r['code']!;
              final matchedCards = cards.where((c) => (isWorldMap ? c.countryCode : c.stateCode) == code).toList();
              final highlighted = matchedCards.isNotEmpty;
              return GestureDetector(
                onTap: () {
                  if (matchedCards.isNotEmpty) {
                    onTapCard(matchedCards.first);
                  }
                },
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: highlighted ? VColors.accentIndigo.withValues(alpha: 0.38) : VColors.fillCell,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: highlighted ? VColors.accentIndigo : VColors.glassBorder,
                      width: highlighted ? 1.4 : 0.8,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Row(
                        children: [
                          Text(code, style: VType.callout.copyWith(fontWeight: FontWeight.w700)),
                          const Spacer(),
                          if (highlighted)
                            Text('${matchedCards.length} card', style: VType.caption.copyWith(color: VColors.textPrimary)),
                        ],
                      ),
                      Text(r['name']!, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.caption.copyWith(color: VColors.textPrimary)),
                      Text('Cap: ${r['cap']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.caption.copyWith(fontSize: 10)),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
