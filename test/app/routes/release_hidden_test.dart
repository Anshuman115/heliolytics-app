import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/build_config.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/routes/release_hidden.dart';

void main() {
  tearDown(() => debugSetRelease(false));

  const fixtureOnly = [
    Routes.strapHrAlerts,
    Routes.strapOffBody,
    Routes.strapActions,
    Routes.phoneAlertOptions,
  ];

  test(
    'fixtures and the hidden screens follow the one debug build predicate',
    () {
      expect(releaseHiddenControls, !debugBuild);
      expect(ApiService(ApiConfig.demo()).fixturesAllowed, debugBuild);
    },
  );

  test('a build outside debug registers no route for the fixture-only '
      'screens and keeps the rest', () {
    debugSetRelease(true);
    final names = AppPages.visiblePages().map((page) => page.name).toSet();

    for (final route in fixtureOnly) {
      expect(names, isNot(contains(route)), reason: route);
    }
    expect(
      names,
      containsAll([
        Routes.strapBattery,
        Routes.manageStrap,
        Routes.strapAlarms,
        Routes.sleepWakeBuzz,
      ]),
    );
  });

  test('a debug build registers every screen', () {
    debugSetRelease(false);
    final names = AppPages.visiblePages().map((page) => page.name).toSet();

    expect(names, containsAll(fixtureOnly));
  });
}
