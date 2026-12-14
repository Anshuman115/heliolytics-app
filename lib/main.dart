import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http_cache_hive_store/http_cache_hive_store.dart';
import 'package:path_provider/path_provider.dart';

import 'package:heliolytics/app/data/services/storage/badge_seen_storage.dart';
import 'package:heliolytics/app/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/app/data/services/storage/feedback_pending_storage.dart';
import 'package:heliolytics/app/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/storage/theme_service.dart';
import 'package:heliolytics/app/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/app/data/services/storage/update_check_storage.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/band_alerts/band_alerts_provider.dart';
import 'package:heliolytics/app/data/services/strap/actions/strap_actions_background_service.dart';
import 'package:heliolytics/app/data/services/phone/phone_settings_service.dart';
import 'package:heliolytics/app/data/services/strap/actions/strap_restart_service.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/app/data/services/strap/af_monitoring/af_monitoring_service.dart';
import 'package:heliolytics/app/data/services/strap/hr_alerts/strap_hr_alerts_service.dart';
import 'package:heliolytics/app/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_provider.dart';
import 'package:heliolytics/app/data/services/strap/phone_alert_options_service.dart';
import 'package:heliolytics/app/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/app/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/app/data/services/sync/strap_upload_queue_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/middlewares/setup_gate_middleware.dart';
import 'package:heliolytics/ui/tokens/helio_colors.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/battery/battery_history_service.dart';
import 'package:heliolytics/app/data/services/strap/wear/strap_wear_contact_service.dart';
import 'package:heliolytics/app/data/services/strap/wear/wear_segments_service.dart';
import 'package:heliolytics/app/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/app/data/services/strap/firmware/strap_firmware_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/core/secure_store/secure_key_store.dart';
import 'package:heliolytics/app/data/services/health/cache_box_bootstrap.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/app/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/app/data/services/app/feedback_service.dart';
import 'package:heliolytics/app/data/services/backup/export_service.dart';
import 'package:heliolytics/app/data/services/backup/import_service.dart';
import 'package:heliolytics/app/core/build_config.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/check_ins_service.dart';
import 'package:heliolytics/app/data/services/health/all_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/nudges_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_service.dart';
import 'package:heliolytics/app/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/app/data/services/health/rewards_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/steps_service.dart';
import 'package:heliolytics/app/data/services/health/week_summary_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/app/app_update_capabilities_service.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/app/release_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/app/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/app/data/services/workouts/sport_history_storage.dart';
import 'package:heliolytics/app/data/services/workouts/workout_plans_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_session_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_setup_storage.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: HelioColors.systemNavigationBar,
    ),
  );
  await Hive.initFlutter();
  await ensureDailyBundleCacheBox(
    log: (message) => AppLogger.instance.log(message, tag: 'cache'),
  );
  Get.put(
    ConnectivityState(store: await _openSavedCopyStore()),
    permanent: true,
  );

  final container = ProviderContainer(
    overrides: [authKeyStoreProvider.overrideWithValue(SecureKeyStore())],
  );

  await container.read(apiConfigStorageProvider).ensureDevDefaults();

  final auth = container.read(authKeyStorageProvider);
  if (defaultStrapAuthKey.isNotEmpty && !await auth.hasKey()) {
    await auth.save(defaultStrapAuthKey);
  }
  if (defaultStrapMac.isNotEmpty && !await auth.hasMac()) {
    await auth.saveMac(defaultStrapMac);
  }

  Get.put(
    SetupStateService(container, coldStartResume: await strapSetupResume(auth)),
    permanent: true,
  );
  Get.put(container.read(bandAlertsServiceProvider), permanent: true);
  Get.put(container.read(bandSessionServiceProvider), permanent: true);
  Get.put(container.read(strapHealthConfigServiceProvider), permanent: true);
  Get.put(container.read(liveHrServiceProvider), permanent: true);
  Get.put(container.read(syncOrchestratorServiceProvider), permanent: true);
  Get.put(
    FindDeviceService(
      log: (message) => AppLogger.instance.log(message, tag: 'strap'),
    ),
    permanent: true,
  );

  final apiConfig = container.read(apiConfigStorageProvider);
  Get.put(apiConfig, permanent: true);
  Get.put(container.read(dailyBundleCacheStorageProvider), permanent: true);
  Get.put(
    container.read(healthDataRefreshCoordinatorProvider),
    permanent: true,
  );
  Get.put(ApiService(apiConfig), permanent: true);
  Get.put(StrapAlarmService(apiConfig), permanent: true);
  Get.put(StrapUploadQueueService(apiConfig), permanent: true);
  Get.put(StrapActionsBackgroundService(apiConfig), permanent: true);
  Get.put(StrapRestartService(apiConfig), permanent: true);
  Get.put(PhoneSettingsService(), permanent: true);
  Get.put(StrapHrAlertsService(apiConfig), permanent: true);
  Get.put(
    await AfMonitoringService(
      container.read(authKeyStoreProvider),
      container.read(bandSessionServiceProvider),
    ).init(),
    permanent: true,
  );
  Get.put(StrapOffBodyService(apiConfig), permanent: true);
  Get.put(
    PhoneAlertOptionsService(
      Get.find<ApiService>(),
      container.read(authKeyStoreProvider),
    ),
    permanent: true,
  );
  Get.put(DailyMetricsService(apiConfig), permanent: true);
  Get.put(SleepService(apiConfig), permanent: true);
  Get.put(BatteryHistoryService(apiConfig), permanent: true);
  Get.put(StrapBatteryReminderService(apiConfig), permanent: true);
  Get.put(StrapFirmwareService(apiConfig), permanent: true);
  Get.put(WearSegmentsService(apiConfig), permanent: true);
  Get.put(StrapWearContactService(apiConfig), permanent: true);
  Get.put(ActivitiesService(apiConfig), permanent: true);
  Get.put(MetricSeriesService(apiConfig), permanent: true);
  Get.put(YourNormalService(apiConfig), permanent: true);
  Get.put(EnergyService(apiConfig), permanent: true);
  Get.put(StepsService(apiConfig), permanent: true);
  Get.put(WeekSummaryService(apiConfig), permanent: true);
  Get.put(NotesService(apiConfig), permanent: true);
  Get.put(NudgesService(apiConfig), permanent: true);
  Get.put(CheckInsService(apiConfig), permanent: true);
  Get.put(RecoveryTimeService(apiConfig), permanent: true);
  Get.put(
    RecoveryTimeSummaryService(
      recoveryTime: Get.find<RecoveryTimeService>(),
      activities: Get.find<ActivitiesService>(),
    ),
    permanent: true,
  );
  Get.put(GoalsService(apiConfig), permanent: true);
  Get.put(RewardsService(apiConfig), permanent: true);
  Get.put(ReleaseService(apiConfig), permanent: true);
  Get.put(AppUpdateCapabilitiesService(apiConfig), permanent: true);
  Get.put(ExportService(apiConfig), permanent: true);
  Get.put(FeedbackService(apiConfig), permanent: true);
  Get.put(ImportService(apiConfig), permanent: true);
  Get.put(BackupCapabilitiesService(apiConfig), permanent: true);
  Get.put(WorkoutPlansService(apiConfig), permanent: true);
  Get.put(ZeppSignInService(apiConfig), permanent: true);
  Get.put(HealthMetricsService(apiConfig), permanent: true);
  Get.put(
    AllMetricsService(
      dailyMetrics: Get.find<DailyMetricsService>(),
      energy: Get.find<EnergyService>(),
      recoveryTime: Get.find<RecoveryTimeService>(),
      healthMetrics: Get.find<HealthMetricsService>(),
    ),
    permanent: true,
  );
  Get.put(WorkoutSessionService(apiConfig), permanent: true);
  Get.put(
    WorkoutRecorderService(uploader: Get.find<WorkoutSessionService>()),
    permanent: true,
  );
  final profileService = Get.put(
    container.read(profileServiceProvider),
    permanent: true,
  );
  // A profile saved in setup before Cloud API was set never reached the
  // server; send the phone copy once per start when the API is set.
  if (await apiConfig.isConfigured()) {
    unawaited(profileService.uploadPhoneProfile());
  }
  Get.put(container.read(userProfileStorageProvider), permanent: true);
  Get.put(await AppVersionService().init(), permanent: true);
  Get.put(container.read(sportHistoryStorageProvider), permanent: true);
  Get.put(
    WorkoutSetupStorage(container.read(authKeyStoreProvider)),
    permanent: true,
  );
  Get.put(
    await WindDownReminderStorage(container.read(authKeyStoreProvider)).init(),
    permanent: true,
  );
  Get.put(
    await BackupSettingsStorage(container.read(authKeyStoreProvider)).init(),
    permanent: true,
  );
  Get.put(
    await WakeBuzzStorage(container.read(authKeyStoreProvider)).init(),
    permanent: true,
  );
  Get.put(
    await TodayLayoutStorage(container.read(authKeyStoreProvider)).init(),
    permanent: true,
  );
  Get.put(
    await UpdateCheckStorage(container.read(authKeyStoreProvider)).init(),
    permanent: true,
  );
  Get.put(
    await CheckInPendingStorage(container.read(authKeyStoreProvider)).init(),
    permanent: true,
  );
  Get.put(
    await FeedbackPendingStorage(container.read(authKeyStoreProvider)).init(),
    permanent: true,
  );
  Get.put(
    await BadgeSeenStorage(container.read(authKeyStoreProvider)).init(),
    permanent: true,
  );
  Get.put(
    await ThemeService(container.read(authKeyStoreProvider)).init(),
    permanent: true,
  );
  Get.put(
    await NumberStyleStorage(container.read(authKeyStoreProvider)).init(),
    permanent: true,
  );
  Get.put(container.read(authKeyStorageProvider), permanent: true);
  Get.put(apiConfig, permanent: true);
  Get.put<SetupPermissions>(const PlatformSetupPermissions(), permanent: true);
  Get.put<NotificationPermission>(
    const PlatformNotificationPermission(),
    permanent: true,
  );

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const HeliolyticsApp(),
    ),
  );
}

/// The Hive box that keeps the last good reply for every API GET. A box that
/// cannot open leaves the cache empty, so reads go to the network as before.
Future<HiveCacheStore> _openSavedCopyStore() async {
  final documents = await getApplicationDocumentsDirectory();
  final store = HiveCacheStore('${documents.path}/saved_copies');
  try {
    await store.openBox();
  } catch (error) {
    AppLogger.instance.log(
      'Saved copies cache unavailable: $error',
      tag: 'cache',
    );
  }
  return store;
}

/// The light and dark themes the app runs under.
///
/// The app and its theme test read this one place, so the test pumps the same
/// themes the phone uses.
({ThemeData light, ThemeData dark}) buildAppThemes() => (
  light: tdTheme(TdMode.light, TdDayState.on),
  dark: tdTheme(TdMode.dark, TdDayState.on),
);

/// The app root with the phone's themes and the stored appearance mode.
///
/// [home] replaces the route table for tests that only need the theme.
GetMaterialApp buildApp({required ThemeMode themeMode, Widget? home}) {
  final themes = buildAppThemes();
  return GetMaterialApp(
    title: 'Heliolytics',
    debugShowCheckedModeBanner: false,
    theme: themes.light,
    darkTheme: themes.dark,
    themeMode: themeMode,
    home: home,
    initialRoute: home == null ? AppPages.initial : null,
    getPages: home == null ? AppPages.pages : null,
  );
}

class HeliolyticsApp extends StatelessWidget {
  const HeliolyticsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() => buildApp(themeMode: Get.find<ThemeService>().mode.value));
  }
}
