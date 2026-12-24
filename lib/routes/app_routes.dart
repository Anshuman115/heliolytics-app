import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/services/api/api_path.dart';

abstract final class Routes {
  static const dayKeyParam = 'dayKey';
  static const sportParam = 'sport';

  /// A route's record id, e.g. the sleep session the Sleep times page trims.
  static const idParam = 'id';

  /// Optional query parameter of /trends naming the metric, e.g.
  /// /trends?metric=spo2. The Trends controller maps the old health page ids
  /// to a TrendsMetric and treats an unmapped id as unknown.
  static const trendsMetricParam = 'metric';

  /// Optional query parameter of /trends naming the day the frame ends on,
  /// e.g. /trends?metric=hrv&day=2026-11-30.
  static const trendsDayParam = 'day';

  static const home = '/';
  static const auth = '/auth';
  static const intro = '/intro';

  /// You & settings › Profile edit, opened from the You profile row.
  static const profileEdit = '/you/profile';

  /// You & settings › Profile extras, opened from the Profile edit extras row.
  static const profileExtras = '/profile/extras';
  static const strap = '/strap';

  /// Strap › Sync by kind, opened from the Strap page and First sync.
  static const syncKinds = '/strap/sync';

  /// Strap › Zepp sign-in, opened from the Auth key page and the setup key
  /// gate. It returns the fetched key as the route result.
  static const zeppSignIn = '/strap/zepp-sign-in';

  /// Strap › Band alerts, opened from the You settings list.
  static const bandAlerts = '/strap/band-alerts';

  /// Strap › Allowed apps, opened from Band alerts.
  static const allowedApps = '/strap/band-alerts/apps';

  /// Strap › Y5 WhatsApp pattern, opened from an Allowed apps wave. The
  /// package to edit rides as a route argument.
  static const bandAlertAppPattern = '/strap/band-alerts/app-pattern';

  /// Strap › Y6 Call pattern, opened from the Band alerts call pattern row.
  static const bandAlertCallPattern = '/strap/band-alerts/call-pattern';

  /// Strap › Battery, opened from the Strap page Battery entry.
  static const strapBattery = '/strap/battery';

  /// Strap › Alarms, opened from the Strap page Alarms entry.
  static const strapAlarms = '/strap/alarms';

  /// Strap › Upload queue, opened from the Strap page Queue entry.
  static const uploadQueue = '/strap/upload-queue';

  /// Strap › Wear, opened from the Strap page Wear entry.
  static const strapWear = '/strap/wear';

  /// Strap › Heart-rate alerts, opened from the Strap page HR alerts entry.
  static const strapHrAlerts = '/strap/hr-alerts';

  /// Strap › Off-body reminder, opened from the Strap page Off-body entry.
  static const strapOffBody = '/strap/off-body';

  /// Strap › Workout detection, opened from the Strap page row.
  static const strapWorkoutDetection = '/strap/workout-detection';

  /// Strap › Manage strap, opened from the Strap page Manage entry.
  static const manageStrap = '/strap/manage';

  /// Strap › Manage strap: background link, disconnect, restart and forget,
  /// opened from the Strap page Actions entry.
  static const strapActions = '/strap/actions';

  /// Strap › Phone alert options: quiet hours and the calls switch.
  static const phoneAlertOptions = '/strap/phone-alerts';

  /// Strap › Phone alert options › Call buzz: style and length.
  static const callBuzz = '/strap/phone-alerts/call-buzz';

  /// Strap › Phone alert options › Buzz patterns: app buzz presets.
  static const buzzPatterns = '/strap/phone-alerts/patterns';

  /// Strap › Sync failures: the first sync stopped because the strap link
  /// dropped during setup.
  static const syncInterrupted = '/setup/sync-interrupted';

  /// Sleep plan: the need, the wake times, the week's mask and the learning
  /// grid behind Tonight's lights-out line.
  static const sleepPlan = '/sleep/plan';

  /// Sleep › Sleep times (Adjust sleep), with the session id and its day.
  static const sleepAdjust = '/sleep/adjust';

  /// Sleep › Delete sleep: the confirm sheet over the Night page.
  static const sleepDelete = '/sleep/delete';

  /// Sleep › Deleted sleep: the sessions inside their seven day hold.
  static const sleepDeleted = '/sleep/deleted';

  /// Wind-down reminder: lead time, the buzz pattern and its test.
  static const windDown = '/sleep/wind-down';

  /// Sleep › Wake buzz, opened from the sleep plan's wake buzz row.
  static const sleepWakeBuzz = '/sleep/wake-buzz';

  /// Sleep › Morning summary, with the night in the query:
  /// /sleep/morning?dayKey=2026-11-30.
  static const sleepMorning = '/sleep/morning';

  /// Sleep › Sleep goal: the goal sheet drawn over the Sleep plan page.
  static const sleepGoal = '/sleep/goal';

  /// Sleep › Sleep score, with the night in the path:
  /// /sleep/score/2026-11-30.
  static const sleepScore = '/sleep/score/:$dayKeyParam';

  /// You & settings › Auth key, opened from the You menu and the Strap page.
  static const authKey = '/you/auth-key';

  /// You › Server: the address and a new sign-in.
  static const server = '/you/server';

  /// You & settings › Settings hub, opened from the You menu.
  static const settings = '/you/settings';

  /// You & settings › Preferences, opened from the Settings hub.
  static const preferences = '/you/settings/preferences';

  /// You & settings › Appearance, opened from Preferences.
  static const appearance = '/you/settings/appearance';

  /// You & settings › Backup, opened from the Settings hub's Data row.
  static const backup = '/you/settings/backup';

  /// You & settings › Data export, opened from the Data page.
  static const dataExport = '/you/settings/data-export';

  /// You & settings › Help, opened from the Settings hub Help row.
  static const help = '/you/settings/help';

  /// You & settings › Updates, opened from Strap › About (ticket 075).
  static const updates = '/you/settings/updates';

  /// Strap › Diagnostics (Y10), opened from the You menu and Logs.
  static const settingsDiagnostics = '/strap/diagnostics';

  /// Strap › Logs (Y11), opened from the You menu and Diagnostics.
  static const settingsLogs = '/strap/logs';

  /// Strap › About (Y12), opened from the You menu and the Settings hub.
  static const settingsAbout = '/settings/about';

  static const setupServer = '/setup/server';
  static const setupPassword = '/setup/password';
  static const setupAboutYou = '/setup/about-you';
  static const setupBluetooth = '/setup/bluetooth';
  static const setupPermission = '/setup/permission';
  static const setupScan = '/setup/scan';
  static const setupConnect = '/setup/connect';
  static const setupFirstSync = '/setup/first-sync';

  /// Data dump: the private full-history capture. Opened from First sync
  /// (step 5) and from the Settings hub; the argument is a [DataDumpOrigin].
  static const dataDump = '/setup/data-dump';

  /// Today › Edit Today, opened from the Today Edit entries.
  static const editToday = '/today/edit';

  /// Today › All metrics, with the day in the query:
  /// /today/metrics?dayKey=2026-11-30.
  static const allMetrics = '/today/metrics';

  /// Today › Your week story, with the day's week in the query:
  /// /today/week?dayKey=2026-11-30.
  static const yourWeek = '/today/week';

  /// Goals & recaps › Goals, the goal sheet drawn over the current page.
  static const goals = '/goals';

  /// Goals & recaps › Goals and bests.
  static const goalsBests = '/goals/bests';

  /// Goals & recaps › Badges, opened from the All badges row.
  static const goalsBadges = '/goals/badges';

  static const workoutSportChooser = '/workouts/sport';
  static const workoutReady = '/workouts/ready';
  static const workoutLive = '/workouts/live';

  /// Workouts › Heart zones: the max heart rate, its source and the five
  /// zone edges.
  static const hrZones = '/workouts/hr-zones';

  /// Live workout for every sport family but distance: intervals, indoor
  /// cardio, strength, HIIT, mind and body, and games.
  static const workoutLiveModes = '/workouts/live-modes';

  /// Workouts › All workouts, opened from the Day page activities list.
  static const allWorkouts = '/workouts/all';

  /// Workouts › Workout summary, with the served activity id in the path:
  /// /workouts/summary/act_01J.
  static const workoutSummaryPattern = '/workouts/summary/:$idParam';

  /// Workouts › Edit workout: trim, add, suggested, delete confirm and the
  /// saved toast over the page it was opened from. The mode and data ride as
  /// the route argument, an [EditWorkoutRequest].
  static const editWorkout = '/workouts/edit';

  static String workoutSummary(String id) =>
      '/workouts/summary/${ApiPath.segment(id)}';

  /// The client id of the phone's copy of a workout the server has not saved
  /// yet, e.g. /workouts/summary/local/w_1734.
  static const clientIdParam = 'clientId';

  /// Workouts › Workout summary of a finished workout that is still on the
  /// phone under its client id, drawn as the not-saved state.
  static const workoutSummaryLocalPattern =
      '/workouts/summary/local/:$clientIdParam';

  static String workoutSummaryLocal(String clientId) =>
      '/workouts/summary/local/${ApiPath.segment(clientId)}';

  /// The live screen a workout of [family] opens: distance sports open the
  /// distance screen, every other family opens the modes screen.
  static String liveFor(SportFamily family) =>
      family == SportFamily.distance ? workoutLive : workoutLiveModes;

  static const dayPattern = '/day/:$dayKeyParam';
  static const activityDayPattern = '/activity-day/:$dayKeyParam';
  static const recoveryPattern = '/recovery/:$dayKeyParam';
  static const bodyPattern = '/body/:$dayKeyParam';
  static const stressPattern = '/stress/:$dayKeyParam';
  static const nightPattern = '/night/:$dayKeyParam';
  static const hrvPattern = '/hrv/:$dayKeyParam';

  /// Health metrics › Energy. The day rides in the query so the row can open
  /// on any day: /health/energy?dayKey=2026-11-30.
  static const healthEnergy = '/health/energy';

  /// Health metrics › Steps, with the same day query.
  static const healthSteps = '/health/steps';

  /// Health metrics › Heart points, with the same day query.
  static const healthHeartPoints = '/health/heart-points';

  /// Health metrics › Active minutes, with the same day query.
  static const healthActiveMinutes = '/health/active-minutes';

  /// Health metrics › Floors, with the same day query.
  static const healthFloors = '/health/floors';

  /// Health metrics › On your feet, with the same day query.
  static const healthOnYourFeet = '/health/on-your-feet';

  /// Health metrics › Regularity, with the same day query.
  static const healthRegularity = '/health/regularity';

  /// Health metrics › VO2 max, with the same day query.
  static const healthVo2Max = '/health/vo2-max';

  /// Health metrics › Distance, with the same day query.
  static const healthDistance = '/health/distance';

  /// Health metrics › Your normal, with the same day query.
  static const healthYourNormal = '/health/your-normal';

  /// Health metrics › Compare, with the first metric and the day query.
  static const healthCompare = '/health/compare';

  /// Health metrics › Time to recover, with the same day query.
  static const healthTimeToRecover = '/health/time-to-recover';

  /// Optional query parameter of /health/compare naming the metric the page
  /// compares from, e.g. /health/compare?metricA=hrv&dayKey=2026-11-30.
  static const compareMetricParam = 'metricA';

  /// Health metrics › Recovery contributors, with the same day query.
  static const healthRecoveryContributors = '/health/recovery-contributors';

  /// Health metrics › Night vitals, with the same day query.
  static const healthNightVitals = '/health/night-vitals';

  /// Health metrics › Habit Age, with the same day query.
  static const healthHabitAge = '/health/habit-age';

  /// Health metrics › Breathing disturbances, with the same day query.
  static const healthBreathing = '/health/breathing';

  /// A link to All metrics for [dayKey], e.g.
  /// /today/metrics?dayKey=2026-11-30.
  static String allMetricsFor(String dayKey) =>
      '$allMetrics?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';

  /// A link to Edit Today opened from the Today page of [dayKey].
  static String editTodayFor(String dayKey) =>
      '$editToday?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';

  static String day(String dayKey) => '/day/$dayKey';
  static String activityDay(String dayKey) => '/activity-day/$dayKey';
  static String recovery(String dayKey) => '/recovery/$dayKey';
  static String body(String dayKey) => '/body/$dayKey';
  static String stress(String dayKey) => '/stress/$dayKey';
  static String energy(String dayKey) =>
      '$healthEnergy?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String steps(String dayKey) =>
      '$healthSteps?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String heartPoints(String dayKey) =>
      '$healthHeartPoints?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String activeMinutes(String dayKey) =>
      '$healthActiveMinutes?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String floors(String dayKey) =>
      '$healthFloors?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String onYourFeet(String dayKey) =>
      '$healthOnYourFeet?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String regularity(String dayKey) =>
      '$healthRegularity?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String vo2Max(String dayKey) =>
      '$healthVo2Max?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String distance(String dayKey) =>
      '$healthDistance?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String yourNormal(String dayKey) =>
      '$healthYourNormal?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String compare(String metricA, String dayKey) =>
      '$healthCompare?$compareMetricParam=${Uri.encodeQueryComponent(metricA)}'
      '&$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String timeToRecover(String dayKey) =>
      '$healthTimeToRecover?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String recoveryContributors(String dayKey) =>
      '$healthRecoveryContributors?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String nightVitals(String dayKey) =>
      '$healthNightVitals?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String habitAge(String dayKey) =>
      '$healthHabitAge?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String breathing(String dayKey) =>
      '$healthBreathing?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
  static String night(String dayKey) => '/night/$dayKey';
  static String hrvDetailFor(String dayKey) => '/hrv/$dayKey';

  /// A link to the week story page for the week [dayKey] falls in.
  static String yourWeekFor(String dayKey) =>
      '$yourWeek?$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';

  /// A link to What shaped the score for one night.
  static String sleepScoreFor(String dayKey) => '/sleep/score/$dayKey';

  /// A link to Sleep times for one session, e.g.
  /// /sleep/adjust?id=sleep_01&dayKey=2026-11-30.
  static String adjustSleep(String id, String dayKey) =>
      '$sleepAdjust?$idParam=${Uri.encodeQueryComponent(id)}'
      '&$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';

  /// A link to the delete sheet of one session, with the same query.
  static String deleteSleep(String id, String dayKey) =>
      '$sleepDelete?$idParam=${Uri.encodeQueryComponent(id)}'
      '&$dayKeyParam=${Uri.encodeQueryComponent(dayKey)}';
}

/// The route argument of [Routes.dataDump]: where the page was opened from,
/// which picks its header and its way back.
enum DataDumpOrigin {
  /// First sync, step 5 of setup: the wizard header, Skip, Continue setup.
  setup,

  /// The Settings hub Data dump row: the back bar and no setup actions.
  settings,
}

/// The first-run setup flow, in order: every screen a user steps through, from
/// the server address to First sync. The last entry is where setup ends. A step the
/// phone can skip (Bluetooth already on, permission already granted) keeps its
/// number, so the others never renumber.
abstract final class SetupWizard {
  static const _flow = [
    Routes.setupServer,
    Routes.setupPassword,
    Routes.setupAboutYou,
    Routes.auth,
    Routes.setupBluetooth,
    Routes.setupPermission,
    Routes.setupScan,
    Routes.setupConnect,
    Routes.setupFirstSync,
    Routes.home,
  ];

  /// The first step after Welcome.
  static final String start = _flow.first;

  /// The first strap step, after the profile and the auth key.
  static const first = Routes.setupBluetooth;

  /// Flow entries that share the step number of the entry before them: the
  /// password belongs to the server step, and Connect is the second half of
  /// Scan's "find your strap" step.
  static const _sharesPrevious = {Routes.setupPassword, Routes.setupConnect};

  /// How many steps the header counts: [_flow] without Home and the shared ones.
  static int get stepCount => _flow.length - 1 - _sharesPrevious.length;

  /// One-based step [route] shows in the header; differs from its place in
  /// the flow where steps are shared.
  static int stepNumber(String route) {
    final at = _flow.indexOf(route);
    return at + 1 - _flow.take(at + 1).where(_sharesPrevious.contains).length;
  }

  /// Whether [route] is Welcome, a setup step or Home, which setup ends on.
  static bool contains(String route) =>
      route == Routes.intro || _flow.contains(route);

  static String after(String route) => _flow[_flow.indexOf(route) + 1];

  /// The step Back returns to from [route]. Welcome sits before the first step.
  static String before(String route) =>
      route == _flow.first ? Routes.intro : _flow[_flow.indexOf(route) - 1];
}
