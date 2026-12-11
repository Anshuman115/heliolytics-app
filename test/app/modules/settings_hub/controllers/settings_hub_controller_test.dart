import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/modules/settings_hub/controllers/settings_hub_controller.dart';

class _MockProfile extends Mock implements ProfileService {}

const _details = UserProfileDetails(
  units: 'metric',
  timeFormat: '24h',
  weekStart: 'monday',
);

Future<AppVersionService> _version() => AppVersionService(
  readPackageInfo: () async => PackageInfo(
    appName: 'Heliolytics',
    packageName: 'com.heliolytics.app',
    version: '1.0.2',
    buildNumber: '3',
  ),
).init();

void main() {
  late _MockProfile profile;
  late ConnectivityState connectivity;

  setUp(() {
    profile = _MockProfile();
    connectivity = ConnectivityState();
  });

  Future<SettingsHubController> newController({
    int additionalFixes = 0,
  }) async => SettingsHubController(
    profile: profile,
    version: await _version(),
    connectivity: connectivity,
    additionalFixes: additionalFixes,
  );

  test('starts in loading before the profile arrives', () async {
    final pending = Completer<UserProfileDetails>();
    when(() => profile.fetchProfile()).thenAnswer((_) => pending.future);
    final controller = await newController();

    final load = controller.load();
    expect(controller.pageState, SettingsHubPageState.loading);

    pending.complete(_details);
    await load;
  });

  test('a served profile draws the list with no fix', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    final controller = await newController();

    await controller.load();

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.fixCount, 0);
    expect(controller.preferencesFailed, isFalse);
    expect(controller.pageState, SettingsHubPageState.list);
    expect(controller.units, 'metric');
    expect(controller.timeFormat, '24h');
    expect(controller.weekStart, 'monday');
  });

  test('the About row reads the installed version', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    final controller = await newController();

    await controller.load();

    expect(controller.version, '1.0.2');
  });

  test('a failed profile read is one fix and the warning state', () async {
    when(() => profile.fetchProfile()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/profile',
      ),
    );
    final controller = await newController();

    await controller.load();

    expect(controller.status.value, LoadStatus.failed);
    expect(controller.preferencesFailed, isTrue);
    expect(controller.fixCount, 1);
    expect(controller.pageState, SettingsHubPageState.warning);
  });

  test('a missing API configuration also counts as one fix', () async {
    when(() => profile.fetchProfile()).thenThrow(
      const ApiException(
        type: ApiFailureType.notConfigured,
        path: '/api/profile',
      ),
    );
    final controller = await newController();

    await controller.load();

    expect(controller.status.value, LoadStatus.notConfigured);
    expect(controller.fixCount, 1);
    expect(controller.pageState, SettingsHubPageState.warning);
  });

  test('a row wired by a later ticket adds to the count', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    final controller = await newController(additionalFixes: 1);

    await controller.load();

    expect(controller.fixCount, 1);
    expect(controller.pageState, SettingsHubPageState.warning);
  });

  test('a saved copy marks the page offline with its labels', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 10));
    final controller = await newController();

    await controller.load();

    expect(controller.offline, isTrue);
    expect(controller.pageState, SettingsHubPageState.offline);
    expect(controller.units, 'metric');
  });

  test('offline comes before the fix count', () async {
    when(() => profile.fetchProfile()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/profile',
      ),
    );
    connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 10));
    final controller = await newController();

    await controller.load();

    expect(controller.fixCount, 1);
    expect(controller.pageState, SettingsHubPageState.offline);
  });
}
