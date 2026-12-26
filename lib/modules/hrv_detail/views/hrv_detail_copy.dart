import 'package:heliolytics/core/widgets/chart_summary.dart';

/// The words the HRV detail screen puts around its numbers.
abstract final class HrvDetailCopy {
  static const String back = 'Back';
  static const String title = 'HRV';
  static const String unit = 'ms';
  static const String bpm = 'bpm';
  static const String separator = ' \u00b7 ';
  static const String dash = '\u2013';
  static const String emDash = '\u2014';
  static const String range = ' \u2013 ';

  static const String lastNight = 'LAST NIGHT';
  static const String lastReading = 'LAST READING';
  static const String scrubAverage = '5 MIN AVG';

  static const List<String> periods = ['Day', 'W', 'M', '6M', 'Y'];

  static const String inRange = 'In range';
  static const String above = 'Above';
  static const String low = 'Low';
  static const String last = 'Last';
  static const String noReading = 'No reading';
  static const String noData = 'No data';
  static const String noReadingThisNight = 'No reading this night';
  static const String notLoaded = 'Not loaded';

  static const String usual = 'Usual';
  static const String sevenNightAvg = '7-night avg';
  static const String vsUsual = 'vs usual';

  static const String related = 'RELATED';
  static const String restingHr = 'Resting HR';
  static const String recovery = 'Recovery';
  static const String sleep = 'Sleep';

  static const String failedTitle = 'Couldn\u2019t load day';
  static const String failedSubtitle = 'Check your connection.';
  static const String retry = 'Retry';
  static const String offlineTitle = 'Offline';

  static const String readChart = 'read this time';
  static const String stopReading = 'stop reading';

  /// `Low 40 · High 60 ms`, the line's own extremes.
  static String lowHigh(double low, double high) =>
      'Low ${value(low)}${separator}High ${value(high)} $unit';

  /// `Usual band · 46–60 ms`, the shaded range's label.
  static String usualBand(double low, double high) =>
      'Usual band$separator${edges(low, high)} $unit';

  /// What a screen reader says for the night's line.
  static String chartSummary({
    required String from,
    required String to,
    required double low,
    required double high,
    required int gaps,
  }) => ChartCopy.summary(
    metric: title,
    from: from,
    to: to,
    range: ChartCopy.range(value(low), value(high), unit),
    gaps: ChartCopy.gaps(gaps),
  );

  /// One reading as a screen reader steps to it, e.g. `55 ms at 03:06`.
  static String readingAt(double reading, String time) =>
      '${value(reading)} $unit at $time';

  static const String dragToRead = 'Drag to read';
  static const String stopsAtLast = 'Stops at last reading';

  /// The caption over the hero: `HRV · LAST NIGHT` on today, else the day.
  static String caption(String title, {required bool today}) =>
      'HRV$separator${today ? lastNight : title.toUpperCase()}';

  /// The scrub caption: `02:55 – 03:00 · 5 MIN AVG`.
  static String scrubCaption(String from, String to) =>
      '$from$range$to$separator$scrubAverage';

  /// The caption at the end of the line: `06:44 · LAST READING`.
  static String lastCaption(String at) => '$at$separator$lastReading';

  /// `Saved 2 h ago`, or `Saved just now` under the first hour.
  static String savedAgo(int? hours) {
    if (hours == null) return 'Saved earlier';
    if (hours <= 0) return 'Saved just now';
    return 'Saved $hours h ago';
  }

  /// A whole number as OpenPencil draws it, e.g. `52`.
  static String value(double value) => value.round().toString();

  /// A signed move against the normal, e.g. `+2` and `\u22123`.
  static String signed(int delta) =>
      delta >= 0 ? '+$delta' : '\u2212${delta.abs()}';

  /// A band's two edges as OpenPencil draws them, e.g. `46\u201360`.
  static String edges(double low, double high) =>
      '${low.round()}\u2013${high.round()}';
}
