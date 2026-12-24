import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/build_config.dart';
import 'package:heliolytics/data/services/api/api_service.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/release_hidden.dart';

import '../support/test_server.dart';

void main() {
  tearDown(() => debugSetRelease(false));

  const fixtureOnly = [
    Routes.backup,
    Routes.healthEnergy,
    Routes.healthVo2Max,
    Routes.healthHeartPoints,
    Routes.healthActiveMinutes,
    Routes.healthHabitAge,
  ];

  test(
    'fixtures and the hidden screens follow the one debug build predicate',
    () {
      expect(releaseHiddenControls, !debugBuild);
      expect(ApiService(testServer()).fixturesAllowed, debugBuild);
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
        Routes.strapHrAlerts,
        Routes.manageStrap,
        Routes.strapAlarms,
        Routes.sleepWakeBuzz,
        Routes.phoneAlertOptions,
        Routes.callBuzz,
        Routes.buzzPatterns,
        Routes.strapOffBody,
        Routes.strapActions,
      ]),
    );
  });

  test('a debug build registers every screen', () {
    debugSetRelease(false);
    final names = AppPages.visiblePages().map((page) => page.name).toSet();

    expect(names, containsAll(fixtureOnly));
  });
}
