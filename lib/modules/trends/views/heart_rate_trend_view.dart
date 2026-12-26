// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_card.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/modules/trends/views/trends_copy.dart';
import 'package:heliolytics/modules/trends/views/trend_metric_parts.dart';
import 'package:heliolytics/modules/trends/views/trend_plots.dart';

/// The Trends · Heart rate body: the Day frame and the Day-only card that
/// replaces the range chart.
class HeartRateTrendView extends StatelessWidget {
  const HeartRateTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    final day = controller.heartRateDay.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        TrendHero(
          caption:
              '${TrendsCopy.dayName(controller)} · LATEST ${controller.hrLatestTimeText}',
          value: controller.hrValueText,
          unit: 'bpm',
        ),
        TrendStats(
          tiles: [
            ('AVG', controller.hrAverageText),
            ('MIN', controller.hrMinText),
            ('MAX', controller.hrMaxText),
            ('PTS', controller.hrPointsText),
          ],
        ),
        if (controller.period.value == TrendPeriod.day) ...[
          TrendChartCard(
            chart: TrendDayLine(
              metric: TrendsCopy.metricLabel(TrendsMetric.heartRate),
              unit: 'bpm',
              points: day?.chart ?? const [],
              height: 160,
            ),
            caption: 'One value per measured minute',
          ),
          const TdHandNote('blank means no reading', size: TdHandNoteSize.h3),
        ] else ...[
          _dayOnly(context),
          const TdHandNote('minute series only', size: TdHandNoteSize.h3),
        ],
      ],
    );
  }

  Widget _dayOnly(BuildContext context) {
    final td = context.td;
    return TdCard(
      padding: const EdgeInsets.symmetric(
        vertical: TdSize.sp16,
        horizontal: TdSize.sp20,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: TdSize.sp10,
        children: [
          Row(
            spacing: TdSize.sp10,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: td.ac,
                  borderRadius: BorderRadius.circular(TdSize.rTile),
                ),
                child: Icon(TdIcons.lock, size: TdSize.sp20, color: td.onac),
              ),
              Text(
                'Day only',
                style: TextStyle(
                  fontFamily: TdFont.fontSans,
                  fontSize: TdSize.fsTitle,
                  fontWeight: TdWeight.fwBold,
                  color: td.ink,
                ),
              ),
            ],
          ),
          const SizedBox(
            height: 56,
            child: TrendSkeletonBars(
              heights: trendUnavailableBars,
              barWidth: 9.5,
            ),
          ),
          Text(
            'Heart rate is minute-only. '
            'No weekly, monthly or six-month trend.',
            style: TextStyle(
              fontFamily: TdFont.fontSans,
              fontSize: TdSize.fsSm,
              fontWeight: TdWeight.fwRegular,
              color: td.mut,
            ),
          ),
        ],
      ),
    );
  }
}
