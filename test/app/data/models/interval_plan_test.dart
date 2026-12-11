import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/interval_plan.dart';

void main() {
  test('IntervalPlan round trips every field', () {
    const plan = IntervalPlan(
      id: 'pln_tue_intervals',
      name: 'Tue intervals',
      reps: 6,
      repDistanceM: 400,
      restSec: 90,
      sportId: 'run',
    );

    expect(IntervalPlan.fromJson(plan.toJson()).toJson(), plan.toJson());
  });

  test('IntervalPlan keeps a time based rep and its null distance', () {
    const plan = IntervalPlan(
      id: 'pln_hill_reps',
      name: 'Hill reps',
      reps: 10,
      repSec: 30,
      restSec: 120,
      sportId: 'run',
    );

    final json = plan.toJson();

    expect(json['repDistanceM'], isNull);
    expect(json['repSec'], 30);
    expect(IntervalPlan.fromJson(json).toJson(), json);
  });
}
