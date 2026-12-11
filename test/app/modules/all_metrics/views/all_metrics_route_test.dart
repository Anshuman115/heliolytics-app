import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/all_metrics/controllers/all_metrics_controller.dart';
import 'package:heliolytics/app/modules/all_metrics/views/all_metrics_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

void main() {
  const day = '2026-11-30';

  test('the energy and steps rows open their health pages', () {
    expect(allMetricsRouteFor(AllMetricId.energy, day), Routes.energy(day));
    expect(allMetricsRouteFor(AllMetricId.steps, day), Routes.steps(day));
  });

  test('the rows with no detail page open nothing', () {
    expect(allMetricsRouteFor(AllMetricId.vo2Max, day), isNull);
    expect(allMetricsRouteFor(AllMetricId.regularity, day), isNull);
    expect(allMetricsRouteFor(AllMetricId.distance, day), isNull);
  });
}
