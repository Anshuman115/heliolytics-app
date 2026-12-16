import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

void main() {
  test('the delete route is not opaque and adds no transition', () {
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.sleepDelete,
    );
    expect(page.opaque, isFalse);
    expect(page.transition, Transition.noTransition);
  });
}
