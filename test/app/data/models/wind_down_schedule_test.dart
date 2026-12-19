import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/wind_down_schedule.dart';

import '../../modules/sleep_plan/sleep_plan_test_support.dart';

void main() {
  test('the reminder is lights out minus the lead on the plan evenings', () {
    // Wake days Monday to Friday: the nights that start Sunday to Thursday.
    final schedule = WindDownSchedule.fromPlan(planFixture())!;

    expect(schedule.hour, 22);
    expect(schedule.minute, 0);
    expect(schedule.weekdays, [1, 2, 3, 4, 7]);
    expect(schedule.lightsOut, '22:45');
    expect(schedule.repeatMask, 0x4F);
  });

  test('the lead comes from the plan', () {
    final schedule = WindDownSchedule.fromPlan(
      planFixture(windDownLeadMin: 20),
    )!;

    expect((schedule.hour, schedule.minute), (22, 25));
  });

  test('a plan with no saved lead uses the default of 45 minutes', () {
    final schedule = WindDownSchedule.fromPlan(
      planFixture(windDownLeadMin: null),
    )!;

    expect((schedule.hour, schedule.minute), (22, 0));
  });

  test('a night that ends on Saturday starts on Friday', () {
    final schedule = WindDownSchedule.fromPlan(
      planFixture(daysMask: '0000010'),
    )!;

    expect(schedule.weekdays, [5]);
    expect(schedule.repeatMask, 0x10);
  });

  test('a reminder after midnight falls on the day after the evening', () {
    // Lights out 01:30, reminder 00:45: the night that starts Sunday evening
    // has its reminder on Monday, a calendar day later.
    final schedule = WindDownSchedule.fromPlan(
      planFixture(bedtime: '01:30', windDownLeadMin: 45),
    )!;

    expect((schedule.hour, schedule.minute), (0, 45));
    expect(schedule.weekdays, [1, 2, 3, 4, 5]);
  });

  test('a reminder that wraps past midnight moves to the day before', () {
    final schedule = WindDownSchedule.fromPlan(
      planFixture(bedtime: '00:15', windDownLeadMin: 45),
    )!;

    expect((schedule.hour, schedule.minute), (23, 30));
    expect(schedule.weekdays, [1, 2, 3, 4, 7]);
  });

  test('no lights out time, no days or no set plan gives no reminder', () {
    expect(WindDownSchedule.fromPlan(planFixture(set: false)), isNull);
    expect(WindDownSchedule.fromPlan(planFixture(daysMask: '0000000')), isNull);
    expect(WindDownSchedule.fromPlan(planFixture(daysMask: '111')), isNull);
    expect(WindDownSchedule.fromPlan(planFixture(daysMask: null)), isNull);
  });
}
