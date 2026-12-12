import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/recovery_time.dart';

void main() {
  test('RecoveryTime round trips every field', () {
    final recovery = RecoveryTime(
      dayKey: '2026-12-06',
      hoursLeft: 11,
      readyAt: DateTime.utc(2026, 12, 7, 5),
      workoutId: 'act_01J',
      windowHours: 22,
      recovered: false,
    );

    expect(
      RecoveryTime.fromJson(recovery.toJson()).toJson(),
      recovery.toJson(),
    );
  });

  test('RecoveryTime drops the values a day without a workout lacks', () {
    const recovery = RecoveryTime(dayKey: '2026-12-06');

    final json = recovery.toJson();

    expect(json, {'dayKey': '2026-12-06'});
    expect(RecoveryTime.fromJson(json).toJson(), json);
  });
}
