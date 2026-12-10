import 'package:flutter/material.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/health/metric/recovery_colors.dart';
import 'package:heliolytics/app/core/utils/sleep_thresholds.dart';

class HomeDailyInsight extends StatelessWidget {
  const HomeDailyInsight({super.key, required this.day, required this.onTap});

  final DayMetric day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final insight = _insight();
    return HelioSurfaceCard(
      onTap: onTap,
      color: HelioColors.surface,
      padding: const EdgeInsets.all(HelioSpacing.lg),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 42),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  insight.$2,
                  style: HelioTypography.scoreMedium.copyWith(fontSize: 20),
                ),
                const SizedBox(height: HelioSpacing.xs),
                Text(
                  insight.$3,
                  style: HelioTypography.bodyMuted.copyWith(fontSize: 15),
                ),
              ],
            ),
          ),
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              width: 34,
              height: 52,
              decoration: BoxDecoration(
                color: HelioColors.surfaceElevated,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(Icons.check, color: insight.$1, size: 23),
            ),
          ),
        ],
      ),
    );
  }

  (Color, String, String) _insight() {
    final readiness = day.readinessBand?.dailyInsight(
      recovery: day.readiness,
      hrv: day.hrvRmssd,
    );
    if (readiness != null) return readiness;
    if (day.sleepMins != null && day.sleepMins! < shortSleepWarningMinutes) {
      return (
        HelioColors.sleepBlue,
        'Sleep was short',
        'You logged less than seven hours. Keep the next hard session flexible and protect your bedtime.',
      );
    }
    return (
      HelioColors.strainBlue,
      'Build your day deliberately',
      'Use recovery, sleep, and strain together instead of relying on one score alone.',
    );
  }
}
