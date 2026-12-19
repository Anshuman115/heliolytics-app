import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/strap/wear/wear_transition_log.dart';

import '../../../../../support/memory_settings.dart';

DateTime _at(int h, int m) => DateTime.utc(2026, 12, 20, h, m);

void main() {
  late WearTransitionLog log;

  setUp(() => log = WearTransitionLog(testSettings));

  Future<void> day() async {
    await log.record('s', _at(8, 0), true);
    await log.record('s', _at(12, 30), false);
    await log.record('s', _at(12, 45), true);
    await log.record('s', _at(15, 0), null);
  }

  test(
    '08:00 / 12:30 / 12:45 / 15:00 give worn, off body, worn, unknown',
    () async {
      await day();

      final parts = log.intervals('s', _at(8, 0), _at(16, 0));

      expect(parts.map((p) => p.worn), [true, false, true, null]);
      expect(parts[0].duration, const Duration(hours: 4, minutes: 30));
      expect(parts[1].duration, const Duration(minutes: 15));
      expect(parts[3].duration, const Duration(hours: 1));
    },
  );

  test('an interval starts from the last change at or before it', () async {
    await day();

    final parts = log.intervals('s', _at(12, 40), _at(13, 0));

    expect(parts.map((p) => p.worn), [false, true]);
    expect(parts[0].duration, const Duration(minutes: 5));
  });

  test('unknown is never counted as off body', () async {
    await log.record('s', _at(8, 0), true);
    await log.record('s', _at(9, 0), null);

    final parts = log.intervals('s', _at(7, 0), _at(10, 0));

    expect(parts.map((p) => p.worn), [null, true, null]);
    expect(parts.where((p) => p.worn == false), isEmpty);
  });

  test(
    'identical states are not stored and the last in a second wins',
    () async {
      await log.record('s', _at(8, 0), true);
      await log.record('s', _at(8, 5), true);
      await log.record('s', _at(8, 10), false);
      await log.record('s', _at(8, 10), true);

      expect(log.read('s').map((t) => t.worn), [true]);
    },
  );

  test('recovery closes a known state and leaves an unknown one', () async {
    await log.record('s', _at(8, 0), true);
    await log.recover('s', _at(9, 0));
    await log.recover('s', _at(10, 0));

    expect(log.read('s').map((t) => t.worn), [true, null]);
    expect(
      log.read('s').last.seconds,
      _at(9, 0).millisecondsSinceEpoch ~/ 1000,
    );
  });

  test('clear removes only that strap', () async {
    await log.record('a', _at(8, 0), true);
    await log.record('b', _at(8, 0), true);

    await log.clear('a');

    expect(log.read('a'), isEmpty);
    expect(log.read('b'), hasLength(1));
  });
}
