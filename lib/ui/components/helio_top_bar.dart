import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';

/// App bar with a centred title or widget. [showBack] pops the current route;
/// pass [leading] instead for any other left-hand action.
class HelioTopBar extends StatelessWidget implements PreferredSizeWidget {
  final bool showBack;
  final String? title;
  final Widget? center;
  final Widget? leading;
  final bool safeTop;
  final List<Widget> actions;

  const HelioTopBar({
    super.key,
    this.showBack = false,
    this.title,
    this.center,
    this.leading,
    this.safeTop = true,
    this.actions = const [],
  });

  static Size sizeFor({required bool safeTop}) =>
      Size.fromHeight(safeTop ? 84 : 60);

  @override
  Size get preferredSize => sizeFor(safeTop: safeTop);

  @override
  Widget build(BuildContext context) {
    final bar = SizedBox(
      height: 60,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: HelioSpacing.lg),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Center(child: _center()),
            Positioned(
              left: showBack ? -10 : 0,
              child: SizedBox(width: 160, child: _leading(context)),
            ),
            Positioned(
              right: showBack ? -5 : 0,
              child: Row(mainAxisSize: MainAxisSize.min, children: actions),
            ),
          ],
        ),
      ),
    );
    return safeTop ? SafeArea(bottom: false, child: bar) : bar;
  }

  Widget _leading(BuildContext context) {
    if (showBack) {
      return Align(
        alignment: Alignment.centerLeft,
        child: IconButton(
          padding: EdgeInsets.zero,
          icon: const Icon(Icons.chevron_left, size: 48),
          onPressed: () => context.pop(),
        ),
      );
    }
    return leading ?? const SizedBox.shrink();
  }

  Widget _center() {
    if (center != null) return center!;
    if (title != null && title!.isNotEmpty) {
      return Text(
        title!.toUpperCase(),
        style: HelioTypography.sectionTitle.copyWith(
          color: HelioColors.textPrimary,
          fontSize: 16,
          fontWeight: FontWeight.w800,
          letterSpacing: 0,
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Image.asset('assets/images/logo.png', height: 22, width: 22),
        ),
        const SizedBox(width: HelioSpacing.xs),
        Text(
          'HELIOLYTICS',
          style: HelioTypography.sectionTitle.copyWith(
            color: HelioColors.textPrimary,
            letterSpacing: 0,
            fontWeight: FontWeight.w800,
            fontSize: 15,
          ),
        ),
      ],
    );
  }
}
