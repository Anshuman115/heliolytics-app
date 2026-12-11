import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/all_metrics/bindings/all_metrics_binding.dart';
import 'package:heliolytics/app/modules/all_metrics/views/all_metrics_view.dart';
import 'package:heliolytics/app/modules/edit_today/bindings/edit_today_binding.dart';
import 'package:heliolytics/app/modules/edit_today/views/edit_today_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

void main() {
  test('the edit route is named and carries its binding', () {
    expect(Routes.editToday, '/today/edit');
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.editToday,
    );
    expect(page.binding, isA<EditTodayBinding>());
    expect(page.page(), isA<EditTodayView>());
  });

  test('the all metrics route is named and carries its binding', () {
    expect(Routes.allMetrics, '/today/metrics');
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.allMetrics,
    );
    expect(page.binding, isA<AllMetricsBinding>());
    expect(page.page(), isA<AllMetricsView>());
  });
}
