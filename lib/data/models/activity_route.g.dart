// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'activity_route.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

ActivityRoute _$ActivityRouteFromJson(Map<String, dynamic> json) =>
    ActivityRoute(
      points: (json['points'] as List<dynamic>)
          .map((e) => RoutePoint.fromJson(e as Map<String, dynamic>))
          .toList(),
      splits: (json['splits'] as List<dynamic>)
          .map((e) => RouteSplit.fromJson(e as Map<String, dynamic>))
          .toList(),
      gpxUrl: json['gpxUrl'] as String?,
    );

Map<String, dynamic> _$ActivityRouteToJson(ActivityRoute instance) =>
    <String, dynamic>{
      'points': instance.points.map((e) => e.toJson()).toList(),
      'splits': instance.splits.map((e) => e.toJson()).toList(),
      'gpxUrl': instance.gpxUrl,
    };

RoutePoint _$RoutePointFromJson(Map<String, dynamic> json) => RoutePoint(
  ts: const UtcDateTimeConverter().fromJson(json['ts'] as String),
  lat: (json['lat'] as num).toDouble(),
  lng: (json['lng'] as num).toDouble(),
  segment: (json['segment'] as num).toInt(),
  hr: (json['hr'] as num?)?.toInt(),
  zone: (json['zone'] as num?)?.toInt(),
  accM: (json['accM'] as num?)?.toInt(),
);

Map<String, dynamic> _$RoutePointToJson(RoutePoint instance) =>
    <String, dynamic>{
      'ts': const UtcDateTimeConverter().toJson(instance.ts),
      'lat': instance.lat,
      'lng': instance.lng,
      'hr': instance.hr,
      'zone': instance.zone,
      'accM': instance.accM,
      'segment': instance.segment,
    };

RouteSplit _$RouteSplitFromJson(Map<String, dynamic> json) => RouteSplit(
  km: (json['km'] as num).toInt(),
  sec: (json['sec'] as num).toInt(),
  hr: (json['hr'] as num?)?.toInt(),
);

Map<String, dynamic> _$RouteSplitToJson(RouteSplit instance) =>
    <String, dynamic>{
      'km': instance.km,
      'sec': instance.sec,
      'hr': instance.hr,
    };
