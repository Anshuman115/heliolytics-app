import 'package:intl/intl.dart';

/// Every word and number format on the Night vitals row. OpenPencil's frames for
/// `health-metrics/night-vitals` carry the text; the controller carries the
/// values and the rules.
abstract final class NightVitalsCopy {
  static const String title = 'Night vitals';

  static const String lowestCaption = 'LOWEST HEART RATE';
  static const String overTheNight = 'OVER THE NIGHT';
  static const String separator = ' \u00b7 ';
  static const String rangeSeparator = '\u2013';

  static const String unitBpm = 'bpm';

  static const String heartRateLegend = 'Heart rate \u00b7 bpm';
  static const String breathingLegend = 'Breathing \u00b7 rpm';

  static const String signalAvgHr = 'Avg HR';
  static const String signalBreath = 'Breath';
  static const String signalHrv = 'HRV';

  static const String lowestAtPrefix = 'Lowest at ';
  static const String avgAsleepPrefix = 'Avg ';
  static const String avgAsleepSuffix = ' asleep';
  static const String noReading = 'No reading';
  static const String noHeartRate = 'No heart rate recorded';
  static const String noBreathingLine = 'No breathing line';

  static const String couldNotLoad = "Couldn't load";
  static const String nothingToShow = 'Nothing to show.';
  static const String checkConnection = 'check your connection';
  static const String savedCopy = 'saved copy';
  static const String retry = 'Retry';

  /// `Saved copy · 09:02`, the saved-copy banner's second line.
  static String savedCopyAt(String clock) => 'Saved copy$separator$clock';
  static const String dash = '\u2014';

  /// `Lowest at 03:40`.
  static String lowestAt(String clock) => '$lowestAtPrefix$clock';

  /// `Avg 54 asleep`.
  static String avgAsleep(int value) =>
      '$avgAsleepPrefix$value$avgAsleepSuffix';

  /// `22:58–06:44`, the night's window.
  static String window(String start, String end) => '$start$rangeSeparator$end';

  /// `54`, `14.2`, `52`: a signal figure.
  static String figure(double value) {
    if (value == value.roundToDouble()) return value.round().toString();
    return value.toStringAsFixed(1);
  }

  static const String heartRateName = 'Heart rate';
  static const String breathingName = 'Breathing';
  static const String unitRpm = 'breaths a minute';

  /// What a screen reader says for a figure the night does not have.
  static const String notRecorded = 'Not recorded';

  /// `Heart rate, 22:58 to 06:44, 47 to 62 bpm, 1 gap`: one line read aloud.
  static String chartSpoken({
    required String name,
    required String unit,
    required double low,
    required double high,
    required int gaps,
    String? from,
    String? to,
  }) => [
    name,
    if (from != null && to != null) '$from to $to',
    low == high
        ? '${figure(low)} $unit'
        : '${figure(low)} to ${figure(high)} $unit',
    if (gaps > 0) gaps == 1 ? '1 gap' : '$gaps gaps',
  ].join(', ');

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');

  /// `Mon 30 Nov`.
  static String dayLabel(String dayKey) {
    try {
      return _dayFormat.format(DateTime.parse(dayKey));
    } on FormatException {
      return dayKey;
    }
  }
}
