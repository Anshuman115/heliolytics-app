import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/route/route_geometry.dart';
import 'package:heliolytics/data/models/activity_route.dart';

/// About 111 m of latitude.
const double _step = 0.001;

RoutePoint _point(int i, {int segment = 0, int? zone = 2}) => RoutePoint(
  ts: DateTime.utc(2026).add(Duration(seconds: i)),
  lat: 12 + i * _step,
  lng: 77,
  segment: segment,
  zone: zone,
);

void main() {
  test('a new segment starts a new line and adds no distance', () {
    final points = [
      _point(0),
      _point(1),
      _point(20, segment: 1),
      _point(21, segment: 1),
    ];

    final drawing = RouteDrawing.from(points);

    expect(drawing.runs.map((run) => run.points.length), [2, 2]);
    expect(routeDistances(points).last, closeTo(222, 2));
  });

  test('a zone change keeps the line joined', () {
    final drawing = RouteDrawing.from([
      _point(0),
      _point(1),
      _point(2, zone: 4),
    ]);

    expect(drawing.runs.map((run) => run.zone), [2, 4]);
    expect(drawing.runs[1].points.first, drawing.runs[0].points.last);
  });

  test('only the chosen kilometre is lit, and each whole one is marked', () {
    final points = [for (var i = 0; i <= 20; i++) _point(i)];

    final drawing = RouteDrawing.from(points, km: 2);

    expect(drawing.marks.map((mark) => mark.km), [1, 2]);
    expect(drawing.runs.map((run) => run.on), [false, true, false]);
  });

  test('one point and a few metres still get a box worth viewing', () {
    for (final points in <List<GeoPoint>>[
      [(lat: 12, lng: 77)],
      [(lat: 12, lng: 77), (lat: 12.00002, lng: 77.00001)],
    ]) {
      final bounds = routeBounds(points);

      expect(
        (bounds.northEast.lat - bounds.southWest.lat) * 111320,
        closeTo(80, 0.5),
      );
      expect(
        (bounds.northEast.lng - bounds.southWest.lng) *
            111320 *
            math.cos(12 * math.pi / 180),
        closeTo(80, 0.5),
      );
    }
  });

  test('thousands of points are cut down and keep their ends and corners', () {
    final points = <GeoPoint>[
      for (var i = 0; i < 3000; i++) (lat: 12 + i * 0.00001, lng: 77),
      for (var i = 1; i < 3000; i++) (lat: 12.02999, lng: 77 + i * 0.00001),
    ];

    final simple = simplifyTrack(points);

    expect(simple, [points.first, points[2999], points.last]);
  });
}
