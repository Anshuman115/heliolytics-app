import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:heliolytics/data/services/workouts/workout_live_glance.dart';

void Function(String? payload)? _onAlertTap;

/// Set once at start: what a tapped health alert's payload opens.
void setHealthAlertTapHandler(void Function(String? payload)? handler) =>
    _onAlertTap = handler;

/// Every plugin initialize must pass this: the plugin is one for the whole app
/// and keeps only the callback of the latest call.
void onNotificationResponse(NotificationResponse response) {
  LocalWorkoutGlance.onResponse(response);
  _onAlertTap?.call(response.payload);
}
