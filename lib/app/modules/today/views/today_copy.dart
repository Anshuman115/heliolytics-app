import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/utils/formatters.dart';
import 'package:heliolytics/app/core/utils/stress_zones.dart';

/// The words the Today screen puts around its numbers.
abstract final class TodayCopy {
  static const String recovery = 'RECOVERY';
  static const String sleep = 'SLEEP';
  static const String load = 'LOAD';
  static const String body = 'BODY';
  static const String stress = 'STRESS';
  static const String day = 'DAY';

  static const String today = 'Today';
  static const String good = 'Good';
  static const String fair = 'Fair';
  static const String low = 'Low';
  static const String allNormal = 'All normal';

  static const String tag = '+ tag';
  static const String edit = 'Edit';

  static const String trimp = 'TRIMP';
  static const String kcalSuffix = ' kcal';
  static const String stepsSuffix = ' steps';
  static const String percentSuffix = '%';
  static const String distanceSuffix = ' km';
  static const String dash = '\u2014';
  static const String separator = ' \u00b7 ';
  static const String range = ' \u2013 ';

  static const String loading = 'Loading';
  static const String syncing = 'syncing';
  static const String ellipsis = '\u2026';

  static String off(int count) => '$count off';

  static String missing(int count) => '$count missing';

  static String kcal(int? value) => value == null
      ? '$dash$kcalSuffix'
      : '${formatStepCount(value)}$kcalSuffix';

  static String steps(int? value) => value == null
      ? '$dash$stepsSuffix'
      : '${formatStepCount(value)}$stepsSuffix';

  static String percent(int? value) =>
      value == null ? ellipsis : '$value$percentSuffix';

  static String loadValue(double? value) => formatLoad(value);

  static String distance(double metres) {
    final km = metres / 1000;
    final whole = (km - km.round()).abs() < 0.05;
    return '${km.toStringAsFixed(whole ? 0 : 1)}$distanceSuffix';
  }

  static String minutes(int seconds) => '${seconds ~/ 60}m';

  /// `7h 46m`: the night's length with a two digit minute part.
  static String sleepDuration(int? mins) {
    if (mins == null) return dash;
    return '${mins ~/ 60}h ${(mins % 60).toString().padLeft(2, '0')}m';
  }

  /// The short name of each overnight vital.
  static String vitalLabel(String id) => switch (id) {
    'hrv' => 'HRV',
    'rhr' => 'RHR',
    'temp' => 'Temp',
    'breath' => 'Breath',
    'spo2' => 'SpO2',
    _ => id.toUpperCase(),
  };

  static String zone(StressZone zone) => switch (zone) {
    StressZone.low => low,
    StressZone.medium => 'Med',
    StressZone.high => 'High',
  };

  static final NumberFormat _spaced = NumberFormat.decimalPattern();

  static String zoneReading(StressZone? zone, double? average) =>
      '${zone == null ? dash : TodayCopy.zone(zone)}$separator'
      '${average == null ? dash : _spaced.format(average.round())}';
}
