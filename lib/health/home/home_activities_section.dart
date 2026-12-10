import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/health/activity/sport_icons.dart';
import 'package:heliolytics/ui/components/helio_surface_card.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/ui/tokens/helio_spacing.dart';
import 'package:heliolytics/ui/tokens/helio_typography.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/health/data/selected_day_provider.dart';
import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/activity_detail_payload.dart';
import 'package:heliolytics/health/activity/activity_row.dart';

class HomeActivitiesSection extends StatelessWidget {
  final DayBundle bundle;

  const HomeActivitiesSection({super.key, required this.bundle});

  @override
  Widget build(BuildContext context) {
    final activities = _activities();
    if (activities.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isTodayDayKey(bundle.day?.dayKey)
                    ? "TODAY'S ACTIVITIES"
                    : 'ACTIVITIES',
                style: HelioTypography.capsLabel.copyWith(fontSize: 11),
              ),
            ),
            Icon(Icons.open_in_full, size: 16, color: HelioColors.textMuted),
          ],
        ),
        const SizedBox(height: HelioSpacing.sm),
        HelioSurfaceCard(
          padding: const EdgeInsets.all(HelioSpacing.md),
          child: Column(
            children: [
              ...activities.map((activity) {
                return ActivityCompactRow(
                  icon: sportIcon(activity.sportType, name: activity.title),
                  title: activity.title,
                  duration: formatDurationSec(activity.durationSec),
                  start: activity.startedAt,
                  end: activity.startedAt.add(
                    Duration(seconds: activity.durationSec),
                  ),
                  color: HelioColors.strainBlue,
                  onTap: () =>
                      Get.toNamed(Routes.activityDetail, arguments: ActivityDetailPayload(activity)),
                );
              }),
            ],
          ),
        ),
      ],
    );
  }

  List<ActivityMetric> _activities() {
    final items = bundle.activities.toList()
      ..sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return items.take(2).toList();
  }
}
