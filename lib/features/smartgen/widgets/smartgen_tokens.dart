import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// VisionOS Spatial Design Tokens for Smart Gen (PRD 5 / tokens.json).
class VColors {
  VColors._();

  static const Color surfaceScaffold = Color(0xFF07080B);
  static const Color glassFill = Color(0x2CFFFFFF);
  static const Color glassBorder = Color(0x1FFFFFFF);
  static const Color glassHighlight = Color(0x3DFFFFFF);

  static const Color fillCell = Color(0x14FFFFFF);      // rgba(255,255,255,0.078)
  static const Color fillActive = Color(0x38FFFFFF);    // rgba(255,255,255,0.22)
  static const Color fillRecessed = Color(0x59000000);  // rgba(0,0,0,0.35)
  static const Color overlayLight = Color(0x2EFFFFFF);  // rgba(255,255,255,0.18)
  static const Color overlayDark = Color(0x59000000);   // rgba(0,0,0,0.35)

  // High-contrast primary text
  static const Color textPrimary = Color(0xFFFFFFFF);
  static const Color textSecondary = Color(0xB3FFFFFF); // 0.70
  static const Color textTertiary = Color(0x73FFFFFF);  // 0.45

  static const Color accentBlue = Color(0xFF0A84FF);
  static const Color accentGreen = Color(0xFF30D158);
  static const Color accentRed = Color(0xFFFF453A);
  static const Color accentOrange = Color(0xFFFF9F0A);
  static const Color accentPurple = Color(0xFFBF5AF2);
  static const Color accentTeal = Color(0xFF64D2FF);
  static const Color accentIndigo = Color(0xFF6366F1);
  static const Color branchWarmHighlight = Color(0xFFF5E8D0); // R53 isolated branch highlight
}

class VSpacing {
  VSpacing._();

  static const double xxs = 4.0;
  static const double xs = 8.0;
  static const double sm = 12.0;
  static const double md = 16.0;
  static const double lg = 20.0;
  static const double xl = 24.0;
  static const double xxl = 32.0;
  static const double xxxl = 40.0;
}

class VRadius {
  VRadius._();

  static const double xs = 6.0;
  static const double sm = 10.0;
  static const double md = 14.0;
  static const double lg = 22.0;
  static const double card = 24.0;
  static const double window = 32.0;
  static const double pill = 999.0;
}

class VType {
  VType._();

  static const TextStyle title = TextStyle(
    fontSize: 24,
    height: 1.1,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.1,
    color: VColors.textPrimary,
  );

  static const TextStyle title2 = TextStyle(
    fontSize: 20,
    height: 1.3,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.1,
    color: VColors.textPrimary,
  );

  static const TextStyle heading = TextStyle(
    fontSize: 17,
    height: 1.3,
    fontWeight: FontWeight.w600,
    letterSpacing: -0.1,
    color: VColors.textPrimary,
  );

  static const TextStyle body = TextStyle(
    fontSize: 15,
    height: 1.45,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.1,
    color: VColors.textPrimary,
  );

  static const TextStyle callout = TextStyle(
    fontSize: 13,
    height: 1.3,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.1,
    color: VColors.textPrimary,
  );

  static const TextStyle footnote = TextStyle(
    fontSize: 13,
    height: 1.3,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.1,
    color: VColors.textSecondary,
  );

  static const TextStyle caption = TextStyle(
    fontSize: 11,
    height: 1.3,
    fontWeight: FontWeight.w400,
    letterSpacing: -0.1,
    color: VColors.textTertiary,
  );

  static const TextStyle tabularTimer = TextStyle(
    fontSize: 12,
    height: 1.2,
    fontWeight: FontWeight.w700,
    color: VColors.textPrimary,
    fontFeatures: [FontFeature.tabularFigures()],
  );
}

/// R70 & R89: Cover palette swatch definitions for full-card surface tinting.
/// Card color applies to the entire card face and detail sheet as a translucent gradient wash.
class VCardHue {
  final String id;
  final String label;
  final Color primary;
  final Color secondary;

  const VCardHue({
    required this.id,
    required this.label,
    required this.primary,
    required this.secondary,
  });

  LinearGradient surfaceGradient({double opacity = 0.28}) {
    if (id == 'none') {
      return const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x16FFFFFF), Color(0x0AFFFFFF)],
      );
    }
    return LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [
        primary.withValues(alpha: opacity),
        secondary.withValues(alpha: opacity * 0.65),
      ],
    );
  }
}

class VCardHues {
  VCardHues._();

  static const List<VCardHue> palette = [
    VCardHue(id: 'none', label: 'None', primary: Color(0xFFFFFFFF), secondary: Color(0xFF8E8E93)),
    VCardHue(id: 'cobalt', label: 'Cobalt Glass', primary: Color(0xFF0A84FF), secondary: Color(0xFF1D4ED8)),
    VCardHue(id: 'emerald', label: 'Emerald Frost', primary: Color(0xFF30D158), secondary: Color(0xFF047857)),
    VCardHue(id: 'amber', label: 'Solar Amber', primary: Color(0xFFFF9F0A), secondary: Color(0xFFB45309)),
    VCardHue(id: 'crimson', label: 'Crimson Pulse', primary: Color(0xFFFF453A), secondary: Color(0xFFBE123C)),
    VCardHue(id: 'violet', label: 'Nebula Violet', primary: Color(0xFFBF5AF2), secondary: Color(0xFF6D28D9)),
    VCardHue(id: 'cyan', label: 'Glacier Cyan', primary: Color(0xFF64D2FF), secondary: Color(0xFF0E7490)),
    VCardHue(id: 'indigo', label: 'Deep Indigo', primary: Color(0xFF6366F1), secondary: Color(0xFF3730A3)),
    VCardHue(id: 'rose', label: 'Quartz Rose', primary: Color(0xFFFF375F), secondary: Color(0xFF9D174D)),
  ];

  static VCardHue byId(String? id) {
    if (id == null || id.isEmpty) return palette.first;
    return palette.firstWhere((h) => h.id == id, orElse: () => palette.first);
  }
}

/// R77: Every icon-only button has an explicit Tooltip.
class VCircleIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool selected;
  final double size;
  final Color? iconColor;

  const VCircleIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    this.onTap,
    this.selected = false,
    this.size = 36.0,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      waitDuration: const Duration(milliseconds: 250),
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: selected ? VColors.fillActive : VColors.fillCell,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? VColors.glassHighlight : VColors.glassBorder,
              width: 0.8,
            ),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: size * 0.48,
            color: iconColor ?? (selected ? VColors.textPrimary : VColors.textSecondary),
          ),
        ),
      ),
    );
  }
}

class VCloseButton extends StatelessWidget {
  final VoidCallback onTap;
  final String tooltip;

  const VCloseButton({
    super.key,
    required this.onTap,
    this.tooltip = 'Close Window',
  });

  @override
  Widget build(BuildContext context) {
    return VCircleIconButton(
      icon: Icons.close_rounded,
      tooltip: tooltip,
      onTap: onTap,
      size: 36.0,
    );
  }
}

/// R45: Formal Title Case pill for segmented ornaments and tabs.
class VTabPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;

  const VTabPill({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.leading,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: selected ? VColors.fillActive : Colors.transparent,
          borderRadius: BorderRadius.circular(VRadius.pill),
          border: Border.all(
            color: selected ? VColors.glassHighlight : Colors.transparent,
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: VType.callout.copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                color: selected ? VColors.textPrimary : VColors.textSecondary,
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 6),
              trailing!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Recessed search capsule inside work surfaces.
class VSearchCapsule extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;

  const VSearchCapsule({
    super.key,
    required this.controller,
    this.hintText = 'Search Smart Gen Items...',
    this.onChanged,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: VColors.fillRecessed,
        borderRadius: BorderRadius.circular(VRadius.pill),
        border: Border.all(color: VColors.glassBorder, width: 0.8),
      ),
      child: Row(
        children: [
          const Icon(Icons.search_rounded, size: 16, color: VColors.textSecondary),
          const SizedBox(width: 4),
          Expanded(
            child: Material(
              type: MaterialType.transparency,
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                style: VType.callout,
                decoration: InputDecoration(
                  isDense: true,
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  hintText: hintText,
                  hintStyle: VType.caption.copyWith(fontSize: 13),
                ),
              ),
            ),
          ),
          if (controller.text.isNotEmpty)
            Tooltip(
              message: 'Clear Search',
              child: GestureDetector(
                onTap: () {
                  controller.clear();
                  onChanged?.call('');
                  onClear?.call();
                },
                child: const Icon(Icons.cancel_rounded, size: 15, color: VColors.textTertiary),
              ),
            ),
        ],
      ),
    );
  }
}

/// 5_ARGON_6420 2D Canvas Dot Grid Painter (const step = 24.0).
class CanvasGridPainter extends CustomPainter {
  final double step;
  final Color dotColor;
  const CanvasGridPainter({this.step = 24.0, this.dotColor = const Color(0x18FFFFFF)});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = dotColor;
    for (double x = 16; x < size.width; x += step) {
      for (double y = 16; y < size.height; y += step) {
        canvas.drawCircle(Offset(x, y), 1.0, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class NoScrollbarBehavior extends MaterialScrollBehavior {
  const NoScrollbarBehavior();
  @override
  Widget buildScrollbar(BuildContext context, Widget child, ScrollableDetails details) => child;
}

/// Floating ornament capsule (Plane 3 elevated glass).
class VFloatingOrnament extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const VFloatingOrnament({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: const Color(0x38000000),
        borderRadius: BorderRadius.circular(VRadius.pill),
        border: Border.all(color: VColors.glassHighlight, width: 0.8),
        boxShadow: const [BoxShadow(color: Color(0x4D000000), blurRadius: 24, offset: Offset(0, 12))],
      ),
      child: child,
    );
  }
}

/// Durable work-surface frame for Smart Gen (Vision Pro UI Kit 30:75 Keynote window).
/// Bounded centered window pane with Escape key listener and close button.
class VWorkSurface extends StatelessWidget {
  final String title;
  final VoidCallback onClose;
  final List<Widget> toolbarActions;
  final Widget? search;
  final Widget? subHeader;
  final Widget child;
  final List<String> tabs;
  final int activeTab;
  final ValueChanged<int>? onTab;

  const VWorkSurface({
    super.key,
    required this.title,
    required this.onClose,
    required this.child,
    this.toolbarActions = const [],
    this.search,
    this.subHeader,
    this.tabs = const [],
    this.activeTab = 0,
    this.onTab,
  });

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): onClose,
      },
      child: Focus(
        autofocus: true,
        child: ScrollConfiguration(
          behavior: const NoScrollbarBehavior(),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 16.0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1220, maxHeight: 820),
                child: Material(
                  type: MaterialType.transparency,
                  child: Column(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(VSpacing.lg),
                          decoration: BoxDecoration(
                            color: const Color(0x1AFFFFFF), // Pure translucent visionOS optical glass per R4/R37
                            borderRadius: BorderRadius.circular(VRadius.window),
                            border: Border.all(color: VColors.glassBorder, width: 0.8),
                            boxShadow: const [
                              BoxShadow(color: Color(0x42000000), blurRadius: 32, offset: Offset(0, 16)),
                              BoxShadow(color: Color(0x14FFFFFF), blurRadius: 1, offset: Offset(0, -0.5)),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _buildWindowHeader(),
                              if (subHeader != null) ...[
                                const SizedBox(height: VSpacing.sm),
                                subHeader!,
                              ],
                              const SizedBox(height: VSpacing.md),
                              Expanded(child: child),
                            ],
                          ),
                        ),
                      ),
                      if (tabs.isNotEmpty) ...[
                        const SizedBox(height: VSpacing.sm),
                        VFloatingOrnament(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (int i = 0; i < tabs.length; i++)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 3),
                                    child: VTabPill(
                                      label: tabs[i],
                                      selected: i == activeTab,
                                      onTap: onTab != null ? () => onTab!(i) : null,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWindowHeader() {
    final titleText = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: VType.heading,
    );
    final actions = toolbarActions.isEmpty
        ? null
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: toolbarActions,
          );
    return LayoutBuilder(
      builder: (context, constraints) {
        // At the phone width the title, the search capsule and the toolbar
        // cannot share one line. The search moves onto its own line, so the
        // title keeps its full name and no control is squeezed to a circle.
        if (constraints.maxWidth < 560) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  VCloseButton(onTap: onClose, tooltip: 'Close $title'),
                  const SizedBox(width: VSpacing.md),
                  Expanded(child: titleText),
                  if (actions != null) ...[
                    const SizedBox(width: VSpacing.sm),
                    actions,
                  ],
                ],
              ),
              if (search != null) ...[
                const SizedBox(height: VSpacing.sm),
                search!,
              ],
            ],
          );
        }
        return Row(
          children: [
            VCloseButton(onTap: onClose, tooltip: 'Close $title'),
            const SizedBox(width: VSpacing.md),
            if (search != null) ...[
              Flexible(child: titleText),
              const SizedBox(width: VSpacing.md),
              Expanded(child: search!),
            ] else
              Expanded(child: titleText),
            if (actions != null) ...[
              const SizedBox(width: VSpacing.sm),
              actions,
            ],
          ],
        );
      },
    );
  }
}

