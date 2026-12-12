import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/data/models/nudges.dart';
import 'package:heliolytics/app/modules/today/controllers/strap_alert_controller.dart';

/// Every word the Strap alert row and its all alerts sheet draw.
abstract final class StrapAlertCopy {
  static const String noneTitle = 'No strap alerts today';
  static const String noneSubtitle = 'Heart, oxygen and stress watched';
  static const String irregularTitle = 'Irregular heart rhythm';
  static const String sheetCaption = 'FROM YOUR STRAP';
  static const String alertSettings = 'Alert settings';
  static const String done = 'Done';
  static const String tapToSee = 'tap to see';
  static const String notADiagnosis = 'not a diagnosis';

  /// `2 alerts today`.
  static String sheetTitle(int count) =>
      count == 1 ? '1 alert today' : '$count alerts today';

  /// `High heart rate, 128 bpm` and the like.
  static String title(Nudge alert) {
    final value = alert.value;
    final unit = alert.unit;
    return switch (StrapAlertController.stateForKind(alert.type)) {
      StrapAlertState.highHeartRate =>
        'High heart rate, $value ${unit ?? 'bpm'}',
      StrapAlertState.lowBloodOxygen =>
        'Low blood oxygen, $value${unit ?? '%'}',
      StrapAlertState.highStress => 'High stress, $value',
      StrapAlertState.irregularRhythm => irregularTitle,
      null => alert.type,
      StrapAlertState.allAlertsSheet || StrapAlertState.noneToday => alert.type,
    };
  }

  /// The row's second line, with the words the sheet drops.
  static String subtitle(Nudge alert) {
    final time = formatChartTime(alert.at);
    return switch (StrapAlertController.stateForKind(alert.type)) {
      StrapAlertState.highHeartRate => _rest(alert, time),
      StrapAlertState.lowBloodOxygen => 'While asleep · $time',
      StrapAlertState.highStress => 'At $time · $tapToSee',
      StrapAlertState.irregularRhythm => '$time · $notADiagnosis',
      null => time,
      StrapAlertState.allAlertsSheet || StrapAlertState.noneToday => time,
    };
  }

  /// The sheet row's second line: the same alert without the row's prompts.
  static String sheetSubtitle(Nudge alert) {
    final time = formatChartTime(alert.at);
    return switch (StrapAlertController.stateForKind(alert.type)) {
      StrapAlertState.highHeartRate => _rest(alert, time),
      StrapAlertState.lowBloodOxygen => 'While asleep · $time',
      StrapAlertState.highStress => time,
      StrapAlertState.irregularRhythm => '$time · $notADiagnosis',
      null => time,
      StrapAlertState.allAlertsSheet || StrapAlertState.noneToday => time,
    };
  }

  static String _rest(Nudge alert, String time) =>
      (alert.atRest ?? false) ? 'At rest · $time' : time;
}
