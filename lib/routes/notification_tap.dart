import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/data/models/strap_health_event.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/notifications/health_event_notifier.dart';
import 'package:heliolytics/data/services/notifications/reminder_rules.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/modules/today/bindings/today_binding.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// A tap that started a closed app reaches no callback; this opens its page
/// once the first page is up. Call once at start.
Future<void> openNotificationThatStartedTheApp(
  FlutterLocalNotificationsPlugin plugin,
) async {
  try {
    final launch = await plugin.getNotificationAppLaunchDetails();
    if (launch == null || !launch.didNotificationLaunchApp) return;
    await WidgetsBinding.instance.endOfFrame;
    openNotification(launch.notificationResponse?.payload);
  } catch (error) {
    AppLogger.instance.log(
      'Notification launch read failed',
      tag: 'health-events',
      error: error,
    );
  }
}

/// Opens the page of a tapped reminder or health alert over the current one.
/// Does nothing for another payload, or while sign-in or setup is due.
void openNotification(String? payload) {
  final alert = readHealthAlertPayload(payload);
  final reminder = Reminder.fromPayload(payload);
  if (alert == null && reminder == null) return;
  final setup = Get.find<SetupStateService>();
  if (Get.find<ServerConnection>().status.value != ServerStatus.signedIn ||
      !setup.onboardingDone.value ||
      !setup.hasKey.value ||
      Get.currentRoute.startsWith('/setup/')) {
    return;
  }
  if (alert == null) return _openReminderPage(reminder!.page);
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
      if (_overWorkout) {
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

/// Going to a tab closes every page, which a workout must not lose.
bool get _overWorkout =>
    Get.currentRoute.startsWith('/workouts/') ||
    Get.find<WorkoutRecorderService>().isRunning;

void _openReminderPage(ReminderPage page) {
  switch (page) {
    case ReminderPage.strap:
      Get.toNamed<void>(Routes.strap);
    case ReminderPage.today:
      if (_overWorkout) return;
      Get.find<ShellNavController>().open(NavTab.today);
      // Today may be left on a past day, which has no check-in.
      if (Get.isRegistered<TodayController>(tag: TodayBinding.tag) &&
          !Get.isPrepared<TodayController>(tag: TodayBinding.tag)) {
        unawaited(
          Get.find<TodayController>(tag: TodayBinding.tag).goToToday(),
        );
      }
    case ReminderPage.healthAlert:
      break;
  }
}
