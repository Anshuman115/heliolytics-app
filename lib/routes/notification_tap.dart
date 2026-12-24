import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/data/models/strap_health_event.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/notifications/health_event_notifier.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/workouts/workout_live_glance.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Every plugin initialize must pass this: the plugin is one for the whole app
/// and keeps only the callback of the latest call.
void onNotificationResponse(NotificationResponse response) {
  LocalWorkoutGlance.onResponse(response);
  openHealthAlert(response.payload);
}

/// A tap that started a closed app reaches no callback; this opens its page
/// once the first page is up. Call once at start.
Future<void> openNotificationThatStartedTheApp(
  FlutterLocalNotificationsPlugin plugin,
) async {
  try {
    final launch = await plugin.getNotificationAppLaunchDetails();
    if (launch == null || !launch.didNotificationLaunchApp) return;
    await WidgetsBinding.instance.endOfFrame;
    openHealthAlert(launch.notificationResponse?.payload);
  } catch (error) {
    AppLogger.instance.log(
      'Notification launch read failed',
      tag: 'health-events',
      error: error,
    );
  }
}

/// Opens the page of a tapped health alert over the current one. Does nothing
/// for another payload, or while sign-in or setup is due.
void openHealthAlert(String? payload) {
  final alert = readHealthAlertPayload(payload);
  if (alert == null) return;
  final setup = Get.find<SetupStateService>();
  if (Get.find<ServerConnection>().status.value != ServerStatus.signedIn ||
      !setup.onboardingDone.value ||
      !setup.hasKey.value ||
      Get.currentRoute.startsWith('/setup/')) {
    return;
  }
  final dayKey = alert.dayKey;
  switch (alert.type) {
    case StrapHealthEventType.highHeartRate:
    case StrapHealthEventType.lowHeartRate:
    case StrapHealthEventType.irregularRhythm:
      Get.toNamed<void>(Routes.body(dayKey));
    case StrapHealthEventType.highStress:
      Get.toNamed<void>(Routes.stress(dayKey));
    case StrapHealthEventType.lowOxygen:
      // SpO2 lives on the Trends tab, and going there closes every page. Over
      // a workout the day's Body page, which also shows SpO2, opens instead.
      if (Get.currentRoute.startsWith('/workouts/') ||
          Get.find<WorkoutRecorderService>().isRunning) {
        Get.toNamed<void>(Routes.body(dayKey));
      } else {
        Get.find<ShellNavController>().open(
          NavTab.trends,
          metric: 'spo2',
          dayKey: dayKey,
        );
      }
  }
}
