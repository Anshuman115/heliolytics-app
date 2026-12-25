import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:heliolytics/data/services/workouts/workout_live_glance.dart';

void Function(String? payload)? _onTap;

/// Set once at start: what a tapped note's payload opens.
void setNotificationTapHandler(void Function(String? payload)? handler) =>
    _onTap = handler;

/// Every plugin initialize must pass this: the plugin is one for the whole app
/// and keeps only the callback of the latest call.
void onNotificationResponse(NotificationResponse response) {
  LocalWorkoutGlance.onResponse(response);
  _onTap?.call(response.payload);
}
