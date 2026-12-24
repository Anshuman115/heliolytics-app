import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/export_job.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/data/services/backup/export_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/modules/settings_hub/controllers/settings_hub_controller.dart';

import '../../support/memory_settings.dart';
import '../../support/test_server.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockProfile extends Mock
    with _ServiceLifecycle
    implements ProfileService {}

class _MockExports extends Mock
    with _ServiceLifecycle
    implements ExportService {}

class _MockHrZones extends Mock
    with _ServiceLifecycle
    implements HrZonesService {}

const HrZoneProfile manualHrZonesProfile = HrZoneProfile(
  maxHr: 185,
  source: MaxHrSource.manual,
);

/// The backup the hub's Data row reads: a folder and an ok last run.
BackupSettingsStorage goodBackupSettings() {
  final storage = BackupSettingsStorage(testSettings);
  storage
    ..daily.value = true
    ..folder.value = 'Documents/Heliolytics'
    ..jobId.value = 'exp_01';
  return storage;
}

/// A phone that can back up, which only a demo build can today.
BackupCapabilitiesService demoBackupCapabilities() =>
    BackupCapabilitiesService(testServer())..demo = true;

/// The clock every hub frame and test reads, so ages are fixed.
final DateTime hubNow = DateTime.utc(2026, 12, 11, 9, 30);

ExportJob goodBackupJob({DateTime? at}) => ExportJob(
  jobId: 'exp_01',
  state: ExportState.ready,
  percent: 100,
  sizeBytes: 14200000,
  tableCount: 31,
  tables: const ['heart_rate', 'sleep_session', 'stress'],
  runs30: [
    ExportRun(
      at: at ?? hubNow.subtract(const Duration(hours: 12)),
      ok: true,
      records: 120000,
      settings: 12,
      sizeBytes: 14200000,
      tableCount: 31,
    ),
  ],
);

/// The job the hub's warning frame reads: a folder gone three days ago.
ExportJob failedBackupJob() => ExportJob(
  jobId: 'exp_01',
  state: ExportState.ready,
  percent: 100,
  sizeBytes: 14200000,
  tableCount: 31,
  runs30: [
    ExportRun(
      at: hubNow.subtract(const Duration(days: 3)),
      ok: false,
      errorCode: 'folder_missing',
    ),
  ],
);

const String hubDay = '2026-12-11';

const UserProfileDetails hubProfile = UserProfileDetails(
  units: 'metric',
  timeFormat: '24h',
  weekStart: 'monday',
  heightCm: 178,
  weightKg: 72,
);

/// Registers the Settings hub's services and controller over mocks.
class SettingsHubFixture {
  SettingsHubFixture._({
    required this.profile,
    required this.version,
    required this.connectivity,
    required this.exports,
    required this.settings,
    required this.display,
    required this.hrZones,
    this.additionalFixes = 0,
  });

  final ProfileService profile;
  final AppVersionService version;
  final ConnectivityState connectivity;
  final ExportService exports;
  final BackupSettingsStorage settings;
  final DisplayPrefsService display;
  final HrZonesService hrZones;
  final int additionalFixes;

  static SettingsHubFixture _base({int additionalFixes = 0}) {
    final profile = _MockProfile();
    when(() => profile.fetchProfile()).thenAnswer((_) async => hubProfile);
    final version = AppVersionService()..version.value = '1.0.2';
    final exports = _MockExports();
    when(() => exports.status(any())).thenAnswer((_) async => goodBackupJob());
    final hrZones = _MockHrZones();
    when(() => hrZones.resolve()).thenAnswer((_) async => manualHrZonesProfile);
    return SettingsHubFixture._(
      profile: profile,
      version: version,
      connectivity: ConnectivityState(),
      exports: exports,
      settings: goodBackupSettings(),
      display: DisplayPrefsService(testSettings),
      hrZones: hrZones,
      additionalFixes: additionalFixes,
    );
  }

  factory SettingsHubFixture.list() => _base();

  factory SettingsHubFixture.warning() {
    final fixture = _base();
    when(
      () => fixture.exports.status(any()),
    ).thenAnswer((_) async => failedBackupJob());
    return fixture;
  }

  factory SettingsHubFixture.offline() {
    final fixture = _base();
    fixture.connectivity.markSavedCopy(DateTime(2026, 12, 11, 9));
    return fixture;
  }

  factory SettingsHubFixture.loading() {
    final fixture = _base();
    when(
      () => fixture.profile.fetchProfile(),
    ).thenAnswer((_) => Completer<UserProfileDetails>().future);
    return fixture;
  }

  /// Puts the services and starts the controller, as the route binding does.
  SettingsHubController put() {
    Get.put<ProfileService>(profile, permanent: true);
    Get.put<AppVersionService>(version, permanent: true);
    Get.put<ConnectivityState>(connectivity, permanent: true);
    Get.put<ExportService>(exports, permanent: true);
    Get.put<BackupSettingsStorage>(settings, permanent: true);
    Get.put<HrZonesService>(hrZones, permanent: true);
    return Get.put<SettingsHubController>(
      SettingsHubController(
        profile: profile,
        version: version,
        connectivity: connectivity,
        exports: exports,
        settings: settings,
        capabilities: demoBackupCapabilities(),
        display: display,
        hrZones: hrZones,
        additionalFixes: additionalFixes,
        now: () => hubNow,
      ),
    );
  }
}
