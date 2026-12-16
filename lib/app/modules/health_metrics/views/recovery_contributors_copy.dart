import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';

/// Every word and number format on the Recovery contributors row. OpenPencil's
/// frames for `health-metrics/recovery-contributors` carry the text; the
/// controller carries the values and the rules.
abstract final class RecoveryContributorsCopy {
  static const String title = 'Contributors';

  static const String recoveryCaption = 'RECOVERY';
  static const String weekCaption = 'LAST 7 NIGHTS';
  static const String lastNight = 'LAST NIGHT';
  static const String separator = ' \u00b7 ';

  static const String noReading = 'No reading';
  static const String nothingToShow = 'Nothing to show.';
  static const String couldNotLoad = "Couldn't load";
  static const String checkConnection = 'check your connection';
  static const String savedCopy = 'saved copy';
  static const String retry = 'Retry';

  /// `Saved copy · 09:02`, the saved-copy banner's second line.
  static String savedCopyAt(String clock) => 'Saved copy$separator$clock';

  static const String unitMs = 'ms';
  static const String unitBpm = 'bpm';
  static const String unitRpm = 'rpm';
  static const String unitPercent = '%';
  static const String degree = '\u00b0';
  static const String dash = '\u2014';

  static const Map<String, String> _labels = {
    'hrv': 'HRV',
    'sleeping_hr': 'Resting HR',
    'sleep': "Last night's sleep",
    'hrv_balance': 'Recent sleep',
    'skin_temp': 'Skin temp',
    'resp_rate': 'Breathing',
    'load': "Yesterday's Load",
    'blood_oxygen': 'Blood oxygen',
    'heart_settled': 'Heart settled',
  };

  static String label(String name) => _labels[name] ?? name;

  /// The shorter name the related card uses, e.g. `Sleep`.
  static String relatedLabel(String name) =>
      name == 'sleep' ? 'Sleep' : label(name);

  /// The effect word OpenPencil prints under the label; null draws no caption.
  static String? effect(ContributorEffect? effect) => switch (effect) {
    ContributorEffect.helping => 'Helping',
    ContributorEffect.normal => 'Your normal',
    ContributorEffect.holdingBackALittle => 'Holding back a little',
    ContributorEffect.holdingBack => 'Holding back',
    null => null,
  };

  /// `9 of 9`, the rows with a reading against the nine the page accounts
  /// for.
  static String of(int served, int total) => '$served of $total';

  /// `Learning · 3 of 7`, the nights a missing reading has counted.
  static String learning(int n, int total) => 'Learning$separator$n of $total';

  /// `HRV · LAST NIGHT`, the detail card's caption.
  static String detailCaption(String name) =>
      '${label(name)}$separator$lastNight';

  /// `Normal 46–58`, the usual band above the week plot.
  static String normalBand(double low, double high) =>
      'Normal ${number(low)}\u2013${number(high)}';

  /// One contributor's reading, formatted once for the list row and the
  /// detail hero. [ContributorReading.text] is the row's text; the hero draws
  /// [ContributorReading.number] and [ContributorReading.unit] apart.
  static ContributorReading reading(String name, double value) =>
      switch (name) {
        'hrv' => ContributorReading(number(value), unitMs),
        'sleeping_hr' => ContributorReading(number(value), unitBpm),
        'sleep' || 'hrv_balance' => ContributorReading(
          formatHoursMinutes(value.round()),
        ),
        'skin_temp' => ContributorReading(_signedNumber(value), degree),
        'resp_rate' => ContributorReading(number(value), unitRpm),
        'blood_oxygen' => ContributorReading(number(value), unitPercent),
        'heart_settled' => ContributorReading(clock(value.round())),
        _ => ContributorReading(number(value)),
      };

  /// The value column's text for one contributor.
  static String value(String name, double value) => reading(name, value).text;

  /// The related row's value: a score or a rate as the server sent it.
  static String relatedValue(String name, double value) => switch (name) {
    'sleeping_hr' => '${number(value)} $unitBpm',
    'hrv' => '${number(value)} $unitMs',
    'resp_rate' => '${number(value)} $unitRpm',
    'blood_oxygen' => '${number(value)}$unitPercent',
    _ => number(value),
  };

  /// `52`, `14.2`, `0.1`: no trailing zero on a whole number.
  static String number(double value) {
    if (value == value.roundToDouble()) return value.round().toString();
    return value.toStringAsFixed(1);
  }

  /// `+0.1`, `−0.2`: the sign OpenPencil keeps on a temperature.
  static String _signedNumber(double value) {
    final magnitude = number(value.abs());
    final sign = value < 0 ? '\u2212' : '+';
    return '$sign$magnitude';
  }

  /// `23:34`, a minute of the day.
  static String clock(int minutesOfDay) {
    final minutes = minutesOfDay % (24 * 60);
    final hour = (minutes ~/ 60).toString().padLeft(2, '0');
    final minute = (minutes % 60).toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  /// `Tu`, `We`: the weekday initial above one night.
  static String weekday(int weekday) =>
      weekday >= 1 && weekday <= 7 ? _weekdays[weekday] : '';

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');

  /// `Mon 30 Nov`.
  static String dayLabel(String dayKey) {
    try {
      return _dayFormat.format(DateTime.parse(dayKey));
    } on FormatException {
      return dayKey;
    }
  }

  static const List<String> _weekdays = [
    '',
    'Mo',
    'Tu',
    'We',
    'Th',
    'Fr',
    'Sa',
    'Su',
  ];
}

/// One contributor's reading as the row and the detail hero draw it: the
/// number text and the unit after it.
class ContributorReading {
  const ContributorReading(this.number, [this.unit = '']);

  final String number;
  final String unit;

  /// The row's text: a percent or degree sign follows the number, every
  /// other unit takes a space.
  String get text => switch (unit) {
    '' => number,
    '%' || '\u00b0' => '$number$unit',
    _ => '$number $unit',
  };
}
