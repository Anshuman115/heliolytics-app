import 'package:intl/intl.dart';

/// Every word and number format on Health metrics › Breathing disturbances.
/// OpenPencil's frames for `health-metrics/breathing-disturbances` carry the text;
/// the controller carries last night, the band and the seven nights.
abstract final class BreathingCopy {
  static const String about = 'About breathing';
  static const String title = 'Breathing disturbances';

  // Hero.
  static const String lastNightCaption = 'LAST NIGHT';
  static const String unit = 'an hour';
  static const String dash = '\u2014';
  static const String noSummary = 'No summary';

  /// `33 events`, the night's count beside the caption.
  static String eventsCount(int events) => '$events events';

  /// `4.2`, last night's rate to one decimal.
  static String perHour(double perHour) => perHour.toStringAsFixed(1);

  // The band chip.
  static const String inBandChip = 'In your band';
  static const String aboveBandChip = 'Above band';
  static const String noDataChip = 'No data';

  static const String savedCopyNote = 'saved copy';

  // Band card.
  static const String bandCaption = 'YOUR BAND';
  static const String bandFrom = 'From your last 14 nights.';

  /// The band's caption value while the server serves none: it needs seven
  /// prior nights first.
  static const String bandNeedsNights = 'Usual range needs 7 nights';

  /// `2.5\u20135.5 an hour`, the band beside its caption.
  static String bandRange(double low, double high) =>
      '${_figure(low)}\u2013${_figure(high)} $unit';

  static const String scaleLow = '0';
  static const String scaleHigh = '10';

  // Week card.
  static const String weekCaption = 'LAST 7 NIGHTS';

  /// The two letters of a `DateTime.monday` to `DateTime.sunday` day.
  static const List<String> weekdayLabels = [
    'Mo',
    'Tu',
    'We',
    'Th',
    'Fr',
    'Sa',
    'Su',
  ];

  /// The label of a `DateTime.monday` to `DateTime.sunday` row.
  static String weekdayLabel(int? weekday) {
    if (weekday == null || weekday < 1 || weekday > 7) return '';
    return weekdayLabels[weekday - 1];
  }

  static final DateFormat _dayFormat = DateFormat('EEEE');

  /// `Monday`, the full weekday a night row names.
  static String weekdayFull(int? weekday) {
    if (weekday == null || weekday < 1 || weekday > 7) return '';
    final date = DateTime.utc(2026, 11, 23 + weekday - 1);
    return _dayFormat.format(date);
  }

  // Failed.
  static const String couldNotLoad = "Couldn't load";
  static const String nothingToShow = 'Nothing to show.';
  static const String checkConnection = 'check your connection';
  static const String retry = 'Retry';

  /// `Saved copy \u00b7 21:02`, the saved copy banner's second line.
  static String savedCopyAt(String clock) => 'Saved copy \u00b7 $clock';

  // Info sheet.
  static const String below = 'Below';
  static const String yourBand = 'Your band';
  static const String above = 'Above';
  static const String whatItIs = 'WHAT IT IS';
  static const String whatItIsBody = 'Pauses or dips in breathing.';
  static const String whyItMoves = 'WHY IT MOVES';
  static const String whyItMovesBody = 'Alcohol, congestion, a late meal.';
  static const String notDiagnosis = 'An estimate, not a diagnosis.';
  static const String gotIt = 'Got it';

  /// `2.5`, `5.5`: a band edge to one decimal.
  static String _figure(double value) => value.toStringAsFixed(1);
}
