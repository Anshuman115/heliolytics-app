// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/modules/activity/controllers/activity_controller.dart';

/// The sport tile, the workout's name and the span it covered.
class ActivityHeader extends StatelessWidget {
  const ActivityHeader({super.key, required this.controller});

  final ActivityController controller;

  // OpenPencil draws the tile 46 px with a 23 px icon; no single token matches.
  static const double _tileSize = TdSize.sp32 + TdSize.sp14;
  static const double _iconSize = TdSize.sp22 + TdSize.sp1;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    final kind = controller.kind;
    final span = controller.spanText;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: TdSize.sp12,
      children: [
        Container(
          width: _tileSize,
          height: _tileSize,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: colors.ac,
            borderRadius: BorderRadius.circular(TdSize.r15),
          ),
          child: Icon(
            _icon(controller.title, kind),
            size: _iconSize,
            color: colors.onac,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: TdSize.sp1,
            children: [
              Text(
                controller.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsValue,
                  fontWeight: TdWeight.fwBold,
                  color: colors.ink,
                ),
              ),
              Text(
                span.isEmpty
                    ? _kindWord(kind)
                    : '${_kindWord(kind)} \u00b7 $span',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsCaption,
                  fontWeight: TdWeight.fwRegular,
                  color: colors.mut,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static String _kindWord(ActivityKind? kind) => switch (kind) {
    ActivityKind.auto => 'Auto session',
    _ => 'Workout',
  };

  /// OpenPencil draws footprints for runs and walks and a standing figure for yoga.
  static IconData _icon(String title, ActivityKind? kind) {
    final name = title.toLowerCase();
    const body = ['yoga', 'pilates', 'stretch', 'mind', 'breath'];
    if (body.any(name.contains)) return TdIcons.personStanding;
    return TdIcons.footprints;
  }
}

/// The hero: the workout's average heart rate and its duration.
class ActivityHrHero extends StatelessWidget {
  const ActivityHrHero({
    super.key,
    required this.avgHr,
    required this.duration,
    this.missingHr = false,
  });

  final String? avgHr;
  final String duration;

  /// Draws the OpenPencil placeholder in place of the average.
  final bool missingHr;

  // OpenPencil sizes the placeholder by hand; the values are token sums because the
  // export gives no single token for them.
  static const double _placeholderWidth = TdSize.sp64 * 2 - TdSize.sp10;
  static const double _placeholderHeight = TdSize.sp40 + TdSize.sp4;

  @override
  Widget build(BuildContext context) {
    final colors = context.td;
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TdSize.sp18,
        vertical: TdSize.sp12,
      ),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(TdSize.rCard),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: TdSize.sp10,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: TdSize.sp2,
              children: [
                const _Caption('AVG HR'),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: TdSize.sp4,
                  children: [
                    if (missingHr)
                      Container(
                        width: _placeholderWidth,
                        height: _placeholderHeight,
                        decoration: BoxDecoration(
                          color: colors.dl,
                          borderRadius: BorderRadius.circular(TdSize.r8),
                        ),
                      )
                    else ...[
                      Text(
                        avgHr ?? '\u2014',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          fontFamily: TdFont.fontSans,
                          fontSize: TdSize.fsDisplaySm,
                          fontWeight: TdWeight.fwBold,
                          color: colors.ink,
                          letterSpacing: -2,
                          height: 58 / TdSize.fsDisplaySm,
                          leadingDistribution: TextLeadingDistribution.even,
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: TdSize.sp1),
                        child: Text(
                          'bpm',
                          style: TextStyle(
                            fontFamily: TdFont.fontSans,
                            fontSize: TdSize.fsCaption,
                            fontWeight: TdWeight.fwRegular,
                            color: colors.mut,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: TdSize.sp1,
            children: [
              const _Caption('DURATION'),
              Text(
                duration,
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
            ],
          ),
        ],
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      maxLines: 1,
      style: TextStyle(
        fontFamily: TdFont.fontSans,
        fontSize: TdSize.fsCaption,
        fontWeight: TdWeight.fwMedium,
        color: context.td.mut,
        letterSpacing: TdSize.lsCaps,
      ),
    );
  }
}
