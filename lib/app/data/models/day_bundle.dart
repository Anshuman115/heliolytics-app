import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/activity_metric.dart';
import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';

part 'day_bundle.g.dart';

/// Everything the selected day shows, from three C3 endpoints.
@JsonSerializable()
class DayBundle {
  const DayBundle({this.day, this.sleep, this.activities = const []});

  /// Null when the server has no supported metrics for the day.
  final DayMetric? day;
  final SleepDay? sleep;
  @JsonKey(defaultValue: <ActivityMetric>[])
  final List<ActivityMetric> activities;

  SleepSession? get mainSleep => sleep?.main;

  List<SleepSession> get naps => sleep?.naps ?? const [];

  Map<String, dynamic> toJson() => _$DayBundleToJson(this);

  factory DayBundle.fromJson(Map<String, dynamic> json) =>
      _$DayBundleFromJson(json);
}
