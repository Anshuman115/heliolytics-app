import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/modules/workouts/views/live_distance_map.dart';

const Rect _area = Rect.fromLTWH(26, 58, 300, 192);
const double _degree = 111320;

/// A point [north] and [east] metres from the equator's origin.
WorkoutTrackPoint _point(double north, double east) => WorkoutTrackPoint(
  at: DateTime.utc(2026, 12, 11, 9),
  lat: north / _degree,
  lng: east / _degree,
);

void main() {
  test('the route keeps its real shape', () {
    // 400 m north with 5 m of sideways drift: nearly a straight line.
    final drawn = LiveRoutePainter.project([
      _point(0, 0),
      _point(200, 5),
      _point(400, 0),
    ], _area);

    expect(drawn.first.dy - drawn.last.dy, closeTo(192, 1));
    expect(drawn[1].dx - drawn.first.dx, closeTo(5 * 192 / 400, 0.1));
  });

  test('the whole route and the current position stay inside the area', () {
    final drawn = LiveRoutePainter.project([
      _point(0, 0),
      _point(400, 0),
      _point(400, 900),
    ], _area);

    for (final offset in drawn) {
      expect(_area.inflate(0.01).contains(offset), isTrue);
    }
    expect(drawn.last.dx - drawn.first.dx, closeTo(300, 1));
  });

  test('drift while standing still does not fill the map', () {
    final drawn = LiveRoutePainter.project([
      _point(0, 0),
      _point(2, 1),
    ], _area);

    expect((drawn.last - drawn.first).distance, lessThan(12));
  });

  test('one point sits in the middle', () {
    expect(LiveRoutePainter.project([_point(3, 4)], _area), [_area.center]);
  });
}
