import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http_cache_hive_store/http_cache_hive_store.dart';
import 'package:path_provider/path_provider.dart';

import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/ask_service.dart';
import 'package:heliolytics/data/services/ai/briefs_service.dart';
import 'package:heliolytics/data/services/ai/journal_service.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/data/services/storage/journal_draft_storage.dart';
import 'package:heliolytics/data/services/storage/number_style_storage.dart';
import 'package:heliolytics/data/services/storage/battery_reminder_storage.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/strap/battery/low_battery_notifier.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/storage/sync_clocks_storage.dart';
import 'package:heliolytics/data/services/storage/sync_kinds_storage.dart';
import 'package:heliolytics/data/services/storage/theme_service.dart';
import 'package:heliolytics/data/services/storage/today_layout_storage.dart';
import 'package:heliolytics/data/services/storage/upload_retry_storage.dart';
import 'package:heliolytics/data/services/storage/update_check_storage.dart';
import 'package:heliolytics/data/services/storage/upload_preferences_storage.dart';
import 'package:heliolytics/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/data/services/strap/actions/strap_background_link_service.dart';
import 'package:heliolytics/data/services/phone/phone_settings_service.dart';
import 'package:heliolytics/data/services/strap/actions/strap_restart_service.dart';
import 'package:heliolytics/data/services/strap/alarms/strap_alarm_service.dart';
import 'package:heliolytics/data/services/strap/af_monitoring/af_monitoring_service.dart';
import 'package:heliolytics/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/data/services/strap/profile/strap_profile_service.dart';
import 'package:heliolytics/data/services/notifications/off_body_notifier.dart';
import 'package:heliolytics/data/services/notifications/phone_reminders_service.dart';
import 'package:heliolytics/data/services/notifications/reminder_scheduler.dart';
import 'package:heliolytics/data/services/strap/wear/wear_transition_log.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/strap_state_cleaner.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/data/services/strap/link/band_session.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_app_patterns_storage.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_call_pattern_storage.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_prefs_storage.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_preferences_storage.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/sync/pending_upload_store.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_service.dart';
import 'package:heliolytics/data/services/strap/phone_alert_options_service.dart';
import 'package:heliolytics/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/data/services/sync/upload_network_gate.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/middlewares/setup_gate_middleware.dart';
import 'package:heliolytics/routes/notification_tap.dart';
import 'package:heliolytics/routes/usage_observer.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/battery/battery_history_service.dart';
import 'package:heliolytics/data/services/strap/wear/wear_segments_service.dart';
import 'package:heliolytics/data/services/notifications/health_event_notifier.dart';
import 'package:heliolytics/data/services/notifications/notification_response.dart';
import 'package:heliolytics/data/services/strap/health_events/strap_health_event_service.dart';
import 'package:heliolytics/data/services/strap/health_events/strap_health_event_storage.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';
import 'package:heliolytics/data/services/strap/workout/strap_workout_service.dart';
import 'package:heliolytics/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/data/services/strap/firmware/strap_firmware_service.dart';
import 'package:heliolytics/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/core/secure_store/secure_key_store.dart';
import 'package:heliolytics/data/services/health/cache_box_bootstrap.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/api/api_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/api/server_sign_in.dart';
import 'package:heliolytics/core/build_config.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/health/all_metrics_service.dart';
import 'package:heliolytics/data/services/health/daily_bundle_cache_storage.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/goals_service.dart';
import 'package:heliolytics/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/recovery_time_service.dart';
import 'package:heliolytics/data/services/health/recovery_time_summary_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/steps_service.dart';
import 'package:heliolytics/data/services/health/today_cards_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/health/week_summary_service.dart';
import 'package:heliolytics/data/services/health/your_normal_service.dart';
import 'package:heliolytics/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/app/app_update_service.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/core/lifecycle/first_shown.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/app/usage_service.dart';
import 'package:heliolytics/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/data/services/notifications/wind_down_delivery_service.dart';
import 'package:heliolytics/data/services/workouts/route_location_storage.dart';
import 'package:heliolytics/data/services/workouts/workout_keep_alive.dart';
import 'package:heliolytics/data/services/workouts/sport_history_storage.dart';
import 'package:heliolytics/data/services/workouts/workout_live_glance.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/workouts/workout_hr_buzz_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/data/services/workouts/workout_session_storage.dart';
import 'package:heliolytics/data/services/workouts/workout_session_service.dart';
import 'package:heliolytics/data/services/workouts/workout_setup_storage.dart';

/// What `StrapEngine` passes when Android starts the app without a screen.
const String _backgroundStartArg = 'background';

Future<void> main([List<String> args = const <String>[]]) async {
  WidgetsFlutterBinding.ensureInitialized();
  final inBackground = args.contains(_backgroundStartArg);
  final shown = inBackground ? firstShown() : Future<void>.value();
  await Hive.initFlutter();
  await ensureDailyBundleCacheBox(
    log: (message) => AppLogger.instance.log(message, tag: 'cache'),
  );
  await _openWorkoutSessionBox();
  Get.put(
    ConnectivityState(
      store: await _openSavedCopyStore(),
      check: Connectivity().checkConnectivity,
      changes: Connectivity().onConnectivityChanged,
    ),
    permanent: true,
  );

  // Secrets (server token, strap key and address) stay in secure storage; every other
  // setting loads once here and is then read without waiting.
  final store = SecureKeyStore();
  final server = demoMode
      ? ServerConnection(
          origin: Uri.https('demo.invalid'),
          serverId: 'demo',
          token: 'demo',
        )
      : await ServerConnection.load(store);
  Get.put(server, permanent: true);
  final settings = await SettingsStore.open();
  final auth = AuthKeyStorage(store: store, settings: settings);

  final band = BandSessionService(
    session: BandSession(),
    auth: auth,
    radio: const PlatformBandRadio(),
    scanner: const PlatformBandScanner(),
  );
  final userProfile = UserProfileStorage(settings);
  Get.put(
    SetupStateService(
      server: server,
      profiles: userProfile,
      auth: auth,
      band: band,
      strapState: StrapStateCleaner(
        auth: auth,
        kinds: SyncKindsStorage(settings),
        clocks: SyncClocksStorage(settings),
        battery: Get.find<StrapBatteryReminderService>,
        offBody: Get.find<StrapOffBodyService>,
        detection: Get.find<StrapDetectionService>,
        healthEvents: Get.find<StrapHealthEventService>,
        reminders: Get.find<PhoneRemindersService>,
        backgroundLink: Get.find<StrapBackgroundLinkService>,
      ),
      onboardingDone: await userProfile.isOnboardingComplete(),
      hasKey: await readHasKeyAtBoot(auth),
      coldStartResume: await strapSetupResume(auth),
    ),
    permanent: true,
  );
  final phoneAlertOptions = Get.put(
    PhoneAlertOptionsService(settings),
    permanent: true,
  );
  final bandAlerts = Get.put(
    BandAlertsService(
      band: band,
      prefs: BandAlertsPrefsStorage(settings),
      appPatterns: BandAlertsAppPatterns(
        BandAlertsAppPatternsStorage(settings),
        fallback: () => phoneAlertOptions.current.appBuzz?.pattern,
      ),
      phoneOptions: phoneAlertOptions,
      callPattern: BandAlertsCallPattern(
        BandAlertsCallPatternStorage(settings),
      ),
    ),
    permanent: true,
  );
  Get.put(band, permanent: true);
  final strapHealthConfig = Get.put(
    StrapHealthConfigService(
      band: band,
      preferences: StrapHealthPreferencesStorage(settings),
    ),
    permanent: true,
  );
  Get.put(LiveHrService(band: band), permanent: true);
  final dailyBundleCache = Get.put(DailyBundleCacheStorage(), permanent: true);
  final syncService = SyncService(server);
  final uploadPreferences = Get.put(
    UploadPreferencesStorage(settings),
    permanent: true,
  );
  final uploadGate = Get.put(
    UploadNetworkGate(preferences: uploadPreferences),
    permanent: true,
  );
  final syncOrchestrator = Get.put(
    SyncOrchestratorService(
      band: band,
      auth: auth,
      kindsStorage: SyncKindsStorage(settings),
      clocksStorage: SyncClocksStorage(settings),
      retryStorage: UploadRetryStorage(settings),
      reconcileWithinSession: strapHealthConfig.reconcileWithinSession,
      fetchCoverage: syncService.fetchCoverage,
      repository: () => syncService,
      afterUpload: dailyBundleCache.markAllStale,
      pendingStore: FilePendingUploadStore(
        metadata: store,
        baseDirectory: getApplicationSupportDirectory,
      ),
      uploadGate: uploadGate,
      alerts: bandAlerts,
    ),
    permanent: true,
  );
  // An upload frozen before the last restart is waiting again from here on.
  unawaited(syncOrchestrator.restorePending());
  Get.put(
    FindDeviceService(
      log: (message) => AppLogger.instance.log(message, tag: 'strap'),
      band: band,
    ),
    permanent: true,
  );

  Get.put(TodayDayKeyService(), permanent: true);
  Get.put(ApiService(server), permanent: true);
  Get.put(StrapAlarmService(band: band), permanent: true);
  final backgroundLink = Get.put(
    StrapBackgroundLinkService(
      band: band,
      alerts: bandAlerts,
      settings: settings,
    ),
    permanent: true,
  );
  Get.put(
    StrapRestartService(
      band: band,
      log: (message) => AppLogger.instance.log(message, tag: 'strap'),
    ),
    permanent: true,
  );
  final phone = Get.put(PhoneSettingsService(), permanent: true);
  Get.put(ServerSignIn(server, deviceName: phone.model), permanent: true);
  Get.put(AfMonitoringService(settings, band), permanent: true);
  Get.put(StrapDetectionService(settings, band), permanent: true);
  Get.put(
    StrapHealthSettingsService(
      band: band,
      preferences: StrapHealthPreferencesStorage(settings),
    ),
    permanent: true,
  );
  final reminders = ReminderScheduler(store: settings);
  Get.put(
    StrapOffBodyService(
      band: band,
      store: settings,
      transitions: WearTransitionLog(settings),
      notifier: LocalOffBodyNotifier(reminders),
    ),
    permanent: true,
  );
  Get.put(
    StrapHealthEventService(
      band: band,
      storage: StrapHealthEventStorage(),
      notifier: LocalHealthEventNotifier(),
    ),
    permanent: true,
  );
  Get.put(DailyMetricsService(server), permanent: true);
  Get.put(SleepService(server), permanent: true);
  Get.put(BatteryHistoryService(server), permanent: true);
  setNotificationTapHandler(openNotification);
  final lowBattery = LocalLowBatteryNotifier();
  await lowBattery.initialize();
  final batteryReminder = StrapBatteryReminderService(
    server,
    episodes: BatteryReminderStorage(settings),
    notifier: lowBattery,
  );
  Get.put(batteryReminder, permanent: true);
  ever(band.batteryStatus, (status) async {
    final mac = await auth.readMac();
    if (status == null || mac == null) return;
    await batteryReminder.observe(
      mac,
      level: status.level,
      charging: status.chargeState == null ? null : status.isCharging,
      observedAt: DateTime.now(),
    );
  });
  Get.put(StrapFirmwareService(server), permanent: true);
  Get.put(WearSegmentsService(server), permanent: true);
  Get.put(ActivitiesService(server), permanent: true);
  Get.put(MetricSeriesService(server), permanent: true);
  Get.put(YourNormalService(server), permanent: true);
  Get.put(StepsService(server), permanent: true);
  Get.put(WeekSummaryService(server), permanent: true);
  Get.put(NotesService(server), permanent: true);
  Get.put(CheckInsService(server), permanent: true);
  Get.put(BriefsService(server), permanent: true);
  Get.put(JournalService(server), permanent: true);
  Get.put(RecoveryTimeService(server), permanent: true);
  Get.put(
    RecoveryTimeSummaryService(
      recoveryTime: Get.find<RecoveryTimeService>(),
      activities: Get.find<ActivitiesService>(),
    ),
    permanent: true,
  );
  Get.put(GoalsService(server), permanent: true);
  Get.put(AskService(server), permanent: true);
  final aiSettings = Get.put(AiSettingsService(server), permanent: true);
  Get.put(
    ChatGptSignInService(ai: aiSettings, settings: settings),
    permanent: true,
  );
  Get.put(ZeppSignInService(server), permanent: true);
  Get.put(HealthMetricsService(server), permanent: true);
  Get.put(
    AllMetricsService(
      dailyMetrics: Get.find<DailyMetricsService>(),
      recoveryTime: Get.find<RecoveryTimeService>(),
      healthMetrics: Get.find<HealthMetricsService>(),
    ),
    permanent: true,
  );
  Get.put(
    TrendsService(
      dailyMetrics: Get.find<DailyMetricsService>(),
      series: Get.find<MetricSeriesService>(),
      sleep: Get.find<SleepService>(),
      activities: Get.find<ActivitiesService>(),
    ),
    permanent: true,
  );
  Get.put(
    TodayCardsService(
      notes: Get.find<NotesService>(),
      steps: Get.find<StepsService>(),
      week: Get.find<WeekSummaryService>(),
      trends: Get.find<TrendsService>(),
      normal: Get.find<YourNormalService>(),
      wear: Get.find<WearSegmentsService>(),
    ),
    permanent: true,
  );
  Get.put(WorkoutSessionService(server), permanent: true);
  final profileService = Get.put(
    ProfileService(server, phone: userProfile),
    permanent: true,
  );
  final hrZones = Get.put(
    HrZonesService(
      api: Get.find<ApiService>(),
      profile: profileService,
      settings: settings,
    ),
    permanent: true,
  );
  Get.put<WorkoutLiveGlanceService>(LocalWorkoutGlance(), permanent: true);
  final recorder = Get.put(
    WorkoutRecorderService(
      uploader: Get.find<WorkoutSessionService>(),
      hrZones: hrZones,
      storage: WorkoutSessionStorage(),
      liveHr: Get.find<LiveHrService>(),
      profile: profileService,
      connectivity: Get.find<ConnectivityState>(),
      activities: Get.find<ActivitiesService>(),
      keepRunning: setWorkoutActive,
    ),
    permanent: true,
  );
  Get.put(
    StrapProfileService(band: band, profile: profileService, store: settings),
    permanent: true,
  );
  final strapWorkout = Get.put(
    StrapWorkoutService(
      band: band,
      store: settings,
      recording: recorder.recording,
    ),
    permanent: true,
  );
  // A workout the app was killed in the middle of comes back, and workouts
  // the server never got are sent again. It waits for a screen: restoring can
  // ask for the location and notification permissions.
  unawaited(
    shown.then((_) => recorder.restore()).whenComplete(strapWorkout.endOrphans),
  );
  // An edit the server never accepted is sent again, as is the phone copy to
  // a server that has no profile.
  unawaited(profileService.uploadPhoneProfile());
  ever(Get.find<ConnectivityState>().offline, (offline) {
    if (!offline) unawaited(profileService.uploadPhoneProfile());
  });
  Get.put(userProfile, permanent: true);
  Get.put(await AppVersionService().init(), permanent: true);
  final usage = Get.put(
    UsageService(
      settings: settings,
      version: Get.find<AppVersionService>(),
      androidVersion: phone.androidVersion,
    ),
    permanent: true,
  );
  AppLogger.instance.onUncaught = usage.uncaughtError;
  ever(syncOrchestrator.run, (run) {
    if (run.hasEnded) usage.syncEnded(run.outcome!);
  });
  Get.put(SportHistoryStorage(settings), permanent: true);
  final workoutSetups = Get.put(WorkoutSetupStorage(settings), permanent: true);
  Get.put(
    WorkoutHrBuzzService(
      band: band,
      live: Get.find<LiveHrService>().state,
      recording: recorder.recording,
      setups: workoutSetups,
    ),
    permanent: true,
  );
  Get.put(WindDownReminderStorage(settings), permanent: true);
  Get.put(WakeBuzzStorage(settings), permanent: true);
  Get.put(TodayLayoutStorage(settings), permanent: true);
  final updateChecks = Get.put(UpdateCheckStorage(settings), permanent: true);
  final releases = Get.put(
    ReleaseService(
      storage: updateChecks,
      version: Get.find<AppVersionService>(),
      enabled: !demoMode,
    ),
    permanent: true,
  );
  final appUpdates = Get.put(AppUpdateService(), permanent: true);
  unawaited(appUpdates.clear());
  unawaited(shown.then((_) => releases.checkIfDue()));
  Get.put(CheckInPendingStorage(settings), permanent: true);
  Get.put(JournalDraftStorage(settings, server), permanent: true);
  Get.put(RouteLocationStorage(settings), permanent: true);
  Get.put(ThemeService(settings), permanent: true);
  Get.put(NumberStyleStorage(settings), permanent: true);
  // The units, clock and week start start from the phone copy; the profile
  // read then brings them up to date.
  final displayPrefs = Get.put(
    DisplayPrefsService(settings, profile: profileService),
    permanent: true,
  );
  unawaited(displayPrefs.refresh());
  Get.put(auth, permanent: true);
  Get.put<SetupPermissions>(const PlatformSetupPermissions(), permanent: true);
  Get.put<NotificationPermission>(
    const PlatformNotificationPermission(),
    permanent: true,
  );
  // The wind-down reminder's phone notification and strap alarm are set from
  // the plan at every start and on every plan or switch change.
  final windDown = Get.put(
    WindDownDeliveryService(
      sleep: Get.find<SleepService>(),
      settings: Get.find<WindDownReminderStorage>(),
      notifications: Get.find<NotificationPermission>(),
      alarms: Get.find<StrapAlarmService>(),
    ),
    permanent: true,
  );
  unawaited(windDown.start());
  final phoneReminders = Get.put(
    PhoneRemindersService(
      reminders: reminders,
      store: settings,
      clocks: SyncClocksStorage(settings),
      pending: Get.find<CheckInPendingStorage>(),
      checkIns: Get.find<CheckInsService>(),
      sleep: Get.find<SleepService>(),
      onboarded: () => Get.find<SetupStateService>().onboardingDone.value,
      changes: [
        Get.find<SetupStateService>().onboardingDone.stream,
        syncOrchestrator.lastSyncDone.stream,
        Get.find<SleepService>().changes,
        Get.find<TodayDayKeyService>().today.stream,
      ],
    ),
    permanent: true,
  );
  unawaited(phoneReminders.start());

  ever(server.status, (status) {
    if (status != ServerStatus.signedIn) return _openSignIn();
    unawaited(profileService.uploadPhoneProfile());
    unawaited(displayPrefs.refresh());
    unawaited(recorder.retryPending());
    if (syncOrchestrator.hasPendingUpload) {
      unawaited(syncOrchestrator.retryLastUpload());
    }
  });
  // A background start has no screen: the live-only reads stay off, and this
  // runs before the Android side's connect request so it cannot cancel it.
  if (inBackground) await band.onAppPaused();
  backgroundLink.start();
  if (inBackground) {
    await shown;
    unawaited(band.onAppResumed());
  } else if (!await band.isConnectHeld()) {
    bandAlerts.start();
  }
  SystemChrome.setSystemUIOverlayStyle(
    SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: TdColors.darkOn.bg,
    ),
  );
  runApp(const HeliolyticsApp());
  if (server.status.value == ServerStatus.signedOut) _openSignIn();
  unawaited(
    openNotificationThatStartedTheApp(FlutterLocalNotificationsPlugin()),
  );
}

/// Opens the sign-in page over what is on screen; Back leaves it and the app
/// keeps working with saved data.
void _openSignIn() => WidgetsBinding.instance.addPostFrameCallback((_) {
  if (Get.find<SetupStateService>().onboardingDone.value) {
    unawaited(Get.toNamed<void>(Routes.server));
  }
});

/// The Hive box that keeps the last good reply for every API GET. A box that
/// cannot open leaves the cache empty, so reads go to the network as before.
/// Opens the box that keeps a running workout across a kill. A box that will
/// not open leaves workouts unsaved on the phone, never a failed start.
Future<void> _openWorkoutSessionBox() async {
  try {
    await Hive.openBox<String>(workoutSessionBoxName);
  } catch (error) {
    AppLogger.instance.log(
      'Workout session box unavailable: $error',
      tag: 'cache',
    );
  }
}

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
    builder: (context, child) => DefaultTextHeightBehavior(
      textHeightBehavior: const TextHeightBehavior(
        leadingDistribution: TextLeadingDistribution.even,
      ),
      child: TdTapScope(child: child!),
    ),
    theme: themes.light,
    darkTheme: themes.dark,
    themeMode: themeMode,
    home: home,
    initialRoute: home == null ? AppPages.initial : null,
    getPages: home == null ? AppPages.pages : null,
    navigatorObservers: [
      if (home == null) UsageObserver(Get.find<UsageService>()),
    ],
  );
}

class HeliolyticsApp extends StatelessWidget {
  const HeliolyticsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return Obx(() => buildApp(themeMode: Get.find<ThemeService>().mode.value));
  }
}
