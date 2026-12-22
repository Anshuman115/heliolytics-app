/// The words the Night screen puts around its numbers.
abstract final class NightCopy {
  static const String title = 'Night';
  static const String caption = 'SLEEP';
  static const String slept = 'SLEPT';
  static const String plan = 'Plan';
  static const String vsPrior = 'vs prior 30 days';
  static const String separator = ' \u00b7 ';
  static const String percent = '%';

  static const String cycle = 'SLEEP CYCLE';
  static const String stages = 'STAGES';
  static const String deep = 'Deep';
  static const String rem = 'REM';
  static const String light = 'Light';
  static const String awake = 'Awake';

  static const String inBed = 'In bed';
  static const String wakes = 'Wakes';
  static const String naps = 'Naps';
  static const String none = 'None';

  static const String stress = 'SLEEP STRESS';
  static const String duringSleep = 'During sleep';
  static const String low = 'Low';
  static const String med = 'Med';
  static const String high = 'High';

  static const String vitals = 'Vitals';
  static const String breathing = 'Breathing';
  static const String regularity = 'Regularity';
  static const String whatShapedIt = 'What shaped it';
  static const String morning = 'Morning';

  static const String napHead = 'NAPS';

  static const String notWorn = 'Not worn';
  static const String noRecord = 'No sleep recorded this night.';
  static const String wearTonight = 'Wear it tonight';
  static const String noTimeline = 'No stage timeline';
  static const String unavailable = 'Night unavailable';
  static const String couldNotLoad = "Couldn't load this night";
  static const String retry = 'Retry';
  static const String nothingToShow = 'Nothing to show.';
  static const String notWornNote = 'strap stayed on the desk';
  static const String errorNote = 'check your connection';

  static const String dash = '\u2014';
  static const String dashPair = '\u2013 \u2013';
  static const String sleepDeleted = 'Sleep deleted';
  static const String deletedSleep = 'Deleted sleep';
  static const String backFor7Days = 'back for 7 days';
  static const String minus = '\u2212';

  /// `7h 46m`, with the minutes always two digits; `25m` under an hour.
  static String duration(int? mins) {
    if (mins == null) return dash;
    if (mins < 60) return '${mins}m';
    final rest = (mins % 60).toString().padLeft(2, '0');
    return '${mins ~/ 60}h ${rest}m';
  }

  /// `+9`, `−21`; `+0` for no change.
  static String delta(int value) {
    if (value == 0) return '+0';
    return value > 0 ? '+$value' : '$minus${value.abs()}';
  }

  static String efficiency(int? value) =>
      value == null ? dash : '$value$percent efficient';

  static String timelineEnds(String time) => 'Timeline ends $time';

  static String napLength(int mins) => '${mins}m';

  static String count(int value) => value.toString();
}
