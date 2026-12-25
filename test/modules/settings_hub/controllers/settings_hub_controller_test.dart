import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/modules/settings_hub/controllers/settings_hub_controller.dart';
import 'package:heliolytics/modules/settings_hub/views/settings_hub_copy.dart';

import '../../../support/memory_settings.dart';

class _MockProfile extends Mock implements ProfileService {}

class _MockHrZones extends Mock implements HrZonesService {}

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
  late _MockHrZones hrZones;
  late ConnectivityState connectivity;
  late DisplayPrefsService display;

  setUp(() {
    display = DisplayPrefsService(testSettings);
    profile = _MockProfile();
    hrZones = _MockHrZones();
    connectivity = ConnectivityState();
    when(() => hrZones.resolve()).thenAnswer(
      (_) async => const HrZoneProfile(maxHr: 185, source: MaxHrSource.manual),
    );
  });

  Future<SettingsHubController> newController() async => SettingsHubController(
    profile: profile,
    version: await _version(),
    connectivity: connectivity,
    display: display,
    hrZones: hrZones,
  );

  test('the Preferences row follows the choices the app applies', () async {
    final controller = await newController();
    await controller.load();

    await display.apply(
      units: 'imperial',
      timeFormat: '12h',
      weekStart: 'sunday',
    );

    expect(controller.units, 'imperial');
    expect(controller.timeFormat, '12h');
    expect(controller.weekStart, 'sunday');
  });

  test('starts in loading before the profile arrives', () async {
    final pending = Completer<UserProfileDetails>();
    when(() => profile.fetchProfile()).thenAnswer((_) => pending.future);
    final controller = await newController();

    final load = controller.load();
    expect(controller.pageState, SettingsHubPageState.loading);

    pending.complete(_details);
    await load;
  });

  test('a served profile draws the list', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    final controller = await newController();

    await controller.load();

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.preferencesFailed, isFalse);
    expect(controller.pageState, SettingsHubPageState.list);
    expect(controller.units, 'metric');
    expect(controller.timeFormat, '24h');
    expect(controller.weekStart, 'monday');
  });

  test('the Heart-rate zones row reads the provider profile', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    final controller = await newController();

    await controller.load();

    expect(controller.hrZones.value?.maxHr, 185);
    expect(
      SettingsHubCopy.heartRateZonesValue(controller.hrZones.value),
      'Max 185 \u00b7 manual',
    );
    expect(
      SettingsHubCopy.heartRateZonesValue(
        const HrZoneProfile(maxHr: 190, source: MaxHrSource.fallback),
      ),
      'Max 190 \u00b7 default',
    );
  });

  test('the About row reads the installed version', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    final controller = await newController();

    await controller.load();

    expect(controller.version, '1.0.2');
  });

  test('a failed profile read is the warning state', () async {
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

  test('offline comes before the warning', () async {
    when(() => profile.fetchProfile()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/profile',
      ),
    );
    connectivity.markSavedCopy(DateTime.utc(2026, 12, 11, 10));
    final controller = await newController();

    await controller.load();

    expect(controller.pageState, SettingsHubPageState.offline);
  });
}
