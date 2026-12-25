import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/modules/all_metrics/controllers/all_metrics_controller.dart';
import 'package:heliolytics/modules/all_metrics/views/all_metrics_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

void main() {
  const day = '2026-11-30';

  test('the steps row opens its health page', () {
    expect(allMetricsDayRoute(AllMetricId.steps, day), Routes.steps(day));
  });

  test('the regularity row opens its health page', () {
    expect(
      allMetricsDayRoute(AllMetricId.regularity, day),
      Routes.regularity(day),
    );
  });

  test('the VO2 max and distance rows open their health pages', () {
    expect(allMetricsDayRoute(AllMetricId.vo2Max, day), Routes.vo2Max(day));
    expect(allMetricsDayRoute(AllMetricId.distance, day), Routes.distance(day));
  });

  test('the Floors and On your feet rows open their health pages', () {
    expect(allMetricsDayRoute(AllMetricId.floors, day), Routes.floors(day));
    expect(
      allMetricsDayRoute(AllMetricId.onYourFeet, day),
      Routes.onYourFeet(day),
    );
  });

  test('recovery opens Recovery and recovery time opens Time to recover', () {
    expect(allMetricsDayRoute(AllMetricId.recovery, day), Routes.recovery(day));
    expect(
      allMetricsDayRoute(AllMetricId.strapReadiness, day),
      Routes.recovery(day),
    );
    expect(
      allMetricsDayRoute(AllMetricId.recoveryTime, day),
      Routes.timeToRecover(day),
    );
  });
  test('the rows with no detail page open nothing', () {
    expect(allMetricsDayRoute(AllMetricId.calories, day), isNull);
  });
}
