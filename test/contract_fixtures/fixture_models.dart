import 'package:heliolytics/app/data/models/active_minutes_day.dart';
import 'package:heliolytics/app/data/models/app_release.dart';
import 'package:heliolytics/app/data/models/app_update_capability.dart';
import 'package:heliolytics/app/data/models/backup_folder.dart';
import 'package:heliolytics/app/data/models/backup_save_status.dart';
import 'package:heliolytics/app/data/models/backup_schedule_status.dart';
import 'package:heliolytics/app/data/models/backup_zip.dart';
import 'package:heliolytics/app/data/models/battery_history.dart';
import 'package:heliolytics/app/data/models/strap_upload_queue.dart';
import 'package:heliolytics/app/data/models/strap_wear_contact.dart';
import 'package:heliolytics/app/data/models/wear_segments.dart';
import 'package:heliolytics/app/data/models/strap_battery_reminder.dart';
import 'package:heliolytics/app/data/models/strap_off_body_reminder.dart';
import 'package:heliolytics/app/data/models/strap_hr_alerts.dart';
import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/data/models/check_in.dart';
import 'package:heliolytics/app/data/models/compare_series.dart';
import 'package:heliolytics/app/data/models/deleted_sleep.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/nudges.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/data/models/feedback.dart';
import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/models/breathing_day.dart';
import 'package:heliolytics/app/data/models/distance_day.dart';
import 'package:heliolytics/app/data/models/floors_day.dart';
import 'package:heliolytics/app/data/models/habit_age_week.dart';
import 'package:heliolytics/app/data/models/heart_points_day.dart';
import 'package:heliolytics/app/data/models/on_your_feet_day.dart';
import 'package:heliolytics/app/data/models/regularity_day.dart';
import 'package:heliolytics/app/data/models/vo2_max_day.dart';
import 'package:heliolytics/app/data/models/year_trend.dart';
import 'package:heliolytics/app/data/models/import_result.dart';
import 'package:heliolytics/app/data/models/interval_plan.dart';
import 'package:heliolytics/app/data/models/morning_summary.dart';
import 'package:heliolytics/app/data/models/night_vitals.dart';
import 'package:heliolytics/app/data/models/phone_alert_options.dart';
import 'package:heliolytics/app/data/models/recovery_time.dart';
import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/sleep_score.dart';
import 'package:heliolytics/app/data/models/sleep_times.dart';
import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/models/strap_firmware.dart';
import 'package:heliolytics/app/data/models/strap_actions_background.dart';
import 'package:heliolytics/app/data/models/strap_alarm_slots.dart';
import 'package:heliolytics/app/data/models/strap_restart.dart';
import 'package:heliolytics/app/data/models/strap_wake_alarm.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/models/week_summary.dart';
import 'package:heliolytics/app/data/models/workout_recording_seed.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/models/zepp_sign_in.dart';

/// Model factory for a bundled fixture: parses the fixture JSON into the app
/// model and serialises that model back to JSON.
typedef FixtureModel = ({
  Object Function(Map<String, dynamic>) fromJson,
  Map<String, dynamic> Function(Object) toJson,
});

/// Fixtures covered by the contract test, keyed by their path relative to the
/// fixture root without `.json` (for example `routes/daily-metrics`). Screen
/// tickets register entries here as they add fixtures.
final Map<String, FixtureModel> fixtureModels = {
  'capabilities/strap-actions-background': (
    fromJson: StrapActionsBackground.fromJson,
    toJson: (model) => (model as StrapActionsBackground).toJson(),
  ),
  'capabilities/strap-restart': (
    fromJson: StrapRestart.fromJson,
    toJson: (model) => (model as StrapRestart).toJson(),
  ),
  'capabilities/strap-alarms': (
    fromJson: StrapAlarmSlots.fromJson,
    toJson: (slots) => (slots as StrapAlarmSlots).toJson(),
  ),
  'capabilities/strap-upload-queue': (
    fromJson: StrapUploadQueue.fromJson,
    toJson: (queue) => (queue as StrapUploadQueue).toJson(),
  ),
  'capabilities/strap-hr-alerts': (
    fromJson: StrapHrAlerts.fromJson,
    toJson: (alerts) => (alerts as StrapHrAlerts).toJson(),
  ),
  'capabilities/strap-off-body-reminder': (
    fromJson: StrapOffBodyReminder.fromJson,
    toJson: (reminder) => (reminder as StrapOffBodyReminder).toJson(),
  ),
  'capabilities/strap-wake-alarm': (
    fromJson: StrapWakeAlarm.fromJson,
    toJson: (alarm) => (alarm as StrapWakeAlarm).toJson(),
  ),
  'capabilities/strap-wear-contact': (
    fromJson: StrapWearContact.fromJson,
    toJson: (model) => (model as StrapWearContact).toJson(),
  ),
  'routes/wear-segments': (
    fromJson: WearSegmentsDay.fromJson,
    toJson: (model) => (model as WearSegmentsDay).toJson(),
  ),
  'routes/wear-segments-range': (
    fromJson: WearSegmentsRange.fromJson,
    toJson: (model) => (model as WearSegmentsRange).toJson(),
  ),
  'capabilities/strap-battery-reminder': (
    fromJson: StrapBatteryReminder.fromJson,
    toJson: (model) => (model as StrapBatteryReminder).toJson(),
  ),
  'capabilities/strap-firmware': (
    fromJson: StrapFirmware.fromJson,
    toJson: (model) => (model as StrapFirmware).toJson(),
  ),
  'capabilities/backup-folder': (
    fromJson: BackupFolder.fromJson,
    toJson: (model) => (model as BackupFolder).toJson(),
  ),
  'capabilities/backup-schedule': (
    fromJson: BackupScheduleStatus.fromJson,
    toJson: (model) => (model as BackupScheduleStatus).toJson(),
  ),
  'capabilities/strap-phone-alert-options': (
    fromJson: PhoneAlertOptions.fromJson,
    toJson: (model) => (model as PhoneAlertOptions).toJson(),
  ),
  'capabilities/app-update-download': (
    fromJson: AppUpdateCapability.fromJson,
    toJson: (model) => (model as AppUpdateCapability).toJson(),
  ),
  'capabilities/app-update-install': (
    fromJson: AppUpdateCapability.fromJson,
    toJson: (model) => (model as AppUpdateCapability).toJson(),
  ),
  'capabilities/backup-zip': (
    fromJson: BackupZip.fromJson,
    toJson: (model) => (model as BackupZip).toJson(),
  ),
  'capabilities/backup-save': (
    fromJson: BackupSaveStatus.fromJson,
    toJson: (model) => (model as BackupSaveStatus).toJson(),
  ),
  'routes/activities-id': (
    fromJson: ActivityDetail.fromJson,
    toJson: (detail) => (detail as ActivityDetail).toJson(),
  ),
  'routes/compare': (
    fromJson: CompareSeries.fromJson,
    toJson: (model) => (model as CompareSeries).toJson(),
  ),
  'routes/check-ins': (
    fromJson: CheckIn.fromJson,
    toJson: (model) => (model as CheckIn).toJson(),
  ),
  'routes/recovery-time': (
    fromJson: RecoveryTime.fromJson,
    toJson: (model) => (model as RecoveryTime).toJson(),
  ),
  'routes/energy': (
    fromJson: EnergyDay.fromJson,
    toJson: (model) => (model as EnergyDay).toJson(),
  ),
  'routes/steps': (
    fromJson: StepsDay.fromJson,
    toJson: (model) => (model as StepsDay).toJson(),
  ),
  'routes/battery-history': (
    fromJson: BatteryHistory.fromJson,
    toJson: (model) => (model as BatteryHistory).toJson(),
  ),
  'routes/week-summary': (
    fromJson: WeekSummary.fromJson,
    toJson: (model) => (model as WeekSummary).toJson(),
  ),
  'routes/your-normal': (
    fromJson: YourNormal.fromJson,
    toJson: (model) => (model as YourNormal).toJson(),
  ),
  'routes/releases-latest': (
    fromJson: AppRelease.fromJson,
    toJson: (model) => (model as AppRelease).toJson(),
  ),
  'routes/notes': (
    fromJson: DayNotes.fromJson,
    toJson: (model) => (model as DayNotes).toJson(),
  ),
  'routes/nudges': (
    fromJson: Nudges.fromJson,
    toJson: (model) => (model as Nudges).toJson(),
  ),
  'routes/metrics-year-trend': (
    fromJson: YearTrend.fromJson,
    toJson: (model) => (model as YearTrend).toJson(),
  ),
  'routes/workout-plans': (
    fromJson: (json) => [
      for (final row in json['plans'] as List)
        IntervalPlan.fromJson(Map<String, dynamic>.from(row as Map)),
    ],
    toJson: (model) => {
      'plans': [for (final plan in model as List<IntervalPlan>) plan.toJson()],
    },
  ),
  'capabilities/workout-recording': (
    fromJson: WorkoutRecordingSeed.fromJson,
    toJson: (seed) => (seed as WorkoutRecordingSeed).toJson(),
  ),
  'routes/workout-session': (
    fromJson: WorkoutSession.fromJson,
    toJson: (session) => (session as WorkoutSession).toJson(),
  ),
  'routes/sleep-plan': (
    fromJson: SleepPlan.fromJson,
    toJson: (plan) => (plan as SleepPlan).toJson(),
  ),
  'routes/sleep-id': (
    fromJson: SleepTimes.fromJson,
    toJson: (model) => (model as SleepTimes).toJson(),
  ),
  'routes/sleep-deleted': (
    fromJson: DeletedSleepList.fromJson,
    toJson: (model) => (model as DeletedSleepList).toJson(),
  ),
  'routes/sleep-score': (
    fromJson: SleepScore.fromJson,
    toJson: (model) => (model as SleepScore).toJson(),
  ),
  'routes/morning-summary': (
    fromJson: MorningSummary.fromJson,
    toJson: (model) => (model as MorningSummary).toJson(),
  ),
  'routes/night-vitals': (
    fromJson: NightVitals.fromJson,
    toJson: (model) => (model as NightVitals).toJson(),
  ),
  'routes/profile': (
    fromJson: UserProfileDetails.fromJson,
    toJson: (model) => (model as UserProfileDetails).toJson(),
  ),
  'capabilities/zepp-sign-in': (
    fromJson: ZeppSignInCapability.fromJson,
    toJson: (model) => (model as ZeppSignInCapability).toJson(),
  ),
  'capabilities/zepp-sign-in-account': (
    fromJson: ZeppAccount.fromJson,
    toJson: (model) => (model as ZeppAccount).toJson(),
  ),
  'routes/vo2max': (
    fromJson: Vo2MaxDay.fromJson,
    toJson: (model) => (model as Vo2MaxDay).toJson(),
  ),
  'routes/regularity': (
    fromJson: RegularityDay.fromJson,
    toJson: (model) => (model as RegularityDay).toJson(),
  ),
  'routes/habit-age': (
    fromJson: HabitAgeWeek.fromJson,
    toJson: (model) => (model as HabitAgeWeek).toJson(),
  ),
  'routes/breathing': (
    fromJson: BreathingDay.fromJson,
    toJson: (model) => (model as BreathingDay).toJson(),
  ),
  'routes/heart-points': (
    fromJson: HeartPointsDay.fromJson,
    toJson: (model) => (model as HeartPointsDay).toJson(),
  ),
  'routes/active-minutes': (
    fromJson: ActiveMinutesDay.fromJson,
    toJson: (model) => (model as ActiveMinutesDay).toJson(),
  ),
  'routes/distance': (
    fromJson: DistanceDay.fromJson,
    toJson: (model) => (model as DistanceDay).toJson(),
  ),
  'routes/goals': (
    fromJson: Goals.fromJson,
    toJson: (model) => (model as Goals).toJson(),
  ),
  'routes/rewards': (
    fromJson: Rewards.fromJson,
    toJson: (model) => (model as Rewards).toJson(),
  ),
  'routes/badges': (
    fromJson: Badges.fromJson,
    toJson: (model) => (model as Badges).toJson(),
  ),
  'routes/bests-kind': (
    fromJson: PersonalBest.fromJson,
    toJson: (model) => (model as PersonalBest).toJson(),
  ),
  'routes/floors': (
    fromJson: FloorsDay.fromJson,
    toJson: (model) => (model as FloorsDay).toJson(),
  ),
  'routes/on-your-feet': (
    fromJson: OnYourFeetDay.fromJson,
    toJson: (model) => (model as OnYourFeetDay).toJson(),
  ),
  'routes/export-job': (
    fromJson: ExportJob.fromJson,
    toJson: (model) => (model as ExportJob).toJson(),
  ),
  'routes/export-job-cancelled': (
    fromJson: ExportJob.fromJson,
    toJson: (model) => (model as ExportJob).toJson(),
  ),
  'routes/feedback': (
    fromJson: FeedbackReply.fromJson,
    toJson: (model) => (model as FeedbackReply).toJson(),
  ),
  'routes/import-result': (
    fromJson: ImportResult.fromJson,
    toJson: (model) => (model as ImportResult).toJson(),
  ),
};
