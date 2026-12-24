import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/goals_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/sleep_plan_controller.dart';

/// Registers the sleep plan controller over the services from main.dart.
class SleepPlanBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<SleepPlanController>(
      () => SleepPlanController(
        sleep: Get.find<SleepService>(),
        profile: Get.find<ProfileService>(),
        goals: Get.find<GoalsService>(),
        daily: Get.find<DailyMetricsService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
        reminder: Get.find<WindDownReminderStorage>(),
        alarms: Get.find<StrapAlarmService>(),
        wakeBuzz: Get.find<WakeBuzzStorage>(),
      ),
    );
  }
}
