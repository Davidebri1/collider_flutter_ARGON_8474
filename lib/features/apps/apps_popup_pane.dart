import 'dart:ui' show ImageFilter;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import '../../core/animation/shared_element.dart';
import '../../core/theme/specular_border.dart';
import '../../core/vision/vision_kit.dart';

/// REQ-01 App Grid (Vision OS Design System 2:6774, visionOS Home 97:34752):
/// circular app icons float directly over a spatial depth-of-field backdrop with unified visionOS materialization.
class AppsPopupPane extends StatefulWidget {
  final VoidCallback onClose;
  final VoidCallback onOpenSmartGen;
  final VoidCallback onOpenDiscoverMarket;
  final VoidCallback onOpenThemeGallery;
  final VoidCallback onOpenPremiumMarketplace;
  final VoidCallback onOpenFiles;
  final VoidCallback onOpenMusicPlayer;
  final VoidCallback onOpenBrowser;
  final VoidCallback onOpenDocuments;

  final String? themeArt;

  const AppsPopupPane({
    super.key,
    required this.onClose,
    required this.onOpenSmartGen,
    required this.onOpenDiscoverMarket,
    required this.onOpenThemeGallery,
    required this.onOpenPremiumMarketplace,
    required this.onOpenFiles,
    required this.onOpenMusicPlayer,
    required this.onOpenBrowser,
    required this.onOpenDocuments,
    this.themeArt,
  });

  @override
  State<AppsPopupPane> createState() => _AppsPopupPaneState();
}

class _AppsPopupPaneState extends State<AppsPopupPane> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  )..forward();
  late final Animation<double> _fade = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
  late final Animation<double> _scale = Tween<double>(begin: 0.96, end: 1.0).animate(
    CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic),
  );

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // R13 & D4: Seven apps on the platter (Smart Gen, Discover Market, Theme Gallery, Premium Theme Marketplace, Files, Music Player, Browser).
    final apps = [
      _App('Smart Gen', 'smart_gen', widget.onOpenSmartGen),
      _App('Discover Market', 'discover', widget.onOpenDiscoverMarket),
      _App('Theme Gallery', 'theme_gallery', widget.onOpenThemeGallery),
      _App('Premium Market', 'premium_market', widget.onOpenPremiumMarketplace),
      _App('Files', 'files', widget.onOpenFiles),
      _App('Music Player', 'music', widget.onOpenMusicPlayer),
      _App('Browser', 'browser', widget.onOpenBrowser),
    ];

    final size = MediaQuery.of(context).size;
    const perRow = 4;
    final iconSize = size.width < 480 ? 40.0 : 46.0;
    final cell = iconSize + 22;

    final rows = <List<_App>>[];
    for (int i = 0; i < apps.length; i += perRow) {
      rows.add(apps.sublist(i, (i + perRow).clamp(0, apps.length)));
    }

    final grid = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int r = 0; r < rows.length; r++) ...[
          if (r > 0) const SizedBox(height: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final a in rows[r])
                SizedBox(
                  width: cell,
                  child: _AppIcon(
                    index: apps.indexOf(a),
                    app: a,
                    size: iconSize,
                    onTap: () {
                      widget.onClose();
                      a.onTap();
                    },
                  ),
                ),
            ],
          ),
        ],
      ],
    );

    return CallbackShortcuts(
      bindings: <ShortcutActivator, VoidCallback>{
        const SingleActivator(LogicalKeyboardKey.escape): widget.onClose,
      },
      child: Focus(
        autofocus: true,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Click-away only. A temporary pane is seconds of attention: the wallpaper
            // and the work beneath it stay visible and untouched. The only glass is
            // the frosted container around the apps themselves, below.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: widget.onClose,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 72,
              child: Center(
                child: FadeTransition(
                  opacity: _fade,
                  child: ScaleTransition(
                    scale: _scale,
                    alignment: Alignment.bottomCenter,
                    child: GestureDetector(
                      onTap: () {},
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(VRadius.card),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x47000000),
                              blurRadius: 40,
                              spreadRadius: 2,
                              offset: Offset(0, 16),
                            ),
                            BoxShadow(
                              color: Color(0x14FFFFFF),
                              blurRadius: 1,
                              offset: Offset(0, -0.5),
                            ),
                          ],
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(VRadius.card),
                          child: BackdropFilter(
                            filter: ImageFilter.blur(sigmaX: 32, sigmaY: 32),
                            child: CustomPaint(
                              foregroundPainter: const SpecularRimPainter(
                                borderRadius: VRadius.card,
                                strokeWidth: 0.6,
                                lightIntensity: 1.2,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 15),
                                decoration: BoxDecoration(
                                  color: const Color(0x1AFFFFFF), // Pure translucent visionOS optical glass per R4/R37
                                  borderRadius: BorderRadius.circular(VRadius.card),
                                ),
                                child: EdgeFade(
                                  fadeHeight: 12,
                                  child: SingleChildScrollView(
                                    physics: const BouncingScrollPhysics(),
                                    child: grid,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _App {
  final String label;
  final String art;
  final VoidCallback onTap;
  const _App(this.label, this.art, this.onTap);
}

class _AppIcon extends StatefulWidget {
  final _App app;
  final double size;
  final int index;
  final VoidCallback onTap;
  const _AppIcon({required this.app, required this.size, required this.onTap, this.index = 0});

  @override
  State<_AppIcon> createState() => _AppIconState();
}

class _AppIconState extends State<_AppIcon> {
  bool _hover = false;
  final GlobalKey _iconKey = GlobalKey();

  /// The icon is the shared element: it travels with the surface it opens,
  /// so the hand-off is a movement rather than a cut.
  void _open() {
    final box = _iconKey.currentContext?.findRenderObject() as RenderBox?;
    final from = box == null ? Rect.zero : (box.localToGlobal(Offset.zero) & box.size);
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final screen = MediaQuery.sizeOf(context);
    final art = widget.app.art;
    final asset = 'assets/icons/apps/claude_app_$art.png';

    widget.onTap();

    // Everything the flight needs is captured now: this icon is about to be
    // taken down with the platter.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      SharedElementHandoff.fly(
        overlay: overlay,
        element: ClipOval(
          child: Image.asset(asset, fit: BoxFit.contain, filterQuality: FilterQuality.high),
        ),
        from: from,
        to: SharedElementSlot.destinationFor(art, screen),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = widget.size;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: VPress(
        onTap: _open,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: _hover ? 1.06 : 1.0,
              duration: VMotion.fast,
              curve: Curves.easeOutCubic,
              child: Container(
                key: _iconKey,
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _hover ? const Color(0x80FFFFFF) : const Color(0x3DFFFFFF),
                    width: _hover ? 1.2 : 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0x42000000),
                      blurRadius: _hover ? 20 : 12,
                      offset: Offset(0, _hover ? 8 : 5),
                    ),
                    if (_hover)
                      const BoxShadow(
                        color: Color(0x38FFFFFF),
                        blurRadius: 16,
                        spreadRadius: 1,
                      ),
                  ],
                ),
                child: ClipOval(
                  child: Image.asset(
                    'assets/icons/apps/claude_app_${widget.app.art}.png',
                    width: size,
                    height: size,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 5),
            SizedBox(
              height: 28,
              child: Text(
                widget.app.label,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: VType.caption(
                  color: _hover ? Colors.white : VColors.textPrimary,
                  weight: _hover ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
