import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';

/// The words the Heart-rate alerts page puts around its numbers.
abstract final class StrapHrAlertsCopy {
  static const String close = 'Close';
  static const String title = 'Heart-rate alerts';
  static const String bpm = 'bpm';
  static const String buzzOutsideBand = 'buzz outside band';
  static const String buzzAbove = 'buzz above';
  static const String buzzBelow = 'buzz below';
  static const String noHeartAlerts = 'no heart alerts';
  static const String noBuzz = 'no buzz';
  static const String lastRead = 'last read';
  static const String notReadChip = 'not read';
  static const String offHero = 'Off';
  static const String on = 'On';
  static const String pausedHero = 'Paused';

  static const String bandCaption = 'BAND \u00b7 BPM';
  static const int bandMid = 120;
  static const String reading = 'Reading\u2026';
  static const String notRead = 'Not read';
  static const String readingStrap = 'Reading strap\u2026';

  static const String highAlert = 'High alert';
  static const String lowAlert = 'Low alert';
  static const String above = 'Above';
  static const String below = 'Below';

  static const String measuring = 'Measuring';
  static const String irregularRhythm = 'Irregular rhythm monitoring';
  static const String highStress = 'High stress';
  static const String measuringCaption = 'MEASURING';
  static const String alertsNeed = 'Alerts need Continuous or 1 min.';
  static const String heartRateStillLogs = 'Heart rate still logs.';
  static const String connectToChange = 'Connect to change alerts.';
  static const String slowerSavesBattery = 'Slower saves battery.';
  static const String alertsOn = 'alerts on';
  static const String noAlerts = 'no alerts';
  static const String done = 'Done';

  static const String saveToStrap = 'Save to strap';
  static const String saving = 'Saving\u2026';
  static const String retrySave = 'Retry save';
  static const String savedToast = 'Saved to strap';
  static const String saveFailedToast = "Strap didn't accept it";

  static const String couldNotRead = "Couldn't read strap";
  static const String didNotAnswer = "It didn't answer.";
  static const String tryAgain = 'Try again';
  static const String noAnswer = 'no answer';

  static const String alertsPaused = 'Alerts paused';
  static const String needsContinuous = 'Needs Continuous or 1 min.';
  static const String change = 'Change';

  static const String disconnectedTitle = 'Strap disconnected';
  static const String showingLastRead = 'Showing last read';
  static const String connect = 'Connect';
  static const String connecting = 'Connecting\u2026';

  /// `45\u2013150`, the hero without a unit word.
  static String band(int low, int high) => '$low\u2013$high';

  /// `40\u2013200`, the band range at the top of the track card.
  static String bandRange(int min, int max) => '$min\u2013$max';

  /// `120`, the middle of the band track scale.
  static String bandMidLabel(int min, int max) => '${(min + max) ~/ 2}';

  /// `Showing last read \u00b7 2d ago`; OpenPencil draws the short age form.
  static String showingLine(String? ago) =>
      ago == null ? showingLastRead : '$showingLastRead \u00b7 $ago';

  /// The interval label the sheet and the measuring pill draw.
  static String intervalLabel(int interval) => switch (interval) {
    0 => offHero,
    strapHrIntervalContinuous => 'Continuous',
    strapHrIntervalAutomatic => 'Automatic',
    _ => '$interval min',
  };

  /// `150 sent, strap holds 140`.
  static String notConfirmed(StrapHealthUnconfirmed result) {
    String value(int value) => switch (result.setting) {
      StrapHealthSetting.interval => intervalLabel(value),
      StrapHealthSetting.activityHr ||
      StrapHealthSetting.stressBuzz => value == 0 ? offHero : on,
      _ => value == 0 ? offHero : '$value',
    };
    final sent = result.setting == StrapHealthSetting.activityHr
        ? 'Activity HR '
        : '';
    final actual = result.actual;
    final held = actual == null
        ? 'strap no longer reports it'
        : 'strap holds ${value(actual)}';
    return '$sent${value(result.requested)} sent, $held';
  }

  /// `2d ago`, `12h ago`, `just now`, the short age the banner draws.
  static String shortAge(DateTime at, DateTime now) {
    final span = now.difference(at);
    if (span.inHours < 1) return 'just now';
    if (span.inHours < 24) return '${span.inHours}h ago';
    return span.inDays == 1 ? '1d ago' : '${span.inDays}d ago';
  }
}
