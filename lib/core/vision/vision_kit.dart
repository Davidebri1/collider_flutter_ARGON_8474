import 'dart:math' as math;
import 'dart:ui';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../theme/edge_fade.dart';
import 'vision_tokens.dart';
import 'hues.dart';

export 'package:cupertino_ui/cupertino_ui.dart'
    hide
        RefreshCallback,
         FlowDelegate,
        BoxShadow,
        LinearGradient,
        RadialGradient,
        SweepGradient,
        Alignment,
        AlignmentDirectional,
        AlignmentGeometry,
        Border,
        BorderDirectional,
        BorderRadius,
        BorderRadiusDirectional,
        BorderRadiusGeometry,
        BorderSide,
        BoxBorder,
        BoxConstraints,
        BoxDecoration,
        BoxFit,
        BoxPainter,
        BoxShape,
        ClipContext,
        Color,
        ColorFilter,
        ColorProperty,
        ColorSwatch,
        Decoration,
        DecorationImage,
        DecorationImagePainter,
        EdgeInsets,
        EdgeInsetsDirectional,
        EdgeInsetsGeometry,
        FlutterLogoDecoration,
        FontWeight,
        FractionalOffset,
        Gradient,
        GradientRotation,
        GradientTransform,
        HSLColor,
        HSVColor,
        ImageChunkEvent,
        ImageConfiguration,
        ImageInfo,
        ImageProvider,
        ImageRepeat,
        ImageShader,
        ImageSizeInfo,
        ImageStream,
        ImageStreamCompleter,
        ImageStreamCompleterHandle,
        ImageStreamListener,
        InlineSpan,
        InlineSpanSemanticsInformation,
        KeyedSubtree,
        MatrixUtils,
        MultiFrameImageStreamCompleter,
        NetworkImage,
        NotchedShape,
        OneFrameImageStreamCompleter,
        OvalBorder,
        Paint,
        PaintingBinding,
        PlaceholderDimensions,
        PlaceholderSpan,
        ResizeImage,
        ResizeImageKey,
        RoundedRectangleBorder,
        ShaderWarmUp,
        ShapeBorder,
        ShapeDecoration,
        StadiumBorder,
        StrutStyle,
        TextAlignVertical,
        TextBaseline,
        TextBox,
        TextDecoration,
        TextDecorationStyle,
        TextDirection,
        TextHeightBehavior,
        TextOverflow,
        TextPainter,
        TextPosition,
        TextRange,
        TextSelection,
        TextSpan,
        TextStyle,
        TextWidthBasis,
        TransformProperty;
export 'vision_tokens.dart';
export 'hues.dart';
export '../theme/edge_fade.dart';
export 'md_text.dart';
export 'detail_view.dart';

/// Glass material levels, mapped to the Convene depth planes.
enum VMaterial { prompt, resting, elevated, modal, work }

extension VMaterialX on VMaterial {
  Color get fill => switch (this) {
        VMaterial.prompt => VColors.glassPrompt,
        VMaterial.resting => VColors.glassResting,
        VMaterial.elevated => VColors.glassElevated,
        VMaterial.modal => VColors.glassModal,
        VMaterial.work => VColors.glassWork,
      };
  double get blur => 32;

  /// Pane glass carries a top highlight; kit glass carries the kit hairline.
  bool get pane => this == VMaterial.prompt || this == VMaterial.resting;
  Color get rim => switch (this) {
        VMaterial.prompt || VMaterial.resting => const Color(0x2EFFFFFF),
        VMaterial.elevated => const Color(0x3DFFFFFF),
        VMaterial.modal => const Color(0x47FFFFFF),
        VMaterial.work => const Color(0x52FFFFFF),
      };
  List<BoxShadow> get shadow => pane ? VShadow.pane : VShadow.ornament;
}

/// Saturation 1.6: the colour of what is behind the glass comes through it.
const List<double> _vibrancy = <double>[
  1.4724, -0.4288, -0.0436, 0, 0,
  -0.1276, 1.1712, -0.0436, 0, 0,
  -0.1276, -0.4288, 1.5564, 0, 0,
  0, 0, 0, 1, 0,
];

/// One-pass glass surface: blur + material fill + hairline + specular rim.
/// Never nest a VGlass inside another VGlass; use plain fills inside.
class VGlass extends StatelessWidget {
  final Widget child;
  final VMaterial material;
  final double radius;
  final EdgeInsetsGeometry padding;
  final Color? fill;
  final bool shadow;

  const VGlass({
    super.key,
    required this.child,
    this.material = VMaterial.resting,
    this.radius = VRadius.card,
    this.padding = EdgeInsets.zero,
    this.fill,
    this.shadow = true,
  });

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return DecoratedBox(
      decoration: BoxDecoration(borderRadius: r, boxShadow: shadow ? material.shadow : null),
      child: ClipRRect(
        borderRadius: r,
        child: BackdropFilter(
          filter: ImageFilter.compose(
            outer: const ColorFilter.matrix(_vibrancy),
            inner: ImageFilter.blur(sigmaX: material.blur, sigmaY: material.blur),
          ),
          child: CustomPaint(
            foregroundPainter: VGlassStroke(radius: radius, pane: material.pane),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(color: fill ?? material.fill, borderRadius: r),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The hairline of a glass surface.
class VGlassStroke extends CustomPainter {
  final double radius;
  final bool pane;
  const VGlassStroke({required this.radius, this.pane = false});

  @override
  void paint(Canvas canvas, Size size) {
    final w = pane ? 1.0 : 1.4;
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: pane
            ? const [Color(0x99FFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x1AFFFFFF)]
            : const [Color(0x66FFFFFF), Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x1AFFFFFF)],
        stops: pane ? const [0, 0.18, 0.8, 1] : const [0, 0.41, 0.57, 1],
      ).createShader(rect);
    final r = (radius - w / 2).clamp(0.0, size.shortestSide / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(w / 2), Radius.circular(r)), paint);
  }

  @override
  bool shouldRepaint(covariant VGlassStroke old) => old.radius != radius || old.pane != pane;
}

/// Recessed capsule (prompt capsule, Safari address bar).
class VRecessed extends StatelessWidget {
  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double? height;
  const VRecessed({super.key, required this.child, this.radius = VRadius.full, this.padding = EdgeInsets.zero, this.height});

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    return CustomPaint(
      foregroundPainter: _RecessedEdge(radius),
      child: Container(
        height: height,
        padding: padding,
        decoration: BoxDecoration(
          borderRadius: r,
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0x361A2232), Color(0x241A2232), Color(0x1F1A2232)],
            stops: [0, 0.35, 1],
          ),
        ),
        child: child,
      ),
    );
  }
}

class _RecessedEdge extends CustomPainter {
  final double radius;
  const _RecessedEdge(this.radius);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x80FFFFFF)],
        stops: [0, 0.6, 1],
      ).createShader(rect);
    final r = (radius - 0.5).clamp(0.0, size.shortestSide / 2);
    canvas.drawRRect(RRect.fromRectAndRadius(rect.deflate(0.5), Radius.circular(r)), paint);
  }

  @override
  bool shouldRepaint(covariant _RecessedEdge old) => old.radius != radius;
}

/// Click-away layer behind an overlay.
class VScrim extends StatelessWidget {
  final VoidCallback? onTap;
  final bool blur;
  final bool soft;

  const VScrim({super.key, this.onTap, this.blur = true, this.soft = false});

  @override
  Widget build(BuildContext context) {
    final dim = Container(color: soft ? const Color(0x14000000) : VOverlay.scrim);
    if (!blur || soft) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: dim,
      );
    }
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ClipRect(
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: VBlur.medium, sigmaY: VBlur.medium),
          child: dim,
        ),
      ),
    );
  }
}

/// Press physics from the kit: scale 0.97, look glow on hover/press.
class VPress extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? tooltip;
  final double minHitSize;
  const VPress({
    super.key,
    required this.child,
    this.onTap,
    this.tooltip,
    this.minHitSize = 0,
  });

  @override
  State<VPress> createState() => _VPressState();
}

class _GlowPainter extends CustomPainter {
  final ValueNotifier<Offset?> at;
  final Animation<double> amount;
  _GlowPainter(this.at, this.amount) : super(repaint: Listenable.merge([at, amount]));

  @override
  void paint(Canvas canvas, Size size) {
    final a = amount.value;
    if (a <= 0.001 || size.isEmpty) return;
    final c = at.value ?? size.center(Offset.zero);
    final r = (size.longestSide * 0.7).clamp(22.0, 180.0);
    final radius = Radius.circular((size.shortestSide / 2).clamp(0.0, 22.0));
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(Offset.zero & size, radius));
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..blendMode = BlendMode.plus
        ..shader = RadialGradient(
          colors: [
            Colors.white.withValues(alpha: 0.2 * a),
            Colors.white.withValues(alpha: 0.07 * a),
            Colors.white.withValues(alpha: 0),
          ],
          stops: const [0, 0.45, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r)),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GlowPainter old) => false;
}

class _VPressState extends State<VPress> with SingleTickerProviderStateMixin {
  bool _down = false;
  bool _over = false;
  final ValueNotifier<Offset?> _at = ValueNotifier(null);
  late final AnimationController _glow = AnimationController(vsync: this, duration: const Duration(milliseconds: 220));

  void _light() => _glow.animateTo(
        _down ? 1.0 : (_over ? 0.6 : 0.0),
        duration: Duration(milliseconds: _down ? 90 : 320),
        curve: _down ? Curves.easeOut : Curves.easeOutCubic,
      );

  @override
  void dispose() {
    _glow.dispose();
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    Widget inner = AnimatedScale(
      scale: _down ? VMotion.pressedScale : 1,
      duration: _down ? VMotion.fast : const Duration(milliseconds: 340),
      curve: _down ? Curves.easeOutCubic : Curves.easeOutBack,
      child: CustomPaint(foregroundPainter: _GlowPainter(_at, _glow), child: widget.child),
    );
    if (widget.minHitSize > 0) {
      inner = ConstrainedBox(
        constraints: BoxConstraints(minWidth: widget.minHitSize, minHeight: widget.minHitSize),
        child: Center(widthFactor: 1, heightFactor: 1, child: inner),
      );
    }
    Widget w = MouseRegion(
      cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
      onEnter: enabled
          ? (e) {
              _over = true;
              _at.value = e.localPosition;
              _light();
            }
          : null,
      onHover: enabled ? (e) => _at.value = e.localPosition : null,
      onExit: enabled
          ? (_) {
              _over = false;
              _light();
            }
          : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: enabled
            ? (d) {
                _at.value = d.localPosition;
                setState(() => _down = true);
                _light();
                HapticFeedback.selectionClick();
              }
            : null,
        onTapUp: enabled
            ? (_) {
                setState(() => _down = false);
                _light();
              }
            : null,
        onTapCancel: enabled
            ? () {
                setState(() => _down = false);
                _light();
              }
            : null,
        child: inner,
      ),
    );
    if (widget.tooltip != null && widget.tooltip!.isNotEmpty) {
      w = Tooltip(
        message: widget.tooltip!,
        excludeFromSemantics: true,
        waitDuration: const Duration(milliseconds: 550),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xEB141620),
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(color: const Color(0x38FFFFFF), width: 0.6),
          boxShadow: VShadow.subtle,
        ),
        textStyle: VType.caption(color: VColors.textPrimary, weight: FontWeight.w500),
        child: w,
      );
    }
    return w;
  }
}

/// Borderless visionOS glyph at rest; subtle hover platter appears only on pointer hover.
class VHoverGlyph extends StatefulWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final String? tooltip;
  final Color? iconColor;

  const VHoverGlyph({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 32,
    this.tooltip,
    this.iconColor,
  });

  @override
  State<VHoverGlyph> createState() => _VHoverGlyphState();
}

class _VHoverGlyphState extends State<VHoverGlyph> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.iconColor ?? vHueFor(widget.icon) ?? VColors.textSecondary;
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = false),
        child: VPress(
          onTap: widget.onTap,
          tooltip: widget.tooltip,
          child: AnimatedContainer(
            duration: VMotion.fast,
            width: widget.size,
            height: widget.size,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: _hover ? const Color(0x1FFFFFFF) : Colors.transparent,
            ),
            child: Icon(
              widget.icon,
              size: widget.size * 0.54,
              color: _hover ? VColors.textPrimary : c,
            ),
          ),
        ),
      ),
    );
  }
}

/// VisionOS icon action: borderless glyph at rest unless [selected] or [floating].
class VCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final double size;
  final bool selected;
  final bool floating; // own blur when floating directly over the wallpaper
  final String? tooltip;
  final Color? iconColor;

  const VCircleButton({
    super.key,
    required this.icon,
    this.onTap,
    this.size = 36,
    this.selected = false,
    this.floating = false,
    this.tooltip,
    this.iconColor,
  });

  @override
  Widget build(BuildContext context) {
    if (!selected && !floating) {
      return VHoverGlyph(
        icon: icon,
        onTap: onTap,
        size: size,
        tooltip: tooltip,
        iconColor: iconColor,
      );
    }
    final core = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? VColors.fillActive : VColors.glassElevated,
        border: Border.all(color: selected ? const Color(0x4DFFFFFF) : const Color(0x28FFFFFF), width: 0.6),
      ),
      alignment: Alignment.center,
      child: Icon(
        icon,
        size: size * 0.46,
        color: iconColor ?? vHueFor(icon) ?? (selected ? VColors.textPrimary : VColors.textSecondary),
      ),
    );
    final body = floating
        ? ClipOval(
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: VBlur.medium, sigmaY: VBlur.medium),
              child: core,
            ),
          )
        : core;
    return Semantics(
      button: true,
      label: tooltip,
      child: VPress(onTap: onTap, tooltip: tooltip, child: body),
    );
  }
}

enum VButtonVariant { primary, secondary, ghost, destructive }

/// Kit Button: height 48 (36 dense), capsule, label 12pt.
class VButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final VButtonVariant variant;
  final bool dense;
  final bool expand;

  const VButton({
    super.key,
    required this.label,
    this.icon,
    this.onTap,
    this.variant = VButtonVariant.secondary,
    this.dense = false,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg, Color border) = switch (variant) {
      VButtonVariant.primary => (VColors.accentBlue, Colors.white, Colors.transparent),
      VButtonVariant.destructive => (VColors.accentRed, Colors.white, Colors.transparent),
      VButtonVariant.secondary => (VColors.overlayLight, VColors.textPrimary, VColors.borderLight),
      VButtonVariant.ghost => (Colors.transparent, VColors.textPrimary, Colors.transparent),
    };
    final h = dense ? 36.0 : 48.0;
    return VPress(
      onTap: onTap,
      child: Container(
        height: h,
        width: expand ? double.infinity : null,
        padding: EdgeInsets.symmetric(horizontal: dense ? VSpace.md : VSpace.lg),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(color: border, width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null) ...[
              Icon(icon, size: dense ? 15 : 17, color: fg),
              const SizedBox(width: VSpace.xs - 2),
            ],
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VType.callout(color: fg, weight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Floating capsule ornament (dock, toolbars, transport, URL bar).
class VOrnament extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Axis axis;
  const VOrnament({super.key, required this.child, this.padding = const EdgeInsets.all(6), this.axis = Axis.horizontal});

  @override
  Widget build(BuildContext context) {
    return VGlass(
      material: VMaterial.elevated,
      radius: VRadius.full,
      padding: padding,
      child: child,
    );
  }
}

class VRailItem {
  final IconData icon;
  final String label;
  final String? iconKey;
  const VRailItem(this.icon, this.label, {this.iconKey});
}

/// Full-color OS-grade 3D App Icon (macOS Sequoia / iOS 18 / visionOS style) with multi-stop
/// vibrant gradients, specular inner rim, and layered white/translucent 3D iconography.
class VOsAppIcon extends StatelessWidget {
  final String? iconKey;
  final IconData? fallbackIcon;
  final double size;
  final bool selected;
  final bool dimmed;

  const VOsAppIcon({
    super.key,
    this.iconKey,
    this.fallbackIcon,
    this.size = 34,
    this.selected = false,
    this.dimmed = false,
  });

  static String? _assetFor(String? key, IconData? icon) {
    final k = (key ?? '').toLowerCase();
    if (k == 'smartgen' || k == 'cards' || k == 'boards' || k == 'generated') return 'assets/icons/apps/claude_app_smart_gen.png';
    if (k == 'discover' || k == 'downloaded') return 'assets/icons/apps/claude_app_discover.png';
    if (k == 'gallery' || k == 'free' || k == 'images') return 'assets/icons/apps/claude_app_theme_gallery.png';
    if (k == 'premium' || k == 'live' || k == 'videos') return 'assets/icons/apps/claude_app_premium_market.png';
    if (k == 'music' || k == 'purchased') return 'assets/icons/apps/claude_app_music.png';
    if (k == 'all' || k == 'files' || k == 'attachments' || k == 'uploaded') return 'assets/icons/apps/claude_app_files.png';
    if (k == 'artifacts' || k == 'documents') return 'assets/icons/apps/claude_app_documents.png';
    if (k == 'browser' || k == 'engine' || k == 'tabs') return 'assets/icons/apps/claude_app_browser.png';
    if (icon == Icons.workspace_premium_rounded) return 'assets/icons/apps/claude_app_premium_market.png';
    if (icon == Icons.collections_rounded) return 'assets/icons/apps/claude_app_theme_gallery.png';
    if (icon == Icons.music_note_rounded) return 'assets/icons/apps/claude_app_music.png';
    if (icon == Icons.folder_open_rounded) return 'assets/icons/apps/claude_app_files.png';
    if (icon == Icons.description_outlined) return 'assets/icons/apps/claude_app_documents.png';
    if (icon == Icons.explore_outlined) return 'assets/icons/apps/claude_app_discover.png';
    return null;
  }

  static (List<Color>, String) _specFor(String? key, IconData? icon) {
    final k = (key ?? '').toLowerCase();
    if (k == 'compose' || k == 'home' || icon == Icons.edit_note_rounded) {
      return (const [Color(0xFF38BDF8), Color(0xFF2563EB), Color(0xFF1D4ED8)], 'compose');
    }
    if (k == 'settings' || k == 'system' || icon == Icons.tune_rounded || icon == Icons.settings_suggest_outlined) {
      return (const [Color(0xFF94A3B8), Color(0xFF475569), Color(0xFF1E293B)], 'settings');
    }
    if (k == 'apps' || icon == Icons.apps_rounded) {
      return (const [Color(0xFFC084FC), Color(0xFF6366F1), Color(0xFF0EA5E9)], 'apps');
    }
    if (k == 'new' || icon == Icons.add_rounded) {
      return (const [Color(0xFF34D399), Color(0xFF10B981), Color(0xFF059669)], 'new');
    }
    if (k == 'history' || icon == Icons.history_rounded) {
      return (const [Color(0xFFFBBF24), Color(0xFFF59E0B), Color(0xFFD97706)], 'history');
    }
    if (k == 'search' || icon == Icons.search_rounded) {
      return (const [Color(0xFF60A5FA), Color(0xFF3B82F6), Color(0xFF4F46E5)], 'search');
    }
    if (k == 'canvas' || icon == Icons.crop_free_rounded) {
      return (const [Color(0xFF2DD4BF), Color(0xFF0D9488), Color(0xFF0F766E)], 'canvas');
    }
    if (k == 'genie' || k == 'outputs' || icon == Icons.assistant_rounded || icon == Icons.output_rounded) {
      return (const [Color(0xFFF472B6), Color(0xFFDB2777), Color(0xFF9333EA)], 'genie');
    }
    return (const [Color(0xFF60A5FA), Color(0xFF3B82F6), Color(0xFF1D4ED8)], 'compose');
  }

  @override
  Widget build(BuildContext context) {
    final asset = _assetFor(iconKey, fallbackIcon);
    final (colors, glyphKind) = _specFor(iconKey, fallbackIcon);
    final glowColor = colors[1];

    Widget iconSurface;
    if (asset != null) {
      iconSurface = ClipOval(
        child: Image.asset(
          asset,
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
        ),
      );
    } else {
      iconSurface = CustomPaint(
        size: Size.square(size),
        painter: _OsAppIconPainter(colors: colors, kind: glyphKind),
      );
    }

    return AnimatedOpacity(
      duration: VMotion.fast,
      opacity: dimmed ? 0.48 : 1.0,
      child: AnimatedContainer(
        duration: VMotion.fast,
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? Colors.white.withValues(alpha: 0.92) : Colors.white.withValues(alpha: 0.34),
            width: selected ? 1.4 : 0.7,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0x52000000),
              blurRadius: selected ? 12 : 7,
              offset: const Offset(0, 3),
            ),
            if (selected)
              BoxShadow(
                color: glowColor.withValues(alpha: 0.72),
                blurRadius: 16,
                spreadRadius: 1,
              ),
          ],
        ),
        child: iconSurface,
      ),
    );
  }
}

class _OsAppIconPainter extends CustomPainter {
  final List<Color> colors;
  final String kind;
  const _OsAppIconPainter({required this.colors, required this.kind});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final center = size.center(Offset.zero);
    final r = size.shortestSide / 2;

    // 1. Multi-stop OS disc gradient
    final bgPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
        stops: const [0.0, 0.52, 1.0],
      ).createShader(rect);
    canvas.drawCircle(center, r, bgPaint);

    // 2. Top-left optical specular gloss
    final glossPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.38, -0.45),
        radius: 0.85,
        colors: [
          Colors.white.withValues(alpha: 0.36),
          Colors.white.withValues(alpha: 0.0),
        ],
      ).createShader(rect);
    canvas.drawCircle(center, r, glossPaint);

    final backPlate = Paint()..color = Colors.white.withValues(alpha: 0.38);
    final frontWhite = Paint()..color = Colors.white;
    final shadowPaint = Paint()
      ..color = const Color(0x38000000)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.2);

    switch (kind) {
      case 'compose':
        // Layered iOS Messages / Compose 3D speech bubble + spark
        final backRRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: center + Offset(-r * 0.10, -r * 0.10), width: r * 0.90, height: r * 0.72),
          Radius.circular(r * 0.22),
        );
        canvas.drawRRect(backRRect, backPlate);
        final frontRect = Rect.fromCenter(center: center + Offset(r * 0.08, r * 0.08), width: r * 0.96, height: r * 0.76);
        final frontRRect = RRect.fromRectAndRadius(frontRect, Radius.circular(r * 0.24));
        canvas.drawRRect(frontRRect.shift(const Offset(0, 1.5)), shadowPaint);
        canvas.drawRRect(frontRRect, frontWhite);
        // Subtle message lines inside bubble
        final linePaint = Paint()
          ..color = colors[1].withValues(alpha: 0.82)
          ..strokeWidth = r * 0.10
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(
          Offset(frontRect.left + r * 0.20, frontRect.top + r * 0.26),
          Offset(frontRect.right - r * 0.20, frontRect.top + r * 0.26),
          linePaint,
        );
        canvas.drawLine(
          Offset(frontRect.left + r * 0.20, frontRect.top + r * 0.48),
          Offset(frontRect.right - r * 0.38, frontRect.top + r * 0.48),
          linePaint,
        );
      case 'settings':
        // macOS System Settings 3D layered sliders + metallic ring
        final cardRRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: center, width: r * 1.12, height: r * 1.02),
          Radius.circular(r * 0.24),
        );
        canvas.drawRRect(cardRRect, Paint()..color = Colors.white.withValues(alpha: 0.16));
        final trackPaint = Paint()
          ..color = Colors.white.withValues(alpha: 0.48)
          ..strokeWidth = r * 0.11
          ..strokeCap = StrokeCap.round;
        final activeTrack = Paint()
          ..color = const Color(0xFF38BDF8)
          ..strokeWidth = r * 0.11
          ..strokeCap = StrokeCap.round;
        final y1 = center.dy - r * 0.22;
        final y2 = center.dy + r * 0.22;
        final xL = center.dx - r * 0.36;
        final xR = center.dx + r * 0.36;
        canvas.drawLine(Offset(xL, y1), Offset(xR, y1), trackPaint);
        canvas.drawLine(Offset(xL, y1), Offset(center.dx + r * 0.12, y1), activeTrack);
        canvas.drawLine(Offset(xL, y2), Offset(xR, y2), trackPaint);
        canvas.drawLine(Offset(xL, y2), Offset(center.dx - r * 0.10, y2), Paint()
          ..color = const Color(0xFF34D399)
          ..strokeWidth = r * 0.11
          ..strokeCap = StrokeCap.round);
        canvas.drawCircle(Offset(center.dx + r * 0.12, y1 + 1), r * 0.17, shadowPaint);
        canvas.drawCircle(Offset(center.dx + r * 0.12, y1), r * 0.16, frontWhite);
        canvas.drawCircle(Offset(center.dx - r * 0.10, y2 + 1), r * 0.17, shadowPaint);
        canvas.drawCircle(Offset(center.dx - r * 0.10, y2), r * 0.16, frontWhite);
      case 'apps':
        // macOS Launchpad 2x2 multi-colored jewel tiles
        final tileColors = [
          const Color(0xFFFF6B8B),
          const Color(0xFF38BDF8),
          const Color(0xFFFBBF24),
          const Color(0xFF4ADE80),
        ];
        final tileS = r * 0.46;
        final gap = r * 0.12;
        int idx = 0;
        for (int row = 0; row < 2; row++) {
          for (int col = 0; col < 2; col++) {
            final dx = center.dx + (col == 0 ? -(tileS / 2 + gap / 2) : (tileS / 2 + gap / 2));
            final dy = center.dy + (row == 0 ? -(tileS / 2 + gap / 2) : (tileS / 2 + gap / 2));
            final tr = RRect.fromRectAndRadius(
              Rect.fromCenter(center: Offset(dx, dy), width: tileS, height: tileS),
              Radius.circular(r * 0.13),
            );
            canvas.drawRRect(tr.shift(const Offset(0, 1.2)), shadowPaint);
            canvas.drawRRect(tr, Paint()..color = Colors.white);
            canvas.drawRRect(
              tr.deflate(r * 0.05),
              Paint()..color = tileColors[idx++],
            );
          }
        }
      case 'new':
        // 3D Glass Plus Card
        final backCard = RRect.fromRectAndRadius(
          Rect.fromCenter(center: center + Offset(-r * 0.08, -r * 0.08), width: r * 0.92, height: r * 0.92),
          Radius.circular(r * 0.22),
        );
        canvas.drawRRect(backCard, backPlate);
        final plusPaint = Paint()
          ..color = Colors.white
          ..strokeWidth = r * 0.20
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(center.dx, center.dy - r * 0.36), Offset(center.dx, center.dy + r * 0.36), plusPaint);
        canvas.drawLine(Offset(center.dx - r * 0.36, center.dy), Offset(center.dx + r * 0.36, center.dy), plusPaint);
      case 'history':
        // Time Machine / Clock face in 3D white plate
        canvas.drawCircle(center + const Offset(0, 1.5), r * 0.56, shadowPaint);
        canvas.drawCircle(center, r * 0.56, frontWhite);
        final handPaint = Paint()
          ..color = colors[2]
          ..strokeWidth = r * 0.11
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(center, center + Offset(0, -r * 0.30), handPaint);
        canvas.drawLine(center, center + Offset(r * 0.24, r * 0.12), handPaint);
      case 'search':
        // Spotlight 3D Magnifying Glass
        final lensCenter = center + Offset(-r * 0.08, -r * 0.08);
        canvas.drawCircle(lensCenter, r * 0.34, backPlate);
        final ringPaint = Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = r * 0.16;
        canvas.drawCircle(lensCenter, r * 0.34, ringPaint);
        final handlePaint = Paint()
          ..color = Colors.white
          ..strokeWidth = r * 0.18
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(lensCenter + Offset(r * 0.24, r * 0.24), center + Offset(r * 0.42, r * 0.42), handlePaint);
      default:
        // Canvas / Genie 3D Star Sparkle
        final path = Path()
          ..moveTo(center.dx, center.dy - r * 0.52)
          ..quadraticBezierTo(center.dx, center.dy, center.dx + r * 0.52, center.dy)
          ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + r * 0.52)
          ..quadraticBezierTo(center.dx, center.dy, center.dx - r * 0.52, center.dy)
          ..quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - r * 0.52)
          ..close();
        canvas.drawPath(path.shift(const Offset(0, 1.5)), shadowPaint);
        canvas.drawPath(path, frontWhite);
    }
  }

  @override
  bool shouldRepaint(covariant _OsAppIconPainter old) =>
      old.kind != kind || old.colors != colors;
}

/// Bare sculpted spatial navigation glyph with zero circle, square, or tile
/// backdrop. Floats directly on the translucent outer glass dock/rail capsule
/// with crisp dual-tone optical lighting and active luminous specular rims.
class VSpatialNavGlyph extends StatelessWidget {
  final String? iconKey;
  final IconData fallbackIcon;
  final double size;
  final bool selected;
  final bool dimmed;

  const VSpatialNavGlyph({
    super.key,
    required this.iconKey,
    required this.fallbackIcon,
    this.size = 22,
    this.selected = false,
    this.dimmed = false,
  });

  String get _resolvedKey {
    if (iconKey != null && iconKey!.isNotEmpty) return iconKey!;
    if (fallbackIcon == Icons.add_rounded) return 'new';
    if (fallbackIcon == Icons.forum_outlined || fallbackIcon == Icons.history_rounded) return 'history';
    if (fallbackIcon == Icons.search_rounded) return 'search';
    if (fallbackIcon == Icons.tune_rounded) return 'settings';
    if (fallbackIcon == Icons.apps_rounded) return 'apps';
    return 'compose';
  }

  /// The platform's own glyph for this affordance. A gear is Settings and the app
  /// grid is Apps everywhere a user has ever used a phone or a laptop, so these are
  /// the real Material shapes rather than hand-drawn look-alikes.
  static IconData _osGlyph(String key, IconData fallback) => switch (key) {
        'settings' => Icons.settings_rounded,
        'apps' => Icons.apps_rounded,
        'compose' || 'home' => Icons.edit_note_rounded,
        _ => fallback,
      };

  @override
  Widget build(BuildContext context) {
    final glyph = _osGlyph(_resolvedKey, fallbackIcon);
    final color = dimmed
        ? Colors.white.withValues(alpha: 0.34)
        : selected
            ? Colors.white
            : Colors.white.withValues(alpha: 0.80);
    return AnimatedScale(
      scale: selected ? 1.06 : 1.0,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      child: Semantics(
        image: true,
        child: Icon(
          glyph,
          size: size,
          color: color,
          weight: selected ? 700 : 550,
          grade: selected ? 40 : 0,
        ),
      ),
    );
  }
}

/// Side navigation rail: visionOS glass capsule floating beside the main spatial window.
/// Unified with PermanentNavBar on VMaterial.elevated + bare sculpted VSpatialNavGlyph icons.
class VOrnamentRail extends StatelessWidget {
  final List<VRailItem> items;
  final int active;
  final ValueChanged<int> onSelect;
  final double size;
  final Set<int> dim;
  const VOrnamentRail({
    super.key,
    required this.items,
    required this.active,
    required this.onSelect,
    this.size = 38,
    this.dim = const {},
  });

  String _shortLabel(String s) {
    final low = s.toLowerCase();
    if (low.startsWith('new ')) return 'New';
    if (low.contains('live')) return 'Live';
    if (low.contains('free')) return 'Free';
    if (low.contains('music') || low.contains('sound')) return 'Music';
    if (low.contains('all ')) return 'All';
    if (low.contains('market')) return 'Market';
    final parts = s.trim().split(RegExp(r'\s+'));
    if (parts.length == 1) return s;
    if (low.startsWith('my ')) return parts.last;
    return parts.first;
  }

  @override
  Widget build(BuildContext context) {
    final compact = size <= 38;
    final btnSize = compact ? 32.0 : 40.0;
    final activeHue = (active >= 0 && active < items.length)
        ? (vHueFor(items[active].icon) ?? VColors.accentBlue)
        : null;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(VRadius.full),
        boxShadow: activeHue != null ? VShadow.emissive(activeHue, intensity: 0.52, radius: 22) : null,
      ),
      child: VGlass(
        material: VMaterial.elevated,
        radius: VRadius.full,
        padding: EdgeInsets.symmetric(horizontal: compact ? 5 : 8, vertical: compact ? 8 : 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (int i = 0; i < items.length; i++) ...[
              if (i > 0) SizedBox(height: compact ? 7 : 10),
              Semantics(
                button: true,
                label: items[i].label,
                child: VPress(
                  tooltip: items[i].label,
                  onTap: dim.contains(i) ? null : () => onSelect(i),
                  child: SizedBox(
                    width: compact ? 52 : 58,
                    child: Builder(builder: (context) {
                      final isSel = i == active;
                      return Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox.square(
                            dimension: btnSize * 0.78,
                            child: Center(
                              child: VSpatialNavGlyph(
                                iconKey: items[i].iconKey,
                                fallbackIcon: items[i].icon,
                                size: compact ? 20.0 : 22.0,
                                selected: isSel,
                                dimmed: dim.contains(i),
                              ),
                            ),
                          ),
                          const SizedBox(height: 3),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              _shortLabel(items[i].label),
                              maxLines: 1,
                              textAlign: TextAlign.center,
                              style: VType.caption(
                                color: dim.contains(i)
                                    ? const Color(0x59FFFFFF)
                                    : (isSel ? VColors.textPrimary : VColors.textSecondary),
                                weight: isSel ? FontWeight.w600 : FontWeight.w500,
                              ).copyWith(fontSize: compact ? 8.5 : 9.5, letterSpacing: compact ? -0.1 : 0),
                            ),
                          ),
                        ],
                      );
                    }),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One conversation in a history list: its title on one line and when it was.
class VHistoryRow extends StatelessWidget {
  final String title;
  final String? time;
  final VoidCallback? onTap;
  const VHistoryRow({super.key, required this.title, this.time, this.onTap});

  @override
  Widget build(BuildContext context) {
    return VPress(
      onTap: onTap,
      child: Container(
        color: Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: VType.callout(weight: FontWeight.w500).copyWith(fontSize: 11.0),
              ),
            ),
            if (time != null) ...[
              const SizedBox(width: 8),
              Text(time!, style: VType.caption(color: VColors.textTertiary)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Segmented capsule (CupertinoSlidingSegmentedControl / spatial segmented track).
class VSegmented extends StatelessWidget {
  final List<String> labels;
  final int active;
  final ValueChanged<int> onSelect;
  final bool ornament; // true: floating glass capsule; false: recessed in-window track
  const VSegmented({
    super.key,
    required this.labels,
    required this.active,
    required this.onSelect,
    this.ornament = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!ornament && labels.length >= 2 && labels.length <= 5) {
      final safeActive = active.clamp(0, labels.length - 1);
      return SizedBox(
        width: double.infinity,
        child: CupertinoSlidingSegmentedControl<int>(
          groupValue: safeActive,
          backgroundColor: VColors.fillRecessed,
          thumbColor: const Color(0x47FFFFFF),
          padding: const EdgeInsets.all(3),
          onValueChanged: (v) {
            if (v != null) onSelect(v);
          },
          children: {
            for (int i = 0; i < labels.length; i++)
              i: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  labels[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: VType.callout(
                    color: i == safeActive ? VColors.textPrimary : VColors.textSecondary,
                    weight: i == safeActive ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
          },
        ),
      );
    }

    final row = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      physics: const BouncingScrollPhysics(),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < labels.length; i++)
            VPress(
              onTap: () => onSelect(i),
              child: AnimatedContainer(
                duration: VMotion.fast,
                height: 32,
                padding: const EdgeInsets.symmetric(horizontal: VSpace.sm),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: i == active ? VColors.fillActive : Colors.transparent,
                  borderRadius: BorderRadius.circular(VRadius.full),
                ),
                child: Text(
                  labels[i],
                  style: VType.callout(
                    color: i == active ? VColors.textPrimary : VColors.textSecondary,
                    weight: i == active ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    if (ornament) return VOrnament(padding: const EdgeInsets.all(VSpace.xxs), child: row);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: VColors.fillRecessed, borderRadius: BorderRadius.circular(VRadius.full)),
      child: row,
    );
  }
}

/// Filter chip (capsule).
class VChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color? dot;
  const VChip({super.key, required this.label, this.selected = false, this.onTap, this.dot});

  @override
  Widget build(BuildContext context) {
    return VPress(
      onTap: onTap,
      child: AnimatedContainer(
        duration: VMotion.fast,
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: VSpace.sm),
        decoration: BoxDecoration(
          color: selected ? VColors.fillActive : VColors.fillCell,
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(color: selected ? VColors.borderHeavy : VColors.borderLight, width: 0.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (dot != null) ...[
              Container(width: 7, height: 7, decoration: BoxDecoration(shape: BoxShape.circle, color: dot)),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: VType.callout(
                color: selected ? VColors.textPrimary : VColors.textSecondary,
                weight: selected ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Recessed capsule search field using CupertinoSearchTextField styling.
class VSearchField extends StatelessWidget {
  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final double height;
  const VSearchField({super.key, this.controller, required this.hint, this.onChanged, this.height = 36});

  @override
  Widget build(BuildContext context) {
    return VRecessed(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: VSpace.xs),
      child: Center(
        child: CupertinoSearchTextField(
          controller: controller,
          onChanged: onChanged,
          placeholder: hint,
          backgroundColor: Colors.transparent,
          itemColor: VColors.textTertiary,
          itemSize: 16,
          prefixIcon: const Icon(Icons.search_rounded, size: 16, color: VColors.textTertiary),
          suffixIcon: const Icon(Icons.cancel_rounded, size: 16, color: VColors.textTertiary),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          style: VType.callout(weight: FontWeight.w400),
          placeholderStyle: VType.callout(color: VColors.textTertiary, weight: FontWeight.w400),
        ),
      ),
    );
  }
}

/// Grouped list container (account/settings rows).
class VListGroup extends StatelessWidget {
  final List<Widget> children;
  const VListGroup({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: VColors.fillCell, borderRadius: BorderRadius.circular(VRadius.md)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (int i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 0.5, thickness: 0.5, indent: VSpace.md, color: VColors.borderLight),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// List row: leading, title, subtitle, trailing / chevron.
class VListRow extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final String? trailingText;
  final bool chevron;
  final bool selected;
  final VoidCallback? onTap;
  final int subtitleLines;
  final int titleLines;

  const VListRow({
    this.titleLines = 1,
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.trailingText,
    this.chevron = false,
    this.selected = false,
    this.onTap,
    this.subtitleLines = 1,
  });

  @override
  Widget build(BuildContext context) {
    final body = Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: const EdgeInsets.symmetric(horizontal: VSpace.md, vertical: 10),
      decoration: BoxDecoration(
        color: selected ? VColors.overlayLight : Colors.transparent,
        borderRadius: BorderRadius.circular(selected ? VRadius.md : 0),
      ),
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: VSpace.sm)],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: titleLines,
                  overflow: TextOverflow.ellipsis,
                  style: VType.body(weight: FontWeight.w500).copyWith(height: VType.normal),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(subtitle!, maxLines: subtitleLines, overflow: TextOverflow.ellipsis, style: VType.footnote()),
                ],
              ],
            ),
          ),
          if (trailingText != null) ...[
            const SizedBox(width: VSpace.xs),
            Text(trailingText!, style: VType.footnote(color: VColors.textTertiary)),
          ],
          if (trailing != null) ...[const SizedBox(width: VSpace.xs), trailing!],
          if (chevron) ...[
            const SizedBox(width: VSpace.xxs),
            const Icon(Icons.chevron_right_rounded, size: 18, color: VColors.textTertiary),
          ],
        ],
      ),
    );
    return onTap == null ? body : VPress(onTap: onTap, child: body);
  }
}

/// Sidebar menu item: icon in a circle + label; selected = lighter capsule.
class VSidebarItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? trailing;
  const VSidebarItem({super.key, required this.icon, required this.label, this.selected = false, this.onTap, this.trailing});

  @override
  Widget build(BuildContext context) {
    return VPress(
      onTap: onTap,
      child: AnimatedContainer(
        duration: VMotion.fast,
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: VSpace.xs),
        decoration: BoxDecoration(
          color: selected ? VColors.overlayLight : Colors.transparent,
          borderRadius: BorderRadius.circular(VRadius.full),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(shape: BoxShape.circle, color: selected ? VColors.fillActive : VColors.fillCell),
              child: Icon(icon, size: 15, color: selected ? VColors.textPrimary : VColors.textSecondary),
            ),
            const SizedBox(width: VSpace.sm),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: VType.callout(
                  color: selected ? VColors.textPrimary : VColors.textSecondary,
                  weight: selected ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

/// Circle avatar with initials in the model's provider colour.
class VAvatar extends StatelessWidget {
  final String label;
  final Color color;
  final double size;
  const VAvatar({super.key, required this.label, required this.color, this.size = 32});

  @override
  Widget build(BuildContext context) {
    final initials = label.trim().isEmpty
        ? '?'
        : label.trim().split(RegExp(r'\s+')).take(2).map((w) => w.characters.first.toUpperCase()).join();
    final onColor = (color.a >= 0.5 && color.computeLuminance() > 0.45) ? const Color(0xFF14141E) : Colors.white;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      alignment: Alignment.center,
      child: Text(initials, style: VType.caption(color: onColor, weight: FontWeight.w700).copyWith(fontSize: size * 0.36)),
    );
  }
}

/// Media tile: rounded image, title and subtitle beneath (album grid).
class VTile extends StatelessWidget {
  final Widget media;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final double aspect;
  final bool selected;
  const VTile({super.key, required this.media, required this.title, this.subtitle, this.onTap, this.aspect = 1, this.selected = false});

  @override
  Widget build(BuildContext context) {
    return VPress(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: selected ? VColors.overlayLight : Colors.transparent,
          borderRadius: BorderRadius.circular(VRadius.md + 4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: aspect,
              child: ClipRRect(borderRadius: BorderRadius.circular(VRadius.md), child: media),
            ),
            const SizedBox(height: 6),
            Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.callout(weight: FontWeight.w600)),
            if (subtitle != null) Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis, style: VType.caption()),
          ],
        ),
      ),
    );
  }
}

/// Kit toggle using CupertinoSwitch styled for spatial glass.
class VToggle extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;
  const VToggle({super.key, required this.value, this.onChanged});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 26,
      child: FittedBox(
        fit: BoxFit.contain,
        child: CupertinoSwitch(
          value: value,
          activeTrackColor: VColors.accentBlue,
          inactiveTrackColor: VColors.overlayDark,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// A bounded glass window with a visionOS header: leading circle, title, trailing circles.
class VWindow extends StatelessWidget {
  final String? title;
  final bool largeTitle;
  final Widget? leading;
  final List<Widget> actions;
  final Widget child;
  final double maxWidth;
  final double? maxHeight;
  final EdgeInsetsGeometry contentPadding;
  final VMaterial material;
  final bool centerTitle;

  const VWindow({
    super.key,
    this.title,
    this.largeTitle = false,
    this.leading,
    this.actions = const [],
    required this.child,
    this.maxWidth = 420,
    this.maxHeight,
    this.contentPadding = const EdgeInsets.fromLTRB(VSpace.md, 0, VSpace.md, VSpace.md),
    this.material = VMaterial.modal,
    this.centerTitle = false,
  });

  @override
  Widget build(BuildContext context) {
    final header = (title != null || leading != null || actions.isNotEmpty)
        ? Padding(
            padding: const EdgeInsets.fromLTRB(VSpace.sm, VSpace.sm, VSpace.sm, VSpace.xs),
            child: SizedBox(
              height: 40,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (title != null)
                    Positioned.fill(
                      left: centerTitle ? 48 : (leading != null ? 48 : VSpace.xxs),
                      right: centerTitle ? 48 : (actions.length * 42.0),
                      child: Align(
                        alignment: centerTitle ? Alignment.center : Alignment.centerLeft,
                        child: Text(
                          title!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: largeTitle ? VType.title() : VType.headline(),
                        ),
                      ),
                    ),
                  if (leading != null) Align(alignment: Alignment.centerLeft, child: leading!),
                  if (actions.isNotEmpty)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (int i = 0; i < actions.length; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            actions[i],
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          )
        : const SizedBox(height: VSpace.md);

    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight ?? double.infinity),
      child: VGlass(
        material: material,
        radius: VRadius.xl,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Flexible(child: Padding(padding: contentPadding, child: child)),
          ],
        ),
      ),
    );
  }
}

/// Alert (Prime Video visionOS): icon, title, message, stacked actions.
class VAlertAction {
  final String label;
  final VoidCallback onTap;
  final bool destructive;
  final bool emphasized;
  const VAlertAction(this.label, this.onTap, {this.destructive = false, this.emphasized = false});
}

class VAlert extends StatelessWidget {
  final Widget? icon;
  final String title;
  final String? message;
  final List<VAlertAction> actions;
  const VAlert({super.key, this.icon, required this.title, this.message, required this.actions});

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: VGlass(
        material: VMaterial.modal,
        radius: VRadius.card,
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (icon != null) ...[Center(child: SizedBox(width: 52, height: 52, child: icon!)), const SizedBox(height: 8)],
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(title, textAlign: TextAlign.center, style: VType.title2(color: const Color(0xF5FFFFFF))),
                  if (message != null) ...[
                    const SizedBox(height: 2),
                    Text(message!, textAlign: TextAlign.center, style: VType.body(color: VColors.textSecondary)),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 8),
            Container(height: 1, color: const Color(0x1FFFFFFF)),
            const SizedBox(height: 12),
            for (int i = 0; i < actions.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              VPress(
                onTap: actions[i].onTap,
                child: Container(
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: actions[i].emphasized ? VColors.fillCell : Colors.transparent,
                    borderRadius: BorderRadius.circular(VRadius.row),
                  ),
                  child: Text(
                    actions[i].label,
                    style: VType.headline(color: actions[i].destructive ? VColors.accentRed : const Color(0xF5FFFFFF)),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Section title (window content headings).
class VSectionTitle extends StatelessWidget {
  final String text;
  final Widget? trailing;
  final bool large;
  const VSectionTitle(this.text, {super.key, this.trailing, this.large = false});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: large ? VType.title() : VType.title2())),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Scroll view whose content dissolves at its edges.
class VFadeScroll extends StatelessWidget {
  final Widget child;
  final double fade;
  final EdgeInsetsGeometry padding;
  final Axis axis;
  final FadeFocus focus;
  const VFadeScroll({
    super.key,
    required this.child,
    this.fade = 14,
    this.padding = EdgeInsets.zero,
    this.axis = Axis.vertical,
    this.focus = FadeFocus.top,
  });

  @override
  Widget build(BuildContext context) {
    final scroll = SingleChildScrollView(
      scrollDirection: axis,
      physics: const BouncingScrollPhysics(),
      padding: padding,
      child: child,
    );
    return EdgeFade(fadeHeight: fade, axis: axis, focus: focus, child: scroll);
  }
}

/// Summary text helper for 2-line ticker summaries (standardized 11pt body/summary text, up to 2 lines).
class VOneLine extends StatelessWidget {
  final String text;
  final TextStyle? style;
  const VOneLine({super.key, required this.text, this.style});

  static TextStyle get rowStyle => VType.summary(weight: FontWeight.w400);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Text(
        text,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: style ?? rowStyle,
      ),
    );
  }
}

/// One line of a press menu.
class VMenuItem {
  final IconData? icon;
  final String label;
  final VoidCallback onTap;
  final bool checked;
  final bool apart;
  const VMenuItem(this.icon, this.label, this.onTap, {this.checked = false, this.apart = false});
}

enum VMenuAlign { start, center, end }

class _VMenuLayout extends SingleChildLayoutDelegate {
  final Offset at;
  final VMenuAlign align;
  _VMenuLayout(this.at, this.align);

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(maxWidth: math.max(0, constraints.maxWidth - 16), maxHeight: math.max(0, constraints.maxHeight - 16));

  @override
  Offset getPositionForChild(Size size, Size child) {
    final x = switch (align) {
      VMenuAlign.start => at.dx,
      VMenuAlign.center => at.dx - child.width / 2,
      VMenuAlign.end => at.dx - child.width,
    };
    final left = x.clamp(8.0, math.max(8.0, size.width - child.width - 8));
    final below = at.dy + 8 + child.height <= size.height - 8;
    final top = below ? at.dy + 8 : (at.dy - child.height - 8).clamp(8.0, math.max(8.0, size.height - child.height - 8));
    return Offset(left.toDouble(), top.toDouble());
  }

  @override
  bool shouldRelayout(covariant _VMenuLayout old) => old.at != at || old.align != align;
}

/// A press menu: a small glass list that opens where it was asked for and closes on a choice or a tap elsewhere.
Future<void> showVMenu(BuildContext context, Offset at, List<VMenuItem> items, {VMenuAlign align = VMenuAlign.center}) {
  final ticks = items.any((it) => it.checked);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close',
    barrierColor: Colors.transparent,
    transitionDuration: VMotion.fast,
    pageBuilder: (ctx, _, __) => CustomSingleChildLayout(
      delegate: _VMenuLayout(at, align),
      child: Material(
        type: MaterialType.transparency,
        child: VGlass(
          material: VMaterial.modal,
          radius: VRadius.row,
          padding: const EdgeInsets.all(6),
          child: IntrinsicWidth(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final it in items) ...[
                  if (it.apart) const SizedBox(height: 8),
                  VPress(
                    onTap: () {
                      Navigator.of(ctx).pop();
                      it.onTap();
                    },
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      decoration: BoxDecoration(
                        color: it.checked ? const Color(0x1FFFFFFF) : Colors.transparent,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Row(
                        children: [
                          if (it.icon != null) ...[
                            Icon(it.icon, size: 16, color: vHueFor(it.icon!) ?? VColors.textSecondary),
                            const SizedBox(width: 10),
                          ],
                          Text(it.label, maxLines: 1, softWrap: false, style: VType.callout(weight: FontWeight.w500)),
                          if (ticks) ...[
                            const Spacer(),
                            SizedBox(
                              width: 26,
                              child: it.checked
                                  ? const Align(
                                      alignment: Alignment.centerRight,
                                      child: Icon(Icons.check_rounded, size: 16, color: VColors.textPrimary),
                                    )
                                  : null,
                            ),
                          ],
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
    transitionBuilder: (ctx, a, _, child) => FadeTransition(
      opacity: a,
      child: ScaleTransition(
        scale: Tween(begin: 0.96, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
        child: child,
      ),
    ),
  );
}
