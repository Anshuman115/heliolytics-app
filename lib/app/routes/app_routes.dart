abstract final class Routes {
  static const dayKeyParam = 'dayKey';
  static const metricIdParam = 'metricId';
  static const sportParam = 'sport';

  /// Optional query parameter of /trends naming a TrendsMetric, e.g.
  /// /trends?metric=spo2.
  static const trendsMetricParam = 'metric';

  static const home = '/';
  static const auth = '/auth';
  static const intro = '/intro';
  static const profile = '/profile';
  static const profileView = '/profile/view';
  static const strap = '/strap';

  static const settingsApi = '/settings/api';
  static const settingsAuthKey = '/settings/auth-key';
  static const settingsLogs = '/settings/logs';
  static const settingsDiagnostics = '/settings/diagnostics';
  static const settingsAbout = '/settings/about';
  static const settingsBandAlerts = '/settings/band-alerts';
  static const settingsBandAlertsApps = '/settings/band-alerts/apps';
  static const settingsBandAlertsCallPattern =
      '/settings/band-alerts/call-pattern';
  static const settingsBandAlertsAppPattern = '/settings/band-alerts/pattern';

  static const setupAboutYou = '/setup/about-you';
  static const setupBluetooth = '/setup/bluetooth';
  static const setupPermission = '/setup/permission';
  static const setupScan = '/setup/scan';
  static const setupConnect = '/setup/connect';
  static const setupFirstSync = '/setup/first-sync';

  static const trends = '/trends';

  static const workoutSportChooser = '/workouts/sport';
  static const workoutReady = '/workouts/ready';

  static const dayPattern = '/day/:$dayKeyParam';
  static const activityDayPattern = '/activity-day/:$dayKeyParam';
  static const recoveryPattern = '/recovery/:$dayKeyParam';
  static const bodyPattern = '/body/:$dayKeyParam';
  static const stressPattern = '/stress/:$dayKeyParam';
  static const metricPattern = '/metric/:$dayKeyParam/:$metricIdParam';

  static String day(String dayKey) => '/day/$dayKey';
  static String activityDay(String dayKey) => '/activity-day/$dayKey';
  static String recovery(String dayKey) => '/recovery/$dayKey';
  static String body(String dayKey) => '/body/$dayKey';
  static String stress(String dayKey) => '/stress/$dayKey';
  static String metric(String dayKey, String metricId) =>
      '/metric/$dayKey/$metricId';
}

/// The first-run strap setup flow, in order. The last entry is where setup ends.
abstract final class SetupWizard {
  static const _flow = [
    Routes.setupBluetooth,
    Routes.setupPermission,
    Routes.setupScan,
    Routes.setupConnect,
    Routes.setupFirstSync,
    Routes.home,
  ];

  static String get first => _flow.first;

  static int get stepCount => _flow.length - 1;

  /// One-based position of [route] in the flow.
  static int stepNumber(String route) => _flow.indexOf(route) + 1;

  static String after(String route) => _flow[_flow.indexOf(route) + 1];
}
