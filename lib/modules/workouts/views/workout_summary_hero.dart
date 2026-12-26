// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_large_text.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_parts.dart';

/// The page hero: the workout's headline number, its unit, the duration on
/// the right, or under it in large text, and the chips OpenPencil hangs under
/// it.
class WorkoutHero extends StatelessWidget {
  const WorkoutHero({
    super.key,
    required this.caption,
    required this.value,
    this.unit,
    this.sideCaption,
    this.sideValue,
    this.pills = const [],
  });

  final String caption;
  final String value;

  /// Null for a value that is missing.
  final String? unit;

  /// The small `DURATION` caption on the right; null on the recovery hero.
  final String? sideCaption;
  final String? sideValue;

  final List<Widget> pills;

  static const double _numberBox = 82;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final large = tdLargeText(context);
    final main = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: TdSize.sp2,
      children: [
        WorkoutCaption(caption),
        SizedBox(
          height: _numberBox,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp4,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomLeft,
                  child: Text(
                    value,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontFamily: TdFont.fontSans,
                      fontSize: TdSize.fsDisplaySm,
                      fontWeight: TdWeight.fwBold,
                      color: colors.ink,
                      letterSpacing: -2,
                      height: _numberBox / TdSize.fsDisplaySm,
                      leadingDistribution: TextLeadingDistribution.even,
                    ),
                  ),
                ),
              ),
              if (unit != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: TdSize.sp2),
                  child: WorkoutCaption.plain(unit!),
                ),
            ],
          ),
        ),
      ],
    );
    final side = sideValue == null
        ? null
        : Column(
            crossAxisAlignment: large
                ? CrossAxisAlignment.start
                : CrossAxisAlignment.end,
            spacing: TdSize.sp1,
            children: [
              WorkoutCaption(sideCaption ?? ''),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                  sideValue!,
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: TdFont.fontSans,
                    fontSize: TdSize.fsH2,
                    fontWeight: TdWeight.fwBold,
                    color: colors.ink,
                    letterSpacing: -0.8,
                    height: 33 / TdSize.fsH2,
                    leadingDistribution: TextLeadingDistribution.even,
                  ),
                ),
              ),
            ],
          );
    return WorkoutCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp14,
      ),
      children: [
        if (large) ...[
          MergeSemantics(child: main),
          if (side != null) MergeSemantics(child: side),
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp10,
            children: [
              Expanded(child: MergeSemantics(child: main)),
              if (side != null) MergeSemantics(child: side),
            ],
          ),
        if (pills.isNotEmpty)
          Wrap(spacing: TdSize.sp6, runSpacing: TdSize.sp6, children: pills),
      ],
    );
  }
}
