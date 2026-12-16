// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_copy.dart';

/// The page's top row: back, the workout title and the share and edit entries.
class WorkoutSummaryBar extends StatelessWidget {
  const WorkoutSummaryBar({
    super.key,
    required this.title,
    required this.onBack,
    this.showEdit = false,
  });

  final String title;
  final VoidCallback onBack;

  /// OpenPencil draws the pencil on the strength, mind and no-heart-rate frames.
  final bool showEdit;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        TdSize.sp2,
        TdSize.sp4,
        TdSize.sp2,
        TdSize.sp2,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: TdSize.sp10,
        children: [
          TdIconButton(icon: TdIcons.chevronLeft, onPressed: onBack),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTitle,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 22 / TdSize.fsTitle,
              ),
            ),
          ),
          if (showEdit) const TdIconButton(icon: TdIcons.pencil, iconSize: 17),
          const TdIconButton(icon: TdIcons.share2, iconSize: 17),
        ],
      ),
    );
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
    this.chip,
  });

  final String title;
  final String span;
  final int? sportType;

  /// The one chip this state can name, e.g. `Pace only` on the no-HR frame.
  final Widget? chip;

  static const double _tile = 46;
  static const double _icon = 23;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Row(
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
            sportIcon(title, sportType),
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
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
        if (chip != null) chip!,
      ],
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

/// The icon OpenPencil gives the sport: footprints for a run, the dumbbell for a
/// strength session, the leaf for a mind session, the bolt for rounds.
IconData sportIcon(String title, int? sportType) {
  final family = sportType == null
      ? null
      : sportForStrapType(sportType)?.family;
  if (family == SportFamily.mindBody) return TdIcons.leaf;
  final name = title.toLowerCase();
  if (name.contains('hiit') ||
      name.contains('interval') ||
      name.contains('jump rope')) {
    return TdIcons.zap;
  }
  if (name.contains('strength') || name.contains('weight')) {
    return TdIcons.dumbbell;
  }
  if (name.contains('cycl') || name.contains('bike') || name.contains('ride')) {
    return TdIcons.bike;
  }
  if (name.contains('swim')) return TdIcons.waves;
  if (name.contains('yoga') ||
      name.contains('pilates') ||
      name.contains('stretch') ||
      name.contains('medit') ||
      name.contains('breath')) {
    return TdIcons.leaf;
  }
  return TdIcons.footprints;
}
