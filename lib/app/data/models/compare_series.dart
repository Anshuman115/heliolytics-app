import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/core/day_key.dart';

part 'compare_series.g.dart';

/// The periods the Compare row offers: Day, W, M, 6M and Y.
enum CompareRange {
  day('day', 1),
  week('week', 7),
  month('month', 30),
  sixMonths('6m', 180),
  year('year', 365);

  const CompareRange(this.wire, this.days);

  /// The value the route takes for this period.
  final String wire;

  /// Days the period covers, the last day included.
  final int days;

  /// First day of the period ending on [toDayKey].
  String fromDayKey(String toDayKey) => shiftDayKey(toDayKey, 1 - days);
}

/// The served relationship of one day: `together` when both metrics sit on
/// the same side of their own normal, `apart` on opposite sides, `mixed` when
/// only one has a reading or one sits inside its normal.
enum CompareDayState {
  together('together'),
  mixed('mixed'),
  apart('apart');

  const CompareDayState(this.wire);

  /// The value the route sends for this state.
  final String wire;

  /// The state for a served value, or null when the value is missing or one
  /// this build does not know.
  static CompareDayState? fromWire(Object? raw) {
    for (final state in values) {
      if (state.wire == raw) return state;
    }
    return null;
  }
}

/// The link label the server sets beside the moved-together count: `strong`,
/// `some` or `weak`.
enum CompareLink {
  strong('strong'),
  some('some'),
  weak('weak');

  const CompareLink(this.wire);

  /// The value the route sends for this link.
  final String wire;

  /// The link for a served value, or null when the value is missing or one
  /// this build does not know.
  static CompareLink? fromWire(Object? raw) {
    for (final link in values) {
      if (link.wire == raw) return link;
    }
    return null;
  }
}

/// Reads a served day state and keeps an unknown value out of the screen.
class _CompareDayStateConverter
    implements JsonConverter<CompareDayState?, Object?> {
  const _CompareDayStateConverter();

  @override
  CompareDayState? fromJson(Object? json) => CompareDayState.fromWire(json);

  @override
  String? toJson(CompareDayState? object) => object?.wire;
}

/// Reads a served link and keeps an unknown value out of the screen.
class _CompareLinkConverter implements JsonConverter<CompareLink?, Object?> {
  const _CompareLinkConverter();

  @override
  CompareLink? fromJson(Object? json) => CompareLink.fromWire(json);

  @override
  String? toJson(CompareLink? object) => object?.wire;
}

/// One shared day of the two metrics.
///
/// [a] and [b] are null on a day where that metric has no reading; the day is
/// still shared because the other metric has one.
@JsonSerializable()
class CompareDay {
  const CompareDay({required this.dayKey, this.a, this.b, this.state});

  final String dayKey;
  final double? a;
  final double? b;

  /// How the two metrics moved on this day, as the server read it; null when
  /// the server sends no state or one this build does not know.
  @_CompareDayStateConverter()
  @JsonKey(includeIfNull: false)
  final CompareDayState? state;

  factory CompareDay.fromJson(Map<String, dynamic> json) =>
      _$CompareDayFromJson(json);

  Map<String, dynamic> toJson() => _$CompareDayToJson(this);
}

/// `GET /api/compare?metrics=a,b&range=6m`: the days both metrics have, the
/// shared-day count, the moved-together count and the link label.
///
/// The server may trim [series] to the drawn window while [sharedDays] and
/// [movedTogetherDays] cover the whole range, so the share is counted from
/// those two when the server sends them.
@JsonSerializable()
class CompareSeries {
  const CompareSeries({
    required this.range,
    required this.metrics,
    required this.sharedDays,
    this.movedTogetherDays,
    this.link,
    this.series = const <CompareDay>[],
  });

  /// The period the server answered for, as the route spells it.
  final String range;

  /// The two metric ids in the order they were asked for.
  final List<String> metrics;

  /// Days both metrics have a reading.
  final int sharedDays;

  /// Days both metrics moved together over the whole range. Null when the
  /// server does not send it, and the page then draws no count.
  @JsonKey(includeIfNull: false)
  final int? movedTogetherDays;

  /// The label beside the count, set by the server; null on no shared day or
  /// when the value is missing or unknown.
  @_CompareLinkConverter()
  @JsonKey(includeIfNull: false)
  final CompareLink? link;

  final List<CompareDay> series;

  int get length => series.length;

  /// The day at [index], or null when the index is outside [series].
  CompareDay? dayAt(int index) =>
      index < 0 || index >= series.length ? null : series[index];

  /// True when the two metrics share at least one day.
  bool get hasOverlap => sharedDays > 0;

  /// Moved-together days divided by [sharedDays]; null when the two metrics
  /// share no day or the server sends no count.
  double? get movedTogetherShare {
    final together = movedTogetherDays;
    return sharedDays == 0 || together == null ? null : together / sharedDays;
  }

  factory CompareSeries.fromJson(Map<String, dynamic> json) =>
      _$CompareSeriesFromJson(json);

  Map<String, dynamic> toJson() => _$CompareSeriesToJson(this);
}
