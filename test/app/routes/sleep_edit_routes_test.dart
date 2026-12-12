import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/sleep_edit/bindings/adjust_sleep_binding.dart';
import 'package:heliolytics/app/modules/sleep_edit/bindings/delete_sleep_binding.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/adjust_sleep_view.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/delete_sleep_view.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/deleted_sleep_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

void main() {
  test('the sleep times route carries its id, day and binding', () {
    expect(Routes.sleepAdjust, '/sleep/adjust');
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.sleepAdjust,
    );
    expect(page.binding, isA<AdjustSleepBinding>());
    expect(page.page(), isA<AdjustSleepView>());
    expect(
      Routes.adjustSleep('slp_01J', '2026-11-30'),
      '/sleep/adjust?id=slp_01J&dayKey=2026-11-30',
    );
  });

  test('the delete route is not opaque and adds no transition', () {
    expect(Routes.sleepDelete, '/sleep/delete');
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.sleepDelete,
    );
    expect(page.binding, isA<DeleteSleepBinding>());
    expect(page.page(), isA<DeleteSleepView>());
    expect(page.opaque, isFalse);
    expect(
      Routes.deleteSleep('slp_01J', '2026-11-30'),
      '/sleep/delete?id=slp_01J&dayKey=2026-11-30',
    );
  });

  test('the deleted list route is named and carries its binding', () {
    expect(Routes.sleepDeleted, '/sleep/deleted');
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.sleepDeleted,
    );
    expect(page.binding, isA<DeleteSleepBinding>());
    expect(page.page(), isA<DeletedSleepView>());
  });
}
