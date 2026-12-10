import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/health/metric/metric_catalog.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/health/activity/sport_icons.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/activity_detail_payload.dart';
import 'package:heliolytics/health/activity/activity_strain_hero.dart';
import 'package:heliolytics/health/activity/activity_row.dart';
import 'package:heliolytics/health/activity/strain_metric_section.dart';
import 'package:heliolytics/health/metric/metric_trend_section.dart';

class ActivityOverviewBody extends StatelessWidget {
  const ActivityOverviewBody({
    super.key,
    required this.bundle,
    required this.heartRate,
  });

  final DayBundle bundle;
  final List<HeartRateSample> heartRate;

  @override
  Widget build(BuildContext context) {
    final items = _items();
    final day = bundle.day;
    final load = MetricCatalog.load;
    final dayKey = day?.dayKey ?? '';
    if (day == null) {
      return ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          HelioSpacing.lg,
          HelioSpacing.md,
          HelioSpacing.lg,
          HelioSpacing.shellContentBottomPadding,
        ),
        children: [
          const SizedBox(height: HelioSpacing.sm),
          _empty(),
        ],
      );
    }
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        HelioSpacing.lg,
        HelioSpacing.md,
        HelioSpacing.lg,
        HelioSpacing.shellContentBottomPadding,
      ),
      children: [
        const SizedBox(height: HelioSpacing.sm),
        ActivityStrainHero(
          day: day,
          definition: load,
          onTap: () => Get.toNamed(Routes.metric(dayKey, load.id)),
        ),
        const SizedBox(height: HelioSpacing.xl),
        StrainMetricSection(
          day: day,
          heartRate: heartRate,
        ),
        const SizedBox(height: HelioSpacing.xxl),
        Text(
          isTodayDayKey(dayKey) ? "TODAY'S ACTIVITIES" : 'ACTIVITIES',
          style: HelioTypography.sectionTitle,
        ),
        const SizedBox(height: HelioSpacing.md),
        if (items.isEmpty)
          _empty()
        else
          ...items.map((item) => _row(context, item)),
        const SizedBox(height: HelioSpacing.xxl),
        Text('WEEKLY TRENDS', style: HelioTypography.sectionTitle),
        const SizedBox(height: HelioSpacing.md),
        MetricTrendSection(
          definition: load,
          anchorDayKey: dayKey,
        ),
      ],
    );
  }

  List<ActivityMetric> _items() {
    final items = bundle.activities.toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return items;
  }

  Widget _empty() => HelioSurfaceCard(
    padding: const EdgeInsets.all(HelioSpacing.xl),
    child: Column(
      children: [
        const Icon(
          Icons.directions_run,
          color: HelioColors.textMuted,
          size: 30,
        ),
        const SizedBox(height: HelioSpacing.sm),
        Text('No activities recorded', style: HelioTypography.body),
        const SizedBox(height: 3),
        Text(
          'Synced workouts and auto sessions appear here.',
          style: HelioTypography.bodyMuted,
        ),
      ],
    ),
  );

  Widget _row(BuildContext context, ActivityMetric item) => ActivityListRow(
    icon: sportIcon(item.sportType, name: item.title),
    title: item.title,
    duration: formatDurationSec(item.durationSec),
    timeRange: formatWorkoutTime(item.startedAt),
    kind: item.kind.shortLabel,
    onTap: () => Get.toNamed(
      Routes.activityDetail, arguments: ActivityDetailPayload(item),
    ),
  );
}
