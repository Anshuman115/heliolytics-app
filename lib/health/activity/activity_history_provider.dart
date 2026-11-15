import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/health/activity/activity_metric.dart';
import 'package:heliolytics/api/metrics_api_transport.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/health/data/metrics_api_client.dart';
import 'package:heliolytics/health/data/health_data_revision.dart';

/// API read window for workouts list (not BLE fetch depth).
const int devWorkoutFetchDays = 90;

/// One `/activities` call, partitioned by kind without hiding failures.
class ActivityHistory {
  const ActivityHistory({this.activities = const []});

  final List<ActivityMetric> activities;

}

final activityHistoryProvider = FutureProvider<ActivityHistory>((ref) async {
  ref.watch(healthDataRevisionProvider);
  final configured = await ref.watch(apiConfiguredProvider.future);
  if (!configured) throw const ApiNotConfigured();
  final activities = await ref
      .read(metricsApiClientProvider)
      .fetchActivities(windowDays: devWorkoutFetchDays);
  return ActivityHistory(activities: activities);
});

