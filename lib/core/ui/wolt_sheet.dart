import 'package:material_ui/material_ui.dart';
import 'package:wolt_modal_sheet/wolt_modal_sheet.dart';

import '../vision/vision_kit.dart';

/// Width at which a sheet becomes a centred dialog instead of a bottom sheet.
const double _kDialogBreakpoint = 700;

/// Clear margin kept between the sheet and every edge of the environment.
const double _kSheetMargin = VSpace.xl;

/// Widest the sheet is allowed to be.
const double _kSheetMaxWidth = 520;

/// Tallest the sheet is allowed to be.
const double _kSheetMaxHeight = 560;

/// Height of the sticky action bar: 10 top + 40 button + 14 bottom.
const double _kActionBarHeight = 64;

/// Room the action bar takes inside the glass surface.
const double _kActionBarSpace = _kActionBarHeight - VSpace.lg;

/// The shape every sheet page is cut to.
final ShapeBorder _sheetShape = RoundedRectangleBorder(
  borderRadius: BorderRadius.circular(VRadius.lg),
);

/// One page of a sheet flow.
typedef WoltSheetPage = SliverWoltModalSheetPage;

/// Presents a bounded, app-styled multi-page modal sheet over the environment.
///
/// The sheet keeps a clear margin on every side, so the wallpaper stays visible
/// around it. On narrow screens it behaves as a bottom sheet and on wide screens
/// as a centred dialog; the switch is made by the package's own modal type
/// builder rather than by a hand-rolled media query. Every page shares one
/// fixed envelope, so the sheet never resizes between the steps of a flow.
Future<T?> showWoltSheet<T>({
  required BuildContext context,
  required WoltModalSheetPageListBuilder pageListBuilder,
  ValueNotifier<int>? pageIndexNotifier,
  bool barrierDismissible = true,
}) {
  final appTheme = Theme.of(context);
  final reduceMotion = MediaQuery.disableAnimationsOf(context);
  final sheetTheme = _sheetTheme(reduceMotion: reduceMotion);
  final extensions = Map.of(appTheme.extensions);
  extensions[sheetTheme.type] = sheetTheme;

  return WoltModalSheet.show<T>(
    context: context,
    pageListBuilder: pageListBuilder,
    pageIndexNotifier: pageIndexNotifier,
    useRootNavigator: true,
    useSafeArea: true,
    barrierDismissible: barrierDismissible,
    enableDrag: true,
    showDragHandle: false,
    modalBarrierColor: VOverlay.scrim,
    modalTypeBuilder: (ctx) =>
        _boundedModalType(ctx, reduceMotion: reduceMotion),
    modalDecorator: (child) => Theme(
      data: appTheme.copyWith(extensions: extensions.values),
      child: child,
    ),
  );
}

/// Pushes the next page of a sheet flow.
void pushWoltSheetPage(BuildContext context, SliverWoltModalSheetPage page) {
  WoltModalSheet.of(context).pushPage(page);
}

/// Returns to the previous page of a sheet flow.
void popWoltSheetPage(BuildContext context) {
  WoltModalSheet.of(context).popPage();
}

/// Builds one bounded, app-styled page of a sheet flow.
///
/// Every page uses the same envelope - one glass surface, one header row and
/// an optional sticky action bar - so the sheet keeps the same size on every
/// step of the flow and never jumps between pages.
SliverWoltModalSheetPage buildWoltSheetPage({
  required String title,
  required Widget body,
  Widget? leading,
  Widget? trailing,
  Widget? action,
  String? id,
}) {
  return SliverWoltModalSheetPage(
    id: id,
    forceMaxHeight: true,
    hasTopBarLayer: false,
    backgroundColor: Colors.transparent,
    hasSabGradient: false,
    enableDrag: true,
    mainContentSliversBuilder: (_) => [
      SliverFillRemaining(
        hasScrollBody: false,
        child: _WoltSheetSurface(
          title: title,
          leading: leading,
          trailing: trailing,
          body: body,
          hasAction: action != null,
        ),
      ),
    ],
    stickyActionBar:
        action == null ? null : _WoltSheetActionBar(child: action),
  );
}

/// The main action of a sheet page: a full-width capsule in the sticky bar.
class WoltSheetAction extends StatelessWidget {
  final String label;
  final void Function(BuildContext context) onTap;
  final bool emphasised;

  const WoltSheetAction({
    super.key,
    required this.label,
    required this.onTap,
    this.emphasised = true,
  });

  @override
  Widget build(BuildContext context) {
    return VPress(
      onTap: () => onTap(context),
      child: Container(
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: emphasised ? VColors.accentBlue : VColors.fillActive,
          borderRadius: BorderRadius.circular(VRadius.full),
          border: Border.all(
            color: emphasised ? VColors.accentBlue : VColors.borderHeavy,
            width: 0.6,
          ),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: VType.callout(color: Colors.white, weight: FontWeight.w600),
        ),
      ),
    );
  }
}

/// Picks the modal type for the current viewport.
///
/// The width is read once, by the package's own modal type builder, so the
/// sheet is a bottom sheet on narrow screens and a dialog on wide ones.
WoltModalType _boundedModalType(
  BuildContext context, {
  required bool reduceMotion,
}) {
  final width = MediaQuery.sizeOf(context).width;
  if (width < _kDialogBreakpoint) {
    return _BoundedBottomSheetType(reduceMotion: reduceMotion);
  }
  return _BoundedDialogType(reduceMotion: reduceMotion);
}

/// Bottom sheet that keeps a clear margin on every side of the environment.
class _BoundedBottomSheetType extends WoltBottomSheetType {
  _BoundedBottomSheetType({required bool reduceMotion})
      : super(
          shapeBorder: _sheetShape,
          showDragHandle: false,
          transitionDuration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 320),
          reverseTransitionDuration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 240),
        );

  @override
  BoxConstraints layoutModal(Size availableSize) {
    final width = _sheetWidth(availableSize.width);
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      minHeight: 0,
      maxHeight: _sheetHeight(availableSize.height),
    );
  }

  @override
  Offset positionModal(Size availableSize, Size modalContentSize, _) {
    final x = (availableSize.width - modalContentSize.width) / 2;
    final y = availableSize.height - modalContentSize.height - _kSheetMargin;
    return Offset(x, y < 0 ? 0 : y);
  }
}

/// Centred dialog that keeps a clear margin on every side of the environment.
class _BoundedDialogType extends WoltDialogType {
  _BoundedDialogType({required bool reduceMotion})
      : super(
          shapeBorder: _sheetShape,
          transitionDuration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 300),
          reverseTransitionDuration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 240),
        );

  @override
  BoxConstraints layoutModal(Size availableSize) {
    final width = _sheetWidth(availableSize.width);
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      minHeight: 0,
      maxHeight: _sheetHeight(availableSize.height),
    );
  }

  @override
  Offset positionModal(Size availableSize, Size modalContentSize, _) {
    return Offset(
      (availableSize.width - modalContentSize.width) / 2,
      (availableSize.height - modalContentSize.height) / 2,
    );
  }
}

double _sheetWidth(double availableWidth) {
  final width = availableWidth - _kSheetMargin * 2;
  return width.clamp(0.0, _kSheetMaxWidth).toDouble();
}

double _sheetHeight(double availableHeight) {
  final height = availableHeight - _kSheetMargin * 2;
  return height.clamp(0.0, _kSheetMaxHeight).toDouble();
}

/// The sheet's own theme, applied over the app theme for the sheet only.
WoltModalSheetThemeData _sheetTheme({required bool reduceMotion}) {
  return WoltModalSheetThemeData(
    backgroundColor: Colors.transparent,
    surfaceTintColor: Colors.transparent,
    modalElevation: 10,
    shadowColor: const Color(0x4D000000),
    clipBehavior: Clip.antiAlias,
    hasTopBarLayer: false,
    navBarHeight: 44,
    showDragHandle: false,
    enableDrag: true,
    hasSabGradient: false,
    sabGradientColor: Colors.transparent,
    mainContentScrollPhysics: const ClampingScrollPhysics(),
    useSafeArea: true,
    resizeToAvoidBottomInset: false,
    topBarShadowColor: Colors.transparent,
    topBarElevation: 0,
    animationStyle: WoltModalSheetAnimationStyle(
      paginationAnimationStyle: WoltModalSheetPaginationAnimationStyle(
        paginationDuration: reduceMotion
            ? Duration.zero
            : const Duration(milliseconds: 320),
      ),
    ),
  );
}

/// The glass surface that holds the content of a sheet page.
class _WoltSheetSurface extends StatelessWidget {
  final String title;
  final Widget body;
  final bool hasAction;
  final Widget? leading;
  final Widget? trailing;

  const _WoltSheetSurface({
    required this.title,
    required this.body,
    required this.hasAction,
    this.leading,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return VGlass(
      material: VMaterial.modal,
      radius: VRadius.lg,
      shadow: false,
      padding: const EdgeInsets.fromLTRB(VSpace.xl, VSpace.lg, VSpace.xl, VSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _WoltSheetHeader(title: title, leading: leading, trailing: trailing),
          const SizedBox(height: VSpace.md),
          Expanded(child: body),
          if (hasAction) const SizedBox(height: _kActionBarSpace),
        ],
      ),
    );
  }
}

/// The title row of a sheet page.
class _WoltSheetHeader extends StatelessWidget {
  final String title;
  final Widget? leading;
  final Widget? trailing;

  const _WoltSheetHeader({
    required this.title,
    this.leading,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 30,
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: VSpace.xs)],
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: VType.title2(),
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// The row that holds the sticky action of a sheet page.
class _WoltSheetActionBar extends StatelessWidget {
  final Widget child;

  const _WoltSheetActionBar({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(VSpace.xl, VSpace.sm, VSpace.xl, VSpace.md),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: VColors.borderSubtle, width: 0.6)),
      ),
      child: child,
    );
  }
}
