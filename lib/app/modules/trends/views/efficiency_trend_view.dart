// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/trend_bands.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/trends/controllers/trends_controller.dart';
import 'package:heliolytics/app/modules/trends/views/trend_metric_parts.dart';

/// The row id the Trends Efficiency notes use in their slots.
const String _noteRow = 'trends-efficiency';

/// The copy the trend-disabled frame draws. A range other than Day is
/// selected and this metric has no long-range trend.
const String _offNote = 'W / M / 6M are off for this metric';
const String _handNote = 'night by night';

/// The Trends · Efficiency body: the Day frame and the trend-disabled frame.
class EfficiencyTrendView extends StatelessWidget {
  const EfficiencyTrendView({super.key, required this.controller});

  final TrendsController controller;

  @override
  Widget build(BuildContext context) {
    final day = controller.efficiencyDay.value;
    return controller.period.value == TrendPeriod.day
        ? _day(context, day)
        : _disabled(context, day);
  }

  Widget _day(BuildContext context, SleepMetricDaySummary? day) {
    final note = controller.noteFor(_noteRow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _heroCard(day),
        _rowsCard(),
        if (note != null) TdHandNote(note),
      ],
    );
  }

  Widget _disabled(BuildContext context, SleepMetricDaySummary? day) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: TdSize.sp10,
      children: [
        _offRow(context),
        _heroCard(day),
        const TrendNoRangeCard(
          caption: 'LONG-RANGE TREND',
          title: 'No long-range trend',
          reason: 'Day view only for this metric.',
        ),
        const TdHandNote(_handNote),
      ],
    );
  }

  Widget _heroCard(SleepMetricDaySummary? day) => TrendDayValueCard(
    caption: 'EFFICIENCY · LAST NIGHT',
    value: controller.efficiencyValueText,
    unit: '%',
    dateText: _dayLabel(controller.dayKey.value),
    statusWord: _chipWord(day?.chip),
  );

  Widget _offRow(BuildContext context) {
    final td = context.td;
    return Row(
      spacing: TdSize.sp6,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(TdIcons.lock, size: 13, color: td.dim),
        Text(
          _offNote,
          style: TextStyle(
            fontFamily: TdFont.fontSans,
            fontSize: TdSize.fsSm,
            fontWeight: TdWeight.fwRegular,
            color: td.mut,
          ),
        ),
      ],
    );
  }

  Widget _rowsCard() => TrendRowsCard(
    caption: 'LAST NIGHT',
    divided: true,
    rows: [
      ('Asleep', controller.efficiencyAsleepText),
      ('Awake', controller.efficiencyAwakeText),
      ('In bed', controller.efficiencyInBedText),
      ('Deep + REM', controller.efficiencyDeepRemText),
    ],
  );

  String _dayLabel(String dayKey) {
    final date = DateFormat('EEE d MMM').format(dayKeyToDate(dayKey));
    return '‹ ${date.toUpperCase()} ›';
  }

  String? _chipWord(EfficiencyChip? chip) => switch (chip) {
    null => null,
    EfficiencyChip.good => 'good',
    EfficiencyChip.fair => 'fair',
    EfficiencyChip.low => 'low',
  };
}
