import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/health/stress/stress_day_chart.dart';
import 'package:heliolytics/health/stress/stress_gauge.dart';
import 'package:heliolytics/health/stress/stress_sleep_summary_card.dart';
import 'package:heliolytics/health/stress/stress_zone_split.dart';

class StressDayBody extends StatelessWidget {
  final List<HealthSample> samples;
  final List<SleepSession> sleepEntries;

  const StressDayBody({
    super.key,
    required this.samples,
    required this.sleepEntries,
  });

  @override
  Widget build(BuildContext context) {
    if (samples.isEmpty) {
      return Center(
        child: Text(
          'No stress data for this day',
          style: HelioTypography.bodyMuted,
        ),
      );
    }

    final latest = latestStress(samples);
    final split = splitStressByZone(samples);

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        HelioSpacing.lg,
        HelioSpacing.lg,
        HelioSpacing.lg,
        HelioSpacing.shellContentBottomPadding,
      ),
      children: [
        Center(
          child: StressGauge(
            value: latest?.value,
            atLabel: latest == null ? null : formatTimeOfDay(latest.sampledAt),
          ),
        ),
        const SizedBox(height: HelioSpacing.xl),
        StressDayChart(samples: samples, spans: _sleepSpans()),
        const SizedBox(height: HelioSpacing.xl),
        StressSleepSummaryCard(
          dayKey: samples.first.dayKey,
          samples: stressSamplesInSleep(samples, sleepEntries),
        ),
        const SizedBox(height: HelioSpacing.xl),
        _totalDayCard(split),
      ],
    );
  }


  List<StressSpan> _sleepSpans() {
    return [
      for (final s in sleepEntries)
        StressSpan(start: s.startedAt, end: s.endedAt),
    ];
  }

  Widget _totalDayCard(StressSplit split) {
    return HelioSurfaceCard(
      padding: const EdgeInsets.all(HelioSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('TOTAL DAY', style: HelioTypography.sectionTitle),
          const SizedBox(height: HelioSpacing.lg),
          StressZoneSplit(split: split),
          const SizedBox(height: HelioSpacing.md),
          Text(
            'Stress across the whole day, including sleep and activities.',
            style: HelioTypography.bodyMuted,
          ),
        ],
      ),
    );
  }
}
