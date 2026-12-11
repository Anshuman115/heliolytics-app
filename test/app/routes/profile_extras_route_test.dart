import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/profile_extras/bindings/profile_extras_binding.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

void main() {
  test('the profile extras route is named and carries its binding', () {
    expect(Routes.profileExtras, '/profile/extras');

    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.profileExtras,
    );
    expect(page.binding, isA<ProfileExtrasBinding>());
    expect(page.page(), isA<ProfileExtrasView>());
  });
}
