import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/data/models/json_converters.dart';

part 'activity_route.g.dart';

/// `GET /api/activities/{id}/route`: the recorded track of one workout.
@JsonSerializable()
class ActivityRoute {
  const ActivityRoute({
    required this.points,
    required this.splits,
    this.gpxUrl,
  });

  final List<RoutePoint> points;
  final List<RouteSplit> splits;
  final String? gpxUrl;

  factory ActivityRoute.fromJson(Map<String, dynamic> json) =>
      _$ActivityRouteFromJson(json);

  Map<String, dynamic> toJson() => _$ActivityRouteToJson(this);
}

@JsonSerializable()
class RoutePoint {
  const RoutePoint({
    required this.ts,
    required this.lat,
    required this.lng,
    required this.segment,
    this.hr,
    this.zone,
    this.accM,
  });

  @UtcDateTimeConverter()
  final DateTime ts;
  final double lat;
  final double lng;
  final int? hr;
  final int? zone;
  final int? accM;

  /// Rises after a pause or a GPS gap; no line joins two segments.
  final int segment;

  factory RoutePoint.fromJson(Map<String, dynamic> json) =>
      _$RoutePointFromJson(json);

  Map<String, dynamic> toJson() => _$RoutePointToJson(this);
}

@JsonSerializable()
class RouteSplit {
  const RouteSplit({required this.km, required this.sec, this.hr});

  final int km;
  final int sec;
  final int? hr;

  factory RouteSplit.fromJson(Map<String, dynamic> json) =>
      _$RouteSplitFromJson(json);

  Map<String, dynamic> toJson() => _$RouteSplitToJson(this);
}
