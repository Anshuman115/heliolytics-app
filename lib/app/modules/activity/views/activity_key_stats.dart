// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/activity/controllers/activity_controller.dart';
import 'package:heliolytics/app/modules/activity/views/activity_parts.dart';

/// The four key stat tiles: max and min heart rate with their unit, calories
/// and steps.
class ActivityKeyStats extends StatelessWidget {
  const ActivityKeyStats({super.key, required this.stats});

  final List<ActivityStat> stats;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: TdSize.sp8,
      children: [
        for (final stat in stats) Expanded(child: _StatTile(stat: stat)),
      ],
    );
  }
}

/// The compact card OpenPencil draws when no key stat was recorded.
class ActivityKeysEmptyCard extends StatelessWidget {
  const ActivityKeysEmptyCard({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp11,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        spacing: TdSize.sp8,
        children: [
          const Expanded(child: ActivityCaption('KEY STATS')),
          Text(
            'NONE RECORDED',
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwRegular,
              color: colors.mut,
              letterSpacing: 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({required this.stat});

  final ActivityStat stat;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp10,
        vertical: TdSize.sp9,
      ),
      decoration: BoxDecoration(
        color: colors.well,
        borderRadius: BorderRadius.circular(TdSize.rXl),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: TdSize.sp1,
        children: [
          Text(
            stat.name.toUpperCase().replaceAll('_', ' '),
            maxLines: 1,
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsXs,
              fontWeight: TdWeight.fwMedium,
              color: colors.mut,
              letterSpacing: 0.8,
            ),
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              stat.value,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsValue,
                fontWeight: TdWeight.fwBold,
                color: colors.ink,
                height: 24 / TdSize.fsValue,
                leadingDistribution: TextLeadingDistribution.even,
              ),
            ),
          ),
          if (stat.unit != null)
            Text(
              stat.unit!,
              maxLines: 1,
              style: TextStyle(
                fontFamily: TdFont.fontSans,
                fontSize: TdSize.fsTiny,
                fontWeight: TdWeight.fwRegular,
                color: colors.dim,
              ),
            ),
        ],
      ),
    );
  }
}
