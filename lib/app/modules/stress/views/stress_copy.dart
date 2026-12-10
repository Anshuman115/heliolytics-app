import 'package:heliolytics/app/core/utils/stress_zones.dart';
import 'package:heliolytics/app/modules/stress/controllers/stress_controller.dart';

/// The words the Stress screen puts around its numbers.
abstract final class StressCopy {
  static const String title = 'Stress';
  static const String caption = 'STRESS';
  static const String latest = 'LATEST';
  static const String separator = ' \u00b7 ';
  static const String percent = '%';

  static const String today = 'TODAY';
  static const String calmDay = 'calm day';
  static const String easeOff = 'ease off';
  static const String noSleepSplit = 'no sleep split';
  static const List<String> zoneAxis = ['0', '40', '80', '100'];
  static const List<String> hourAxis = ['00', '06', '12', '18', '23'];
  static const String chartNeedsTwo = 'Chart needs 2 readings';

  static const String duringSleep = 'During sleep';
  static const String seeTrends = 'See trends';
  static const String noSleepReadings = 'No sleep readings';
  static const String sleepCaption = 'Stress during sleep.';

  static const String wholeDay = 'Whole day';
  static const String wholeDayCaption = 'Includes sleep and activities.';
  static const String oneReading = '1 reading';

  static const String empty = '\u2014';

  static const String infoTitle = 'Stress scale';
  static const String infoNote = 'Lower is calmer.';
  static const String gotIt = 'Got it';
  static const List<String> infoRanges = ['0-40', '40-80', '80-100'];

  static const String couldNotLoad = 'Could not load';
  static const String stressDidNotArrive = "Stress data didn't arrive.";
  static const String retry = 'Retry';
  static const String cloudApiSettings = 'Cloud API settings';

  static const String noStressData = 'No stress data';
  static const String syncNow = 'Sync now';

  static String nothingRecordedOn(String date) => 'Nothing recorded on $date.';

  static String zone(StressZone zone) => switch (zone) {
    StressZone.low => 'Low',
    StressZone.medium => 'Medium',
    StressZone.high => 'High',
  };

  static String verdict(StressZone zone) => StressCopy.zone(zone);

  /// The hand-written note beside TODAY. The no-sleep split wins over the
  /// latest reading's zone.
  static String? dayNote(StressPageState state, StressZone? zone) {
    if (state == StressPageState.noSleepStress) return noSleepSplit;
    return switch (zone) {
      StressZone.low => calmDay,
      StressZone.high => easeOff,
      StressZone.medium || null => null,
    };
  }

  static String percentValue(int value) => '$value$percent';

  static String minutes(int value) => '${value}m';

  static String hours(int value) => '${value}h';
}
