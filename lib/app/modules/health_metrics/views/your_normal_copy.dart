import 'package:intl/intl.dart';

/// Every word and number format on Health metrics › Your normal. OpenPencil's frames
/// for `health-metrics/your-normal` carry the text; the controller carries the
/// bands, the counts and the month of values.
abstract final class YourNormalCopy {
  static const String title = 'Your normal';

  // The hero.
  static const String captionToday = 'IN YOUR RANGE TODAY';
  static const String captionBuilding = 'BASELINE NIGHTS';
  static const String atLabel = 'AT';

  static String savedCaption(String clock) =>
      'IN YOUR RANGE \u00b7 $atLabel $clock';

  static String ofSignals(int count) => 'of $count';

  static String ofNights(int nights) => 'of $nights nights';

  static const String chipAllNormal = 'All normal';
  static const String chipLearning = 'Learning';

  // The ranges card.
  static const String rangesCaption = 'PERSONAL RANGES';
  static const String rangesBuildingCaption = 'RANGES SO FAR';
  static const String legendYourNormal = 'Your normal';
  static const String legendToday = 'Today';

  /// `Range after 14 nights`: the line under a band still being built.
  static String rangeAfter(int nights) => 'Range after $nights nights';

  // The 30-night card.
  static const String dotsCaption = 'BUILT FROM 30 NIGHTS';
  static const String dotsBuildingCaption = 'BASELINE NIGHTS';
  static const String legendCounted = 'Counted';
  static const String legendPartial = 'Partial';

  // The opened range.
  static const String figureLow = 'LOW';
  static const String figureMiddle = 'MIDDLE';
  static const String figureHigh = 'HIGH';

  /// `Was 41–60 in October`: the previous month's band of the opened signal.
  static String wasIn(String range, String month) => 'Was $range in $month';

  // The notices.
  static const String unavailable = 'Ranges unavailable';
  static const String chartUnavailable = 'Chart unavailable';
  static const String chartTryAgain = 'Try again in a moment.';
  static const String chartRetry = 'Retry';

  // The four signals, short enough for the 288 px card.
  static const String signalHrv = 'HRV';
  static const String signalRhr = 'Resting HR';
  static const String signalBreath = 'Breath';
  static const String signalTemp = 'Temp';

  static String signalName(String id) => switch (id) {
    'hrv' => signalHrv,
    'rhr' => signalRhr,
    'breath' => signalBreath,
    'temp' => signalTemp,
    _ => id,
  };

  /// `52 ms`, `54 bpm`, `14.2 rpm`, `+0.1 °C`: the signal's unit after its
  /// value.
  static String value(String id, double value) => switch (id) {
    'hrv' => '${_whole(value)} $_msUnit',
    'rhr' => '${_whole(value)} $_bpmUnit',
    'breath' => '${_tenths(value)} $_rpmUnit',
    'temp' => '${_signed(value)} $_degreeUnit',
    _ => _tenths(value),
  };

  /// `38–58 ms`, `51–58 bpm`, `13.4–15.0 rpm`, `−0.3 to +0.3 °C`: the usual
  /// band under a signal's bar.
  static String band(String id, double low, double high) => switch (id) {
    'hrv' => '${_whole(low)}$_dash${_whole(high)} $_msUnit',
    'rhr' => '${_whole(low)}$_dash${_whole(high)} $_bpmUnit',
    'breath' => '${_tenths(low)}$_dash${_tenths(high)} $_rpmUnit',
    'temp' => '${_signed(low)} to ${_signed(high)} $_degreeUnit',
    _ => '${_tenths(low)}$_dash${_tenths(high)}',
  };

  /// `38`, `14.2`, `+0.1`: one figure of the opened range, without its unit.
  static String figure(String id, double value) => switch (id) {
    'hrv' || 'rhr' => _whole(value),
    'temp' => _signed(value),
    _ => _tenths(value),
  };

  /// The previous band of the opened range, in the month before [dayKey].
  static String previousMonth(String dayKey) {
    final date = _date(dayKey);
    if (date == null) return '';
    return DateFormat('MMMM').format(DateTime(date.year, date.month - 1, 1));
  }

  /// `NOV 1`, `NOV 15`, `NOV 30`: the three labels under the opened chart.
  static List<String> axisLabels(String? fromDayKey, String? toDayKey) {
    final from = _date(fromDayKey);
    final to = _date(toDayKey);
    if (from == null || to == null) return const [];
    return [
      _axisDate(from),
      _axisDate(from.add(const Duration(days: 14))),
      _axisDate(to),
    ];
  }

  static const String _msUnit = 'ms';
  static const String _bpmUnit = 'bpm';
  static const String _rpmUnit = 'rpm';
  static const String _degreeUnit = '\u00b0C';

  /// The en dash OpenPencil puts between a band's two ends.
  static const String _dash = '\u2013';

  /// The true minus sign OpenPencil uses for a negative temperature.
  static const String _minus = '\u2212';

  static String _whole(double value) => value.round().toString();

  static String _tenths(double value) => value.toStringAsFixed(1);

  static String _signed(double value) =>
      value < 0 ? '$_minus${_tenths(-value)}' : '+${_tenths(value)}';

  static String _axisDate(DateTime date) =>
      DateFormat('MMM d').format(date).toUpperCase();

  static DateTime? _date(String? dayKey) {
    if (dayKey == null) return null;
    final parts = dayKey.split('-');
    if (parts.length < 3) return null;
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    return DateTime(year, month, day);
  }
}
