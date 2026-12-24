import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/goals_service.dart';
import 'package:heliolytics/data/services/health/nudges_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/today_cards_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';

class TodayBinding extends Bindings {
  static const tag = 'today-tab';

  @override
  void dependencies() {
    Get.lazyPut<TodayController>(create, tag: tag);
    Get.lazyPut<StrapAlertController>(() {
      final today = Get.find<TodayController>(tag: tag);
      return StrapAlertController(
        nudges: Get.find<NudgesService>(),
        selectedDay: today.selectedDayKey,
        notes: today.dayNotes,
        reloads: today.loadCount,
      );
    });
    final pending = Get.find<CheckInPendingStorage>();
    Get.lazyPut<CheckInController>(
      () => CheckInController(
        service: Get.find<CheckInsService>(),
        connectivity: Get.find<ConnectivityState>(),
        pending: pending,
        today: Get.find<TodayDayKeyService>().today,
      ),
    );
    // A queued answer must retry even outside the morning card's hours.
    if (pending.hasPending) Get.find<CheckInController>();
  }

  /// Edit Today uses its own instance so a preview cannot change the home tab.
  static TodayController create({String? initialDayKey}) => TodayController(
    initialDayKey: initialDayKey,
    metrics: Get.find<DailyMetricsService>(),
    sleep: Get.find<SleepService>(),
    activities: Get.find<ActivitiesService>(),
    cards: Get.find<TodayCardsService>(),
    auth: Get.find<AuthKeyStorage>(),
    band: Get.find<BandSessionService>(),
    sync: Get.find<SyncOrchestratorService>(),
    cache: Get.find<DailyBundleCacheStorage>(),
    connectivity: Get.find<ConnectivityState>(),
    reminder: Get.find<WindDownReminderStorage>(),
    layout: Get.find<TodayLayoutStorage>(),
    recorder: Get.find<WorkoutRecorderService>(),
    detection: Get.find<StrapDetectionService>(),
    dayKey: Get.find<TodayDayKeyService>(),
    profile: Get.find<ProfileService>(),
    checkIns: Get.find<CheckInsService>(),
    goalChanges: Get.find<GoalsService>().changes,
  );
}
