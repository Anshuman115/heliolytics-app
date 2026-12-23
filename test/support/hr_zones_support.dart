import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/services/api/api_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockHrZonesService extends Mock
    with _ServiceLifecycle
    implements HrZonesService {}

class MockHrZonesApi extends Mock implements ApiService {}

/// A manual maximum of 186 bpm, the profile the live workout tests run on.
const HrZoneProfile testHrZoneProfile = HrZoneProfile(
  maxHr: 186,
  source: MaxHrSource.manual,
);

/// A provider that has already resolved [profile], for code that only reads
/// the result.
MockHrZonesService resolvedHrZones([
  HrZoneProfile profile = testHrZoneProfile,
]) {
  final zones = MockHrZonesService();
  when(() => zones.current).thenReturn(Rxn<HrZoneProfile>(profile));
  when(() => zones.onPhone).thenReturn(profile);
  when(zones.resolve).thenAnswer((_) async => profile);
  return zones;
}

/// A real provider that never reaches a server, so it works the maximum out
/// from [profile] and [settings] alone.
HrZonesService offlineHrZones({
  required ProfileService profile,
  required SettingsStore settings,
  DateTime Function()? now,
}) {
  final api = MockHrZonesApi();
  when(() => api.demo).thenReturn(true);
  return HrZonesService(
    api: api,
    profile: profile,
    settings: settings,
    now: now,
  );
}
