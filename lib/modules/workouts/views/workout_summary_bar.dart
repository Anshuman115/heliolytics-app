// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/sport_display.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_copy.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_copy.dart';

/// The page's top row: back, the workout title, the edit entry and More.
class WorkoutSummaryBar extends StatelessWidget {
  const WorkoutSummaryBar({
    super.key,
    required this.title,
    required this.onBack,
    this.showEdit = false,
    this.onEdit,
    this.deleteLabel,
    this.onDelete,
  });

  final String title;
  final VoidCallback onBack;

  /// OpenPencil draws the pencil on the mind and no-heart-rate frames.
  final bool showEdit;

  /// Opens Edit workout for this workout.
  final VoidCallback? onEdit;

  /// The one entry of the More menu; null draws no More button.
  final String? deleteLabel;

  /// Runs when the menu's entry is picked; null disables the More button.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return TdBackBar(
      title: title,
      onBack: onBack,
      actions: [
        if (showEdit)
          TdIconButton(
            icon: TdIcons.pencil,
            iconSize: 17,
            label: WorkoutSummaryCopy.editWorkout,
            onPressed: onEdit,
          ),
        if (deleteLabel != null)
          _MoreButton(deleteLabel: deleteLabel!, onDelete: onDelete),
      ],
    );
  }
}

/// The More button and the menu under it.
class _MoreButton extends StatelessWidget {
  const _MoreButton({required this.deleteLabel, required this.onDelete});

  final String deleteLabel;
  final VoidCallback? onDelete;

  static const double _menuWidth = 236;
  static const double _itemHeight = 56;

  @override
  Widget build(BuildContext context) => TdIconButton(
    icon: TdIcons.ellipsis,
    label: WorkoutSummaryCopy.more,
    onPressed: onDelete == null ? null : () => unawaited(_open(context)),
  );

  Future<void> _open(BuildContext context) async {
    final colors = context.td;
    final button = context.findRenderObject()! as RenderBox;
    final page =
        Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
    final anchor = button.localToGlobal(Offset.zero, ancestor: page) &
        button.size;
    final picked = await showMenu<bool>(
      context: context,
      position: RelativeRect.fromLTRB(
        anchor.left,
        anchor.bottom + TdSize.sp8,
        page.size.width - anchor.right,
        0,
      ),
      semanticLabel: WorkoutSummaryCopy.more,
      color: colors.card,
      surfaceTintColor: Colors.transparent,
      elevation: TdSize.sp12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(TdSize.r22),
        side: BorderSide(color: colors.line),
      ),
      clipBehavior: Clip.antiAlias,
      menuPadding: EdgeInsets.zero,
      constraints: BoxConstraints(
        minWidth: _menuWidth,
        maxWidth: page.size.width - TdSize.sp16 * 2,
      ),
      popUpAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      items: [
        PopupMenuItem(
          value: true,
          height: _itemHeight,
          padding: const EdgeInsets.symmetric(
            horizontal: TdSize.sp18,
            vertical: TdSize.sp12,
          ),
          child: Row(
            spacing: TdSize.sp12,
            children: [
              Icon(TdIcons.trash2, size: TdSize.sp18, color: colors.ink),
              Expanded(
                child: Text(
                  deleteLabel,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsBodyLg,
                    fontWeight: TdWeight.fwSemibold,
                    color: colors.ink,
                    height: 19 / TdSize.fsBodyLg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
    if (picked ?? false) onDelete?.call();
  }
}

/// The sport tile, the workout's name, the span it covered and the chip OpenPencil
/// draws beside it.
class WorkoutSummaryHeader extends StatelessWidget {
  const WorkoutSummaryHeader({
    super.key,
    required this.title,
    required this.span,
    required this.sportType,
    this.sportId,
    this.chip,
  });

  final String title;
  final String span;
  final int? sportType;
  final String? sportId;

  /// The one chip this state can name, e.g. `Pace only` on the no-HR frame.
  final Widget? chip;

  static const double _tile = 46;
  static const double _icon = 23;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final large = tdLargeText(context);
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: TdSize.sp12,
      children: [
        Container(
          width: _tile,
          height: _tile,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.ac,
            borderRadius: BorderRadius.circular(TdSize.r15),
          ),
          child: Icon(
            sportIconFor(
              title: title,
              sportId: sportId,
              sportType: sportType,
            ),
            size: _icon,
            color: colors.onac,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp1,
            children: [
              Text(
                title,
                maxLines: large ? null : 1,
                overflow: large ? null : TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsValue,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                  height: 24 / TdSize.fsValue,
                ),
              ),
              Text(
                span,
                maxLines: large ? null : 1,
                overflow: large ? null : TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                  height: 14 / TdSize.fsCaption,
                ),
              ),
            ],
          ),
        ),
        if (!large) ?chip,
      ],
    );
    if (!large || chip == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp8,
      children: [row, chip!],
    );
  }
}

/// The chip the no-heart-rate frame draws beside the workout name.
class WorkoutPaceOnlyChip extends StatelessWidget {
  const WorkoutPaceOnlyChip({super.key});

  @override
  Widget build(BuildContext context) {
    return const TdPill(
      label: WorkoutSummaryCopy.paceOnly,
      icon: TdIcons.gauge,
      tone: PillTone.well,
    );
  }
}

/// The offline strip: the saved copy and its retry.
class WorkoutOfflineBanner extends StatelessWidget {
  const WorkoutOfflineBanner({super.key, required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return TdBanner(
      icon: TdIcons.wifiOff,
      title: WorkoutSummaryCopy.offline,
      subtitle: WorkoutSummaryCopy.savedCopy,
      actionLabel: WorkoutSummaryCopy.retry,
      onAction: onRetry,
    );
  }
}

/// The not-saved strip: the workout is still on the phone, with its retry.
class WorkoutNotSavedBanner extends StatelessWidget {
  const WorkoutNotSavedBanner({
    super.key,
    required this.onRetry,
    this.retrying = false,
    this.error,
  });

  final VoidCallback onRetry;
  final bool retrying;

  /// Why the newest retry failed, or null.
  final Object? error;

  @override
  Widget build(BuildContext context) {
    return TdBanner(
      size: TdBannerSize.compact,
      icon: TdIcons.triangleAlert,
      title: WorkoutSummaryCopy.notSavedTitle,
      subtitle: switch (error) {
        final Object failure => LiveDistanceCopy.retryFailed(failure),
        null => WorkoutSummaryCopy.notSavedBody,
      },
      actionLabel: retrying
          ? LiveDistanceCopy.saving
          : WorkoutSummaryCopy.retry,
      onAction: retrying ? null : onRetry,
    );
  }
}
