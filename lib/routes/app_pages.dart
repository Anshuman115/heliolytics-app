import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:heliolytics/modules/shell/bindings/shell_binding.dart';
import 'package:heliolytics/modules/shell/views/helio_shell.dart';
import 'package:heliolytics/modules/band_alert_patterns/bindings/band_alert_patterns_binding.dart';
import 'package:heliolytics/modules/band_alert_patterns/views/band_alert_patterns_view.dart';
import 'package:heliolytics/modules/band_alerts/bindings/band_alerts_binding.dart';
import 'package:heliolytics/modules/band_alerts/views/allowed_apps_view.dart';
import 'package:heliolytics/modules/band_alerts/views/band_alerts_view.dart';
import 'package:heliolytics/modules/data_dump/bindings/data_dump_binding.dart';
import 'package:heliolytics/modules/data_dump/views/data_dump_view.dart';
import 'package:heliolytics/modules/setup/bindings/bluetooth_binding.dart';
import 'package:heliolytics/modules/setup/bindings/connect_binding.dart';
import 'package:heliolytics/modules/setup/bindings/find_strap_binding.dart';
import 'package:heliolytics/modules/setup/bindings/first_sync_binding.dart';
import 'package:heliolytics/modules/setup/bindings/permission_binding.dart';
import 'package:heliolytics/modules/setup/bindings/setup_binding.dart';
import 'package:heliolytics/modules/setup/views/about_you_view.dart';
import 'package:heliolytics/modules/setup/views/auth_key_view.dart';
import 'package:heliolytics/modules/setup/views/bluetooth_view.dart';
import 'package:heliolytics/modules/setup/views/connect_view.dart';
import 'package:heliolytics/modules/setup/views/find_strap_view.dart';
import 'package:heliolytics/modules/setup/views/sync_interrupted_view.dart';
import 'package:heliolytics/modules/setup/bindings/sync_interrupted_binding.dart';
import 'package:heliolytics/modules/setup/views/first_sync_view.dart';
import 'package:heliolytics/modules/setup/views/permission_view.dart';
import 'package:heliolytics/modules/setup/views/welcome_view.dart';
import 'package:heliolytics/modules/about/bindings/about_binding.dart';
import 'package:heliolytics/modules/about/views/about_view.dart';
import 'package:heliolytics/modules/diagnostics/bindings/diagnostics_binding.dart';
import 'package:heliolytics/modules/diagnostics/bindings/logs_binding.dart';
import 'package:heliolytics/modules/diagnostics/views/diagnostics_view.dart';
import 'package:heliolytics/modules/diagnostics/views/logs_view.dart';
import 'package:heliolytics/modules/activity/bindings/activity_binding.dart';
import 'package:heliolytics/modules/activity/views/activity_view.dart';
import 'package:heliolytics/modules/day/bindings/day_binding.dart';
import 'package:heliolytics/modules/day/views/day_view.dart';
import 'package:heliolytics/modules/body/bindings/body_binding.dart';
import 'package:heliolytics/modules/body/views/body_view.dart';
import 'package:heliolytics/modules/profile_edit/bindings/profile_edit_binding.dart';
import 'package:heliolytics/modules/profile_edit/views/profile_edit_view.dart';
import 'package:heliolytics/modules/profile_extras/bindings/profile_extras_binding.dart';
import 'package:heliolytics/modules/profile_extras/views/profile_extras_view.dart';
import 'package:heliolytics/modules/auth_key/bindings/auth_key_binding.dart';
import 'package:heliolytics/modules/auth_key/views/auth_key_settings_view.dart';
import 'package:heliolytics/modules/settings_hub/bindings/settings_hub_binding.dart';
import 'package:heliolytics/modules/settings_hub/views/settings_hub_view.dart';
import 'package:heliolytics/modules/preferences/bindings/preferences_binding.dart';
import 'package:heliolytics/modules/preferences/views/preferences_view.dart';
import 'package:heliolytics/modules/appearance/bindings/appearance_binding.dart';
import 'package:heliolytics/modules/appearance/views/appearance_view.dart';
import 'package:heliolytics/modules/hrv_detail/bindings/hrv_detail_binding.dart';
import 'package:heliolytics/modules/hrv_detail/views/hrv_detail_view.dart';
import 'package:heliolytics/modules/backup/bindings/backup_binding.dart';
import 'package:heliolytics/modules/backup/views/backup_view.dart';
import 'package:heliolytics/modules/data_export/bindings/data_export_binding.dart';
import 'package:heliolytics/modules/data_export/views/data_export_view.dart';
import 'package:heliolytics/modules/help/bindings/help_binding.dart';
import 'package:heliolytics/modules/help/views/help_view.dart';
import 'package:heliolytics/modules/updates/bindings/updates_binding.dart';
import 'package:heliolytics/modules/updates/views/updates_view.dart';
import 'package:heliolytics/modules/night/bindings/night_binding.dart';
import 'package:heliolytics/modules/night/views/night_view.dart';
import 'package:heliolytics/modules/recovery/bindings/recovery_binding.dart';
import 'package:heliolytics/modules/recovery/views/recovery_view.dart';
import 'package:heliolytics/modules/strap/bindings/strap_binding.dart';
import 'package:heliolytics/modules/strap/views/strap_view.dart';
import 'package:heliolytics/modules/strap_workout_detection/bindings/strap_workout_detection_binding.dart';
import 'package:heliolytics/modules/strap_workout_detection/views/strap_workout_detection_view.dart';
import 'package:heliolytics/modules/sync_kinds/bindings/sync_kinds_binding.dart';
import 'package:heliolytics/modules/strap_battery/bindings/strap_battery_binding.dart';
import 'package:heliolytics/modules/strap_battery/views/strap_battery_view.dart';
import 'package:heliolytics/modules/strap_actions/bindings/strap_actions_binding.dart';
import 'package:heliolytics/modules/strap_actions/views/strap_actions_view.dart';
import 'package:heliolytics/modules/upload_queue/bindings/upload_queue_binding.dart';
import 'package:heliolytics/modules/upload_queue/views/upload_queue_view.dart';
import 'package:heliolytics/modules/strap_alarms/bindings/strap_alarms_binding.dart';
import 'package:heliolytics/modules/strap_alarms/views/strap_alarms_view.dart';
import 'package:heliolytics/modules/strap_wear/bindings/strap_wear_binding.dart';
import 'package:heliolytics/modules/strap_wear/views/strap_wear_view.dart';
import 'package:heliolytics/modules/strap_hr_alerts/bindings/strap_hr_alerts_binding.dart';
import 'package:heliolytics/modules/strap_hr_alerts/views/strap_hr_alerts_view.dart';
import 'package:heliolytics/modules/manage_strap/bindings/manage_strap_binding.dart';
import 'package:heliolytics/modules/manage_strap/views/manage_strap_view.dart';
import 'package:heliolytics/modules/strap_off_body/bindings/strap_off_body_binding.dart';
import 'package:heliolytics/modules/strap_off_body/views/strap_off_body_view.dart';
import 'package:heliolytics/modules/sync_kinds/views/sync_kinds_view.dart';
import 'package:heliolytics/modules/zepp_sign_in/bindings/zepp_sign_in_binding.dart';
import 'package:heliolytics/modules/zepp_sign_in/views/zepp_sign_in_view.dart';
import 'package:heliolytics/modules/phone_alert_options/bindings/phone_alert_options_binding.dart';
import 'package:heliolytics/modules/phone_alert_options/views/phone_alert_options_view.dart';
import 'package:heliolytics/modules/phone_alert_options/views/call_buzz_view.dart';
import 'package:heliolytics/modules/phone_alert_options/views/buzz_patterns_view.dart';
import 'package:heliolytics/modules/sleep_plan/bindings/sleep_plan_binding.dart';
import 'package:heliolytics/modules/sleep_plan/bindings/wake_buzz_binding.dart';
import 'package:heliolytics/modules/sleep_plan/bindings/wind_down_reminder_binding.dart';
import 'package:heliolytics/modules/sleep_plan/bindings/morning_summary_binding.dart';
import 'package:heliolytics/modules/sleep_plan/bindings/sleep_goal_binding.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_plan_view.dart';
import 'package:heliolytics/modules/sleep_plan/views/wake_buzz_view.dart';
import 'package:heliolytics/modules/sleep_plan/views/wind_down_reminder_view.dart';
import 'package:heliolytics/modules/sleep_plan/views/morning_summary_view.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_goal_view.dart';
import 'package:heliolytics/modules/sleep_score/bindings/sleep_score_binding.dart';
import 'package:heliolytics/modules/sleep_score/views/sleep_score_view.dart';
import 'package:heliolytics/modules/stress/bindings/stress_binding.dart';
import 'package:heliolytics/modules/stress/views/stress_view.dart';
import 'package:heliolytics/modules/all_metrics/bindings/all_metrics_binding.dart';
import 'package:heliolytics/modules/all_metrics/views/all_metrics_view.dart';
import 'package:heliolytics/modules/today/bindings/your_week_binding.dart';
import 'package:heliolytics/modules/today/views/your_week_view.dart';
import 'package:heliolytics/modules/edit_today/bindings/edit_today_binding.dart';
import 'package:heliolytics/modules/edit_today/views/edit_today_view.dart';
import 'package:heliolytics/modules/goals/bindings/badges_binding.dart';
import 'package:heliolytics/modules/goals/bindings/goals_and_bests_binding.dart';
import 'package:heliolytics/modules/goals/bindings/goals_binding.dart';
import 'package:heliolytics/modules/goals/views/badges_view.dart';
import 'package:heliolytics/modules/goals/views/goals_and_bests_view.dart';
import 'package:heliolytics/modules/goals/views/goals_view.dart';
import 'package:heliolytics/modules/health_metrics/bindings/active_minutes_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/energy_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/floors_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/habit_age_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/heart_points_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/on_your_feet_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/compare_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/regularity_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/time_to_recover_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/distance_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/night_vitals_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/recovery_contributors_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/breathing_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/vo2_max_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/steps_binding.dart';
import 'package:heliolytics/modules/health_metrics/bindings/your_normal_binding.dart';
import 'package:heliolytics/modules/health_metrics/views/active_minutes_view.dart';
import 'package:heliolytics/modules/health_metrics/views/energy_view.dart';
import 'package:heliolytics/modules/health_metrics/views/floors_view.dart';
import 'package:heliolytics/modules/health_metrics/views/habit_age_view.dart';
import 'package:heliolytics/modules/health_metrics/views/heart_points_view.dart';
import 'package:heliolytics/modules/health_metrics/views/on_your_feet_view.dart';
import 'package:heliolytics/modules/health_metrics/views/compare_view.dart';
import 'package:heliolytics/modules/health_metrics/views/regularity_view.dart';
import 'package:heliolytics/modules/health_metrics/views/time_to_recover_view.dart';
import 'package:heliolytics/modules/health_metrics/views/distance_view.dart';
import 'package:heliolytics/modules/health_metrics/views/night_vitals_view.dart';
import 'package:heliolytics/modules/health_metrics/views/recovery_contributors_view.dart';
import 'package:heliolytics/modules/health_metrics/views/vo2_max_view.dart';
import 'package:heliolytics/modules/health_metrics/views/steps_view.dart';
import 'package:heliolytics/modules/health_metrics/views/breathing_view.dart';
import 'package:heliolytics/modules/health_metrics/views/your_normal_view.dart';
import 'package:heliolytics/modules/all_workouts/bindings/all_workouts_binding.dart';
import 'package:heliolytics/modules/all_workouts/views/all_workouts_view.dart';
import 'package:heliolytics/modules/edit_workout/bindings/edit_workout_binding.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_view.dart';
import 'package:heliolytics/modules/workouts/bindings/live_distance_binding.dart';
import 'package:heliolytics/modules/workouts/bindings/live_modes_binding.dart';
import 'package:heliolytics/modules/workouts/bindings/ready_binding.dart';
import 'package:heliolytics/modules/workouts/bindings/sport_chooser_binding.dart';
import 'package:heliolytics/modules/workouts/bindings/workout_summary_binding.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_view.dart';
import 'package:heliolytics/modules/workouts/views/live_modes_view.dart';
import 'package:heliolytics/modules/workouts/views/ready_view.dart';
import 'package:heliolytics/modules/workouts/views/sport_chooser_view.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_view.dart';
import 'package:heliolytics/modules/hr_zones/bindings/hr_zones_binding.dart';
import 'package:heliolytics/modules/hr_zones/views/hr_zones_view.dart';
import 'package:heliolytics/modules/sleep_edit/bindings/adjust_sleep_binding.dart';
import 'package:heliolytics/modules/sleep_edit/bindings/delete_sleep_binding.dart';
import 'package:heliolytics/modules/sleep_edit/views/adjust_sleep_view.dart';
import 'package:heliolytics/modules/sleep_edit/views/delete_sleep_view.dart';
import 'package:heliolytics/modules/sleep_edit/views/deleted_sleep_view.dart';
import 'package:heliolytics/modules/server/bindings/server_binding.dart';
import 'package:heliolytics/modules/server/views/server_view.dart';
import 'package:heliolytics/routes/middlewares/route_params_middleware.dart';
import 'package:heliolytics/routes/middlewares/setup_gate_middleware.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/release_hidden.dart';

abstract final class AppPages {
  static const initial = Routes.home;

  /// The routes the app registers: every page, less the ones [releaseHidden]
  /// drops from a release build.
  static final List<GetPage<void>> pages = visiblePages();

  /// [_all] without the pages [releaseHidden] hides right now.
  static List<GetPage<void>> visiblePages() => [
    for (final page in _all)
      if (!releaseHidden(page.name)) page,
  ];

  static final List<GetPage<void>> _all = [
    _page(Routes.auth, () => const AuthKeyView(), binding: AuthKeyBinding()),
    _page(Routes.intro, () => const WelcomeView(), binding: SetupBinding()),
    _page(
      Routes.profileEdit,
      () => const ProfileEditView(),
      binding: ProfileEditBinding(),
    ),
    _page(
      Routes.profileExtras,
      () => const ProfileExtrasView(),
      binding: ProfileExtrasBinding(),
    ),
    _page(Routes.strap, () => const StrapView(), binding: StrapBinding()),
    _page(
      Routes.syncKinds,
      () => const SyncKindsView(),
      binding: SyncKindsBinding(),
    ),
    _page(
      Routes.zeppSignIn,
      () => const ZeppSignInView(),
      binding: ZeppSignInBinding(),
    ),
    _page(
      Routes.bandAlerts,
      () => const BandAlertsView(),
      binding: BandAlertsBinding(),
    ),
    _page(
      Routes.allowedApps,
      () => const AllowedAppsView(),
      binding: BandAlertsBinding(),
    ),
    _page(
      Routes.bandAlertAppPattern,
      () => const BandAlertPatternsView(),
      binding: BandAlertPatternsBinding(),
    ),
    _page(
      Routes.bandAlertCallPattern,
      () => const BandAlertPatternsView(),
      binding: BandAlertPatternsBinding(),
    ),
    _page(
      Routes.strapBattery,
      () => const StrapBatteryView(),
      binding: StrapBatteryBinding(),
    ),
    _page(
      Routes.strapAlarms,
      () => const StrapAlarmsView(),
      binding: StrapAlarmsBinding(),
    ),
    _page(
      Routes.uploadQueue,
      () => const UploadQueueView(),
      binding: UploadQueueBinding(),
    ),
    _page(
      Routes.strapWear,
      () => const StrapWearView(),
      binding: StrapWearBinding(),
    ),
    _page(
      Routes.strapHrAlerts,
      () => const StrapHrAlertsView(),
      binding: StrapHrAlertsBinding(),
    ),
    _page(
      Routes.strapOffBody,
      () => const StrapOffBodyView(),
      binding: StrapOffBodyBinding(),
    ),
    _page(
      Routes.strapWorkoutDetection,
      () => const StrapWorkoutDetectionView(),
      binding: StrapWorkoutDetectionBinding(),
    ),
    _page(
      Routes.manageStrap,
      () => const ManageStrapView(),
      binding: ManageStrapBinding(),
    ),
    _page(
      Routes.strapActions,
      () => const StrapActionsView(),
      binding: StrapActionsBinding(),
    ),
    _page(
      Routes.phoneAlertOptions,
      () => const PhoneAlertOptionsView(),
      binding: PhoneAlertOptionsBinding(),
    ),
    _page(
      Routes.callBuzz,
      () => const CallBuzzView(),
      binding: PhoneAlertOptionsBinding(),
    ),
    _page(
      Routes.buzzPatterns,
      () => const BuzzPatternsView(),
      binding: PhoneAlertOptionsBinding(),
    ),
    _page(
      Routes.sleepPlan,
      () => const SleepPlanView(),
      binding: SleepPlanBinding(),
    ),
    _page(
      Routes.sleepAdjust,
      () => const AdjustSleepView(),
      binding: AdjustSleepBinding(),
    ),
    // The delete sheet is drawn over the Night page it was opened from, so
    // the route keeps the page beneath it alive and adds no transition.
    GetPage<void>(
      name: Routes.sleepDelete,
      page: () => const DeleteSleepView(),
      binding: DeleteSleepBinding(),
      opaque: false,
      transition: Transition.noTransition,
      // A full-screen dialog keeps the page beneath from playing its exit
      // transition, which on Android fades it out and leaves a bare scrim.
      fullscreenDialog: true,
      middlewares: [
        SetupGateMiddleware(),
        RouteParamsMiddleware(Routes.sleepDelete),
      ],
    ),
    _page(
      Routes.sleepDeleted,
      () => const DeletedSleepView(),
      binding: DeleteSleepBinding(),
    ),
    _page(
      Routes.windDown,
      () => const WindDownReminderView(),
      binding: WindDownReminderBinding(),
    ),
    _page(
      Routes.sleepWakeBuzz,
      () => const WakeBuzzView(),
      binding: WakeBuzzBinding(),
    ),
    _page(
      Routes.sleepMorning,
      () => const MorningSummaryView(),
      binding: MorningSummaryBinding(),
    ),
    // The goal sheet is drawn over the Sleep plan page it was opened from,
    // so the route keeps the page beneath it alive and adds no transition.
    GetPage<void>(
      name: Routes.sleepGoal,
      page: () => const SleepGoalView(),
      binding: SleepGoalBinding(),
      opaque: false,
      transition: Transition.noTransition,
      // A full-screen dialog keeps the page beneath from playing its exit
      // transition, which on Android fades it out and leaves a bare scrim.
      fullscreenDialog: true,
      middlewares: [
        SetupGateMiddleware(),
        RouteParamsMiddleware(Routes.sleepGoal),
      ],
    ),
    _page(
      Routes.sleepScore,
      () => const SleepScoreView(),
      binding: SleepScoreBinding(),
    ),
    _page(Routes.home, () => const HelioShell(), binding: ShellBinding()),
    _page(
      Routes.recoveryPattern,
      () => const RecoveryView(),
      binding: RecoveryBinding(),
    ),
    _page(Routes.dayPattern, () => const DayView(), binding: DayBinding()),
    _page(
      Routes.activityDayPattern,
      () => const ActivityView(),
      binding: ActivityBinding(),
    ),
    _page(
      Routes.workoutSummaryLocalPattern,
      () => const WorkoutSummaryView(),
      binding: WorkoutSummaryBinding(),
    ),
    _page(
      Routes.workoutSummaryPattern,
      () => const WorkoutSummaryView(),
      binding: WorkoutSummaryBinding(),
    ),
    _page(
      Routes.bodyPattern,
      () => BodyView(tag: BodyBinding.tag),
      binding: BodyBinding(),
    ),
    _page(
      Routes.nightPattern,
      () => const NightView(),
      binding: NightBinding(),
    ),
    _page(
      Routes.hrvPattern,
      () => const HrvDetailView(),
      binding: HrvDetailBinding(),
    ),
    _page(
      Routes.stressPattern,
      () => StressView(tag: StressBinding.tag),
      binding: StressBinding(),
    ),
    _page(
      Routes.healthEnergy,
      () => const EnergyView(),
      binding: EnergyBinding(),
    ),
    _page(Routes.healthSteps, () => const StepsView(), binding: StepsBinding()),
    _page(
      Routes.healthHeartPoints,
      () => const HeartPointsView(),
      binding: HeartPointsBinding(),
    ),
    _page(
      Routes.healthActiveMinutes,
      () => const ActiveMinutesView(),
      binding: ActiveMinutesBinding(),
    ),
    _page(
      Routes.healthFloors,
      () => const FloorsView(),
      binding: FloorsBinding(),
    ),
    _page(
      Routes.healthOnYourFeet,
      () => const OnYourFeetView(),
      binding: OnYourFeetBinding(),
    ),
    _page(
      Routes.healthRegularity,
      () => const RegularityView(),
      binding: RegularityBinding(),
    ),
    _page(
      Routes.healthVo2Max,
      () => const Vo2MaxView(),
      binding: Vo2MaxBinding(),
    ),
    _page(
      Routes.healthDistance,
      () => const DistanceView(),
      binding: DistanceBinding(),
    ),
    _page(
      Routes.healthYourNormal,
      () => const YourNormalView(),
      binding: YourNormalBinding(),
    ),
    _page(
      Routes.healthCompare,
      () => const CompareView(),
      binding: CompareBinding(),
    ),
    _page(
      Routes.healthTimeToRecover,
      () => const TimeToRecoverView(),
      binding: TimeToRecoverBinding(),
    ),
    _page(
      Routes.healthRecoveryContributors,
      () => const RecoveryContributorsView(),
      binding: RecoveryContributorsBinding(),
    ),
    _page(
      Routes.healthNightVitals,
      () => const NightVitalsView(),
      binding: NightVitalsBinding(),
    ),
    _page(
      Routes.healthHabitAge,
      () => const HabitAgeView(),
      binding: HabitAgeBinding(),
    ),
    _page(
      Routes.healthBreathing,
      () => const BreathingView(),
      binding: BreathingBinding(),
    ),
    _page(
      Routes.editToday,
      () => EditTodayView(onClose: () => Get.back<void>()),
      binding: EditTodayBinding(),
    ),
    _page(
      Routes.allMetrics,
      () => const AllMetricsView(),
      binding: AllMetricsBinding(),
    ),
    _page(
      Routes.yourWeek,
      () => const YourWeekView(),
      binding: YourWeekBinding(),
    ),
    _page(
      Routes.goals,
      () => const GoalsView(),
      binding: GoalsBinding(),
      opaque: false,
      transition: Transition.noTransition,
      // A full-screen dialog keeps the page beneath from playing its exit
      // transition, which on Android fades it out and leaves a bare scrim.
      fullscreenDialog: true,
    ),
    _page(
      Routes.goalsBests,
      () => const GoalsAndBestsView(),
      binding: GoalsAndBestsBinding(),
    ),
    _page(
      Routes.goalsBadges,
      () => const BadgesView(),
      binding: BadgesBinding(),
    ),
    _page(
      Routes.allWorkouts,
      () => const AllWorkoutsView(),
      binding: AllWorkoutsBinding(),
    ),
    // The edit sheets are drawn over the page they were opened from, so the
    // route keeps the page beneath it alive and adds no transition.
    GetPage<void>(
      name: Routes.editWorkout,
      page: () => const EditWorkoutView(),
      binding: EditWorkoutBinding(),
      opaque: false,
      transition: Transition.noTransition,
      // A full-screen dialog keeps the page beneath from playing its exit
      // transition, which on Android fades it out and leaves a bare scrim.
      fullscreenDialog: true,
      middlewares: [
        SetupGateMiddleware(),
        RouteParamsMiddleware(Routes.editWorkout),
      ],
    ),
    _page(
      Routes.workoutSportChooser,
      () => SportChooserView(tag: SportChooserBinding.tag),
      binding: SportChooserBinding(),
    ),
    _page(
      Routes.workoutReady,
      () => const ReadyView(),
      binding: ReadyBinding(),
    ),
    _page(
      Routes.workoutLive,
      () => const LiveDistanceView(),
      binding: LiveDistanceBinding(),
    ),
    _page(
      Routes.workoutLiveModes,
      () => const LiveModesView(),
      binding: LiveModesBinding(),
    ),
    _page(
      Routes.hrZones,
      () => const HrZonesView(),
      binding: HrZonesBinding(),
    ),
    _page(
      Routes.authKey,
      () => const AuthKeySettingsView(),
      binding: AuthKeyBinding(),
    ),
    _page(Routes.server, () => const ServerView(), binding: ServerBinding()),
    _page(
      Routes.settings,
      () => const SettingsHubView(),
      binding: SettingsHubBinding(),
    ),
    _page(
      Routes.preferences,
      () => const PreferencesView(),
      binding: PreferencesBinding(),
    ),
    _page(
      Routes.appearance,
      () => const AppearanceView(),
      binding: AppearanceBinding(),
    ),
    _page(Routes.backup, () => const BackupView(), binding: BackupBinding()),
    _page(
      Routes.dataExport,
      () => const DataExportView(),
      binding: DataExportBinding(),
    ),
    _page(Routes.help, () => const HelpView(), binding: HelpBinding()),
    _page(Routes.updates, () => const UpdatesView(), binding: UpdatesBinding()),
    _page(
      Routes.settingsDiagnostics,
      () => const DiagnosticsView(),
      binding: DiagnosticsBinding(),
    ),
    _page(Routes.settingsLogs, () => const LogsView(), binding: LogsBinding()),
    _page(
      Routes.settingsAbout,
      () => const AboutView(),
      binding: AboutBinding(),
    ),
    _page(
      Routes.setupServer,
      () => const ServerUrlView(),
      binding: ServerBinding(),
    ),
    _page(
      Routes.setupPassword,
      () => const ServerPasswordView(),
      binding: ServerBinding(),
    ),
    _page(
      Routes.setupAboutYou,
      () => const AboutYouView(),
      binding: SetupBinding(),
    ),
    _page(
      Routes.setupBluetooth,
      () => const BluetoothView(),
      binding: BluetoothBinding(),
    ),
    _page(
      Routes.setupPermission,
      () => const PermissionView(),
      binding: PermissionBinding(),
    ),
    _page(
      Routes.setupScan,
      () => const FindStrapView(),
      binding: FindStrapBinding(),
    ),
    _page(
      Routes.setupConnect,
      () => const ConnectView(),
      binding: ConnectBinding(),
    ),
    _page(
      Routes.setupFirstSync,
      () => const FirstSyncView(),
      binding: FirstSyncBinding(),
    ),
    _page(
      Routes.syncInterrupted,
      () => const SyncInterruptedView(),
      binding: SyncInterruptedBinding(),
    ),
    _page(
      Routes.dataDump,
      () => const DataDumpView(),
      binding: DataDumpBinding(),
    ),
  ];

  static GetPage<void> _page(
    String name,
    Widget Function() page, {
    Bindings? binding,
    bool opaque = true,
    bool fullscreenDialog = false,
    Transition? transition,
  }) => GetPage(
    name: name,
    page: page,
    binding: binding,
    opaque: opaque,
    fullscreenDialog: fullscreenDialog,
    transition: transition,
    middlewares: [SetupGateMiddleware(), RouteParamsMiddleware(name)],
  );
}
