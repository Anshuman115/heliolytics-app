import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/check_ins_service.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/nudges_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/data/services/health/week_summary_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/app/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/wear/wear_segments_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/controllers/your_week_controller.dart';

/// Registers the Today controller over the services from main.dart.
class TodayBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<TodayController>(create);
    Get.lazyPut<CheckInController>(createCheckIn);
    Get.lazyPut<StrapAlertController>(createStrapAlert);
    Get.lazyPut<YourWeekController>(createYourWeek);
  }

  /// The controller over the services main.dart registers. The shell's home
  /// tab builds its own tagged one from here. [initialDayKey] opens the page
  /// on another day; null opens today.
  static TodayController create({String? initialDayKey}) => TodayController(
    initialDayKey: initialDayKey,
    metrics: Get.find<DailyMetricsService>(),
    sleep: Get.find<SleepService>(),
    activities: Get.find<ActivitiesService>(),
    normal: Get.find<YourNormalService>(),
    notes: Get.find<NotesService>(),
    trends: Get.find<TrendsService>(),
    auth: Get.find<AuthKeyStorage>(),
    band: Get.find<BandSessionService>(),
    sync: Get.find<SyncOrchestratorService>(),
    cache: Get.find<DailyBundleCacheStorage>(),
    connectivity: Get.find<ConnectivityState>(),
    reminder: Get.find<WindDownReminderStorage>(),
    layout: Get.find<TodayLayoutStorage>(),
    dailySteps: Get.find<StepsService>(),
    week: Get.find<WeekSummaryService>(),
    recorder: Get.find<WorkoutRecorderService>(),
    dayKey: Get.find<TodayDayKeyService>(),
    wear: Get.find<WearSegmentsService>(),
    profile: Get.find<ProfileService>(),
    checkIns: Get.find<CheckInsService>(),
  );

  /// Today's check-in card over the services main.dart registers.
  static CheckInController createCheckIn() => CheckInController(
    service: Get.find<CheckInsService>(),
    connectivity: Get.find<ConnectivityState>(),
    pending: Get.find<CheckInPendingStorage>(),
  );

  /// The day's strap alert row over the services main.dart registers.
  static StrapAlertController createStrapAlert() => StrapAlertController(
    nudges: Get.find<NudgesService>(),
    notes: Get.find<NotesService>(),
  );

  /// The week row, its story page and its day by day page. [dayKey] opens the
  /// page on another week; null draws the week of today.
  static YourWeekController createYourWeek({String? dayKey}) =>
      YourWeekController(
        week: Get.find<WeekSummaryService>(),
        metrics: Get.find<DailyMetricsService>(),
        steps: Get.find<StepsService>(),
        activities: Get.find<ActivitiesService>(),
        notes: Get.find<NotesService>(),
        connectivity: Get.find<ConnectivityState>(),
        dayKey: dayKey,
      );
}
