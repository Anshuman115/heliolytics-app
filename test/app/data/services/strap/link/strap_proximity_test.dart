import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/link/strap_proximity.dart';

void main() {
  late StrapProximityTracker tracker;

  setUp(() {
    tracker = StrapProximityTracker();
  });

  test('the first strong reading marks the strap as near', () {
    expect(tracker.add('strap', -48), StrapProximity.near);
    expect(tracker.stateOf('strap'), StrapProximity.near);
  });

  test('the first weak reading marks the strap as far', () {
    expect(tracker.add('strap', -82), StrapProximity.far);
    expect(tracker.stateOf('strap'), StrapProximity.far);
  });

  test('a near strap needs a median below -75 to turn far', () {
    expect(tracker.add('strap', -48), StrapProximity.near);
    for (final rssi in const <int>[-72, -73, -74]) {
      expect(tracker.add('strap', rssi), StrapProximity.near);
    }
    expect(tracker.add('strap', -80), StrapProximity.near);
    expect(tracker.add('strap', -80), StrapProximity.near);
    expect(tracker.add('strap', -80), StrapProximity.far);
  });

  test('one strong reading cannot pull a far strap near', () {
    tracker.add('strap', -82);
    for (var i = 0; i < 4; i++) {
      tracker.add('strap', -80);
    }
    expect(tracker.stateOf('strap'), StrapProximity.far);
    expect(tracker.add('strap', -60), StrapProximity.far);
  });

  test('three readings at -70 or above bring a far strap near', () {
    tracker.add('strap', -82);
    tracker.add('strap', -70);
    tracker.add('strap', -70);
    expect(tracker.add('strap', -70), StrapProximity.near);
  });

  test('devices are tracked on their own', () {
    tracker.add('a', -48);
    tracker.add('b', -82);
    expect(tracker.stateOf('a'), StrapProximity.near);
    expect(tracker.stateOf('b'), StrapProximity.far);

    tracker.add('a', -90);
    expect(tracker.stateOf('a'), StrapProximity.far);
    expect(tracker.stateOf('b'), StrapProximity.far);

    tracker.add('b', -50);
    tracker.add('b', -50);
    expect(tracker.stateOf('b'), StrapProximity.near);
    expect(tracker.stateOf('a'), StrapProximity.far);
  });

  test('only the last five readings count', () {
    for (var i = 0; i < 5; i++) {
      tracker.add('strap', -90);
    }
    expect(tracker.stateOf('strap'), StrapProximity.far);

    for (var i = 0; i < 5; i++) {
      tracker.add('strap', -50);
    }
    expect(tracker.stateOf('strap'), StrapProximity.near);
  });

  test('clear forgets every device', () {
    tracker.add('a', -48);
    tracker.add('b', -48);
    tracker.clear();
    expect(tracker.stateOf('a'), isNull);
    expect(tracker.stateOf('b'), isNull);
    expect(tracker.add('a', -90), StrapProximity.far);
  });
}
