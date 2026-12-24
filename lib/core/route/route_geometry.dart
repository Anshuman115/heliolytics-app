import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:heliolytics/data/models/activity_route.dart';
import 'package:heliolytics/data/services/workouts/workout_track_math.dart';

typedef GeoPoint = ({double lat, double lng});

typedef GeoBounds = ({GeoPoint southWest, GeoPoint northEast});

const double _metresPerDegree = 111320;

/// One unbroken stretch of line in one zone. [on] is false for the part
/// outside the highlighted split.
class RouteRun {
  const RouteRun({required this.zone, required this.on, required this.points});

  final int? zone;
  final bool on;
  final List<GeoPoint> points;
}

/// A route ready to draw.
class RouteDrawing {
  const RouteDrawing({
    required this.runs,
    required this.marks,
    required this.start,
    required this.end,
  });

  /// Cuts [points] into runs that break at every new `segment`, with each
  /// run simplified for drawing. With [km] set, only that kilometre is `on`.
  factory RouteDrawing.from(
    List<RoutePoint> points, {
    int? km,
    List<double>? distances,
  }) {
    if (points.isEmpty) {
      return const RouteDrawing(runs: [], marks: [], start: null, end: null);
    }
    final metres = distances ?? routeDistances(points);
    final runs = <RouteRun>[];
    final marks = <({int km, GeoPoint at})>[];
    var current = <GeoPoint>[];
    int? zone;
    var on = true;
    void close() {
      if (current.isNotEmpty) {
        runs.add(
          RouteRun(zone: zone, on: on, points: simplifyTrack(current)),
        );
      }
    }

    for (var i = 0; i < points.length; i++) {
      final point = points[i];
      final at = (lat: point.lat, lng: point.lng);
      final inKm = km == null || kmAt(metres[i]) == km;
      if (i == 0 || point.segment != points[i - 1].segment) {
        close();
        current = [at];
        zone = point.zone;
        on = inKm;
      } else if (point.zone != zone || inKm != on) {
        close();
        final previous = points[i - 1];
        current = [(lat: previous.lat, lng: previous.lng), at];
        zone = point.zone;
        on = inKm;
      } else {
        current.add(at);
      }
      while (metres[i] >= (marks.length + 1) * 1000) {
        marks.add((km: marks.length + 1, at: at));
      }
    }
    close();
    return RouteDrawing(
      runs: runs,
      marks: marks,
      start: (lat: points.first.lat, lng: points.first.lng),
      end: (lat: points.last.lat, lng: points.last.lng),
    );
  }

  final List<RouteRun> runs;

  /// Where each whole kilometre ends.
  final List<({int km, GeoPoint at})> marks;
  final GeoPoint? start;
  final GeoPoint? end;

  Iterable<GeoPoint> get all => runs.expand((run) => run.points);

  bool get hasZones => runs.any((run) => run.zone != null);
}

/// The kilometre (from 1) that ground [metres] from the start belongs to.
int kmAt(double metres) => metres <= 0 ? 1 : (metres / 1000).ceil();

/// Metres covered up to each point; the gap between two segments adds none.
List<double> routeDistances(List<RoutePoint> points) {
  final result = <double>[];
  var total = 0.0;
  for (var i = 0; i < points.length; i++) {
    if (i > 0 && points[i].segment == points[i - 1].segment) {
      total += WorkoutTrackMath.haversineM(
        lat1: points[i - 1].lat,
        lng1: points[i - 1].lng,
        lat2: points[i].lat,
        lng2: points[i].lng,
      );
    }
    result.add(total);
  }
  return result;
}

/// The zone most points of kilometre [km] are in, or null without zones.
int? zoneOfKm(List<RoutePoint> points, List<double> distances, int km) {
  final counts = <int, int>{};
  for (var i = 0; i < points.length; i++) {
    final zone = points[i].zone;
    if (zone != null && kmAt(distances[i]) == km) {
      counts[zone] = (counts[zone] ?? 0) + 1;
    }
  }
  int? best;
  for (final MapEntry(:key, :value) in counts.entries) {
    if (best == null || value > counts[best]!) best = key;
  }
  return best;
}

/// Douglas-Peucker: drops points closer than [toleranceM] to the line that
/// stays, keeping both ends.
List<GeoPoint> simplifyTrack(List<GeoPoint> points, {double toleranceM = 2}) {
  if (points.length < 3) return points;
  final lngMetres =
      _metresPerDegree * math.cos(points.first.lat * math.pi / 180);
  final xs = [for (final p in points) p.lng * lngMetres];
  final ys = [for (final p in points) p.lat * _metresPerDegree];
  final keep = List<bool>.filled(points.length, false)
    ..first = true
    ..last = true;
  final spans = [(0, points.length - 1)];
  while (spans.isNotEmpty) {
    final (from, to) = spans.removeLast();
    final dx = xs[to] - xs[from];
    final dy = ys[to] - ys[from];
    final length = dx * dx + dy * dy;
    var worst = 0.0;
    var at = -1;
    for (var i = from + 1; i < to; i++) {
      final t = length == 0
          ? 0.0
          : (((xs[i] - xs[from]) * dx + (ys[i] - ys[from]) * dy) / length)
                .clamp(0.0, 1.0);
      final ex = xs[i] - xs[from] - t * dx;
      final ey = ys[i] - ys[from] - t * dy;
      final off = ex * ex + ey * ey;
      if (off > worst) {
        worst = off;
        at = i;
      }
    }
    if (at >= 0 && worst > toleranceM * toleranceM) {
      keep[at] = true;
      spans
        ..add((from, at))
        ..add((at, to));
    }
  }
  return [
    for (var i = 0; i < points.length; i++)
      if (keep[i]) points[i],
  ];
}

/// The box around [points], at least [minSpanM] each way so one point or a few
/// metres do not zoom to the ground.
GeoBounds routeBounds(Iterable<GeoPoint> points, {double minSpanM = 80}) {
  var south = double.infinity, north = -double.infinity;
  var west = double.infinity, east = -double.infinity;
  for (final p in points) {
    south = math.min(south, p.lat);
    north = math.max(north, p.lat);
    west = math.min(west, p.lng);
    east = math.max(east, p.lng);
  }
  final midLat = (south + north) / 2;
  final midLng = (west + east) / 2;
  final halfLat = math.max(north - south, minSpanM / _metresPerDegree) / 2;
  final halfLng =
      math.max(
        east - west,
        minSpanM / (_metresPerDegree * math.cos(midLat * math.pi / 180)),
      ) /
      2;
  return (
    southWest: (lat: midLat - halfLat, lng: midLng - halfLng),
    northEast: (lat: midLat + halfLat, lng: midLng + halfLng),
  );
}

/// Fits a route into [area] with north up and one scale both ways, so it keeps
/// its real shape.
class RouteProjection {
  RouteProjection(Iterable<GeoPoint> points, this.area, {double minSpanM = 50}) {
    final bounds = routeBounds(points, minSpanM: minSpanM);
    _midLat = (bounds.southWest.lat + bounds.northEast.lat) / 2;
    _midLng = (bounds.southWest.lng + bounds.northEast.lng) / 2;
    _lngMetres = _metresPerDegree * math.cos(_midLat * math.pi / 180);
    _scale = math.min(
      area.width /
          ((bounds.northEast.lng - bounds.southWest.lng) * _lngMetres),
      area.height /
          ((bounds.northEast.lat - bounds.southWest.lat) * _metresPerDegree),
    );
  }

  final Rect area;
  late final double _midLat, _midLng, _lngMetres, _scale;

  Offset call(GeoPoint point) =>
      area.center +
      Offset(
        (point.lng - _midLng) * _lngMetres * _scale,
        (_midLat - point.lat) * _metresPerDegree * _scale,
      );
}
