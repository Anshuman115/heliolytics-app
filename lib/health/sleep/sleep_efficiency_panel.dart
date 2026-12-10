import 'package:flutter/material.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/health/sleep/sleep_timeline_bar.dart';
import 'package:heliolytics/health/sleep/sleep_stage_row.dart';
import 'package:heliolytics/health/sleep/sleep_colors.dart';

class SleepEfficiencyPanel extends StatelessWidget {
  const SleepEfficiencyPanel({
    super.key,
    required this.totalMinutes,
    required this.awakeMinutes,
    required this.deepMinutes,
    required this.remMinutes,
    required this.lightMinutes,
    required this.stages,
    this.efficiencyPct,
  });

  final int totalMinutes;
  final int awakeMinutes;
  final int deepMinutes;
  final int remMinutes;
  final int lightMinutes;
  final List<SleepStagePoint> stages;

  /// Server-computed efficiency. The client never recomputes the score.
  final int? efficiencyPct;

  @override
  Widget build(BuildContext context) {
    final inBed = totalMinutes + awakeMinutes;
    final wakeEvents = stages
        .where((stage) => stage.kind == SleepStageKind.awake)
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('SLEEP EFFICIENCY', style: HelioTypography.sectionTitle),
            const Spacer(),
            const Icon(
              Icons.info_outline,
              size: 22,
              color: HelioColors.textSecondary,
            ),
          ],
        ),
        const SizedBox(height: HelioSpacing.md),
        Text(
          efficiencyPct == null ? 'N/A' : '$efficiencyPct%',
          style: HelioTypography.scoreLarge.copyWith(fontSize: 40),
        ),
        const SizedBox(height: HelioSpacing.lg),
        _TimelineHeading('ASLEEP', formatSleepMins(totalMinutes)),
        SleepTimelineBar(stages: stages, totalMinutes: inBed, awakeOnly: false),
        const SizedBox(height: HelioSpacing.md),
        _TimelineHeading('AWAKE', formatSleepMins(awakeMinutes)),
        SleepTimelineBar(stages: stages, totalMinutes: inBed, awakeOnly: true),
        const Divider(height: HelioSpacing.xxl, color: HelioColors.border),
        Row(
          children: [
            const Icon(
              Icons.crop_square,
              size: 20,
              color: HelioColors.textPrimary,
            ),
            const SizedBox(width: HelioSpacing.md),
            Text('WAKE EVENTS', style: HelioTypography.sectionTitle),
            const Spacer(),
            Text('$wakeEvents', style: HelioTypography.scoreMedium),
          ],
        ),
        const Divider(height: HelioSpacing.xxl, color: HelioColors.border),
        Text('SLEEP STAGES', style: HelioTypography.sectionTitle),
        const SizedBox(height: HelioSpacing.sm),
        SleepStageRow(
          label: SleepStageKind.light.label,
          color: SleepStageKind.light.color,
          minutes: lightMinutes,
          totalMinutes: totalMinutes,
        ),
        SleepStageRow(
          label: SleepStageKind.rem.label,
          color: SleepStageKind.rem.color,
          minutes: remMinutes,
          totalMinutes: totalMinutes,
        ),
        SleepStageRow(
          label: SleepStageKind.deep.label,
          color: SleepStageKind.deep.color,
          minutes: deepMinutes,
          totalMinutes: totalMinutes,
        ),
      ],
    );
  }
}

class _TimelineHeading extends StatelessWidget {
  const _TimelineHeading(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text(label, style: HelioTypography.sectionTitle),
      const Spacer(),
      Text(value, style: HelioTypography.scoreMedium.copyWith(fontSize: 18)),
    ],
  );
}
