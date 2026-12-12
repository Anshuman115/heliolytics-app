import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/health_metrics/bindings/habit_age_binding.dart';
import 'package:heliolytics/app/modules/health_metrics/views/habit_age_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

void main() {
  test('the habit age route is named and carries its binding', () {
    expect(Routes.healthHabitAge, '/health/habit-age');
    expect(
      Routes.habitAge('2026-11-30'),
      '/health/habit-age?dayKey=2026-11-30',
    );

    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.healthHabitAge,
    );
    expect(page.binding, isA<HabitAgeBinding>());
    expect(page.page(), isA<HabitAgeView>());
  });
}
