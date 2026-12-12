import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/health_metrics/bindings/breathing_binding.dart';
import 'package:heliolytics/app/modules/health_metrics/views/breathing_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

void main() {
  test('the breathing route is named and carries its binding', () {
    expect(Routes.healthBreathing, '/health/breathing');
    expect(
      Routes.breathing('2026-11-30'),
      '/health/breathing?dayKey=2026-11-30',
    );

    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.healthBreathing,
    );
    expect(page.binding, isA<BreathingBinding>());
    expect(page.page(), isA<BreathingView>());
  });
}
