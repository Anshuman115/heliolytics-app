import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/data/models/backup_status.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/models/export_job.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/backup/backup_capabilities_service.dart';
import 'package:heliolytics/data/services/backup/backup_settings_storage.dart';
import 'package:heliolytics/data/services/backup/export_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/modules/settings_hub/controllers/settings_hub_controller.dart';
import 'package:heliolytics/modules/settings_hub/views/settings_hub_copy.dart';

import '../../../support/memory_settings.dart';

import '../../../support/test_server.dart';

class _MockProfile extends Mock implements ProfileService {}

class _MockExports extends Mock implements ExportService {}

class _MockHrZones extends Mock implements HrZonesService {}

BackupSettingsStorage _goodSettings() {
  final storage = BackupSettingsStorage(testSettings);
  storage
    ..daily.value = true
    ..folder.value = 'Documents/Heliolytics'
    ..jobId.value = 'exp_01';
  return storage;
}

ExportJob _goodJob() => ExportJob(
  jobId: 'exp_01',
  state: ExportState.ready,
  percent: 100,
  sizeBytes: 14200000,
  tableCount: 31,
  runs30: [ExportRun(at: DateTime.utc(2026, 12, 5, 3), ok: true)],
);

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

final DateTime _now = DateTime.utc(2026, 12, 11, 9, 30);

void main() {
  late _MockProfile profile;
  late _MockExports exports;
  late _MockHrZones hrZones;
  late BackupSettingsStorage settings;
  late ConnectivityState connectivity;
  late DisplayPrefsService display;

  setUp(() {
    display = DisplayPrefsService(testSettings);
    profile = _MockProfile();
    exports = _MockExports();
    hrZones = _MockHrZones();
    settings = _goodSettings();
    connectivity = ConnectivityState();
    when(() => exports.status(any())).thenAnswer((_) async => _goodJob());
    when(() => hrZones.resolve()).thenAnswer(
      (_) async => const HrZoneProfile(maxHr: 185, source: MaxHrSource.manual),
    );
  });

  Future<SettingsHubController> newController({
    int additionalFixes = 0,
    bool canBackUp = true,
  }) async => SettingsHubController(
    profile: profile,
    version: await _version(),
    connectivity: connectivity,
    exports: exports,
    settings: settings,
    capabilities: BackupCapabilitiesService(testServer())..demo = canBackUp,
    display: display,
    hrZones: hrZones,
    additionalFixes: additionalFixes,
    now: () => _now,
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

  test('a row wired by a later ticket adds to the count', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    final controller = await newController(additionalFixes: 1);

    await controller.load();

    expect(controller.fixCount, 1);
    expect(controller.pageState, SettingsHubPageState.warning);
  });

  test('a failed last run is one fix for the Data row', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    when(() => exports.status(any())).thenAnswer(
      (_) async => ExportJob(
        jobId: 'exp_01',
        state: ExportState.ready,
        runs30: [
          ExportRun(
            at: DateTime.utc(2026, 12, 5, 3),
            ok: false,
            errorCode: 'folder_missing',
          ),
        ],
      ),
    );
    final controller = await newController();

    await controller.load();

    expect(controller.dataNeedsFix, isTrue);
    expect(controller.backupStatus?.outcome, BackupOutcome.failed);
    expect(controller.fixCount, 1);
    expect(controller.pageState, SettingsHubPageState.warning);
  });

  test('a phone that cannot back up yet has no backup fix', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    settings.folder.value = null;
    final controller = await newController(canBackUp: false);

    await controller.load();

    expect(controller.dataNeedsFix, isFalse);
    expect(controller.fixCount, 0);
    expect(controller.pageState, SettingsHubPageState.list);
  });

  test('a missing folder is one fix for the Data row', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    settings.folder.value = null;
    final controller = await newController();

    await controller.load();

    expect(controller.dataNeedsFix, isTrue);
    expect(
      SettingsHubCopy.dataValue(status: controller.backupStatus),
      SettingsHubCopy.dataNoFolder,
    );
    expect(controller.fixCount, 1);
  });

  test(
    'a status read failure marks the row without failing the page',
    () async {
      when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
      when(() => exports.status(any())).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/exports',
        ),
      );
      final controller = await newController();

      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.dataNeedsFix, isTrue);
      expect(controller.backupStatus?.outcome, BackupOutcome.unavailable);
      expect(controller.fixCount, 1);
    },
  );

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

  test('a folder with no run yet is not a fix', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    when(
      () => exports.status(any()),
    ).thenAnswer((_) async => const ExportJob(jobId: 'exp_01', tables: []));
    final controller = await newController();

    await controller.load();

    expect(controller.backup.value?.outcome, BackupOutcome.notRun);
    expect(
      SettingsHubCopy.dataValue(status: controller.backupStatus),
      SettingsHubCopy.dataNotRun,
    );
    expect(controller.dataNeedsFix, isFalse);
    expect(controller.fixCount, 0);
    expect(controller.pageState, SettingsHubPageState.list);
  });

  test('a cancelled last run is not a fix', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    when(() => exports.status(any())).thenAnswer(
      (_) async => ExportJob(
        jobId: 'exp_01',
        state: ExportState.failed,
        error: 'cancelled',
        runs30: [
          ExportRun(
            at: DateTime.utc(2026, 12, 10, 3),
            ok: false,
            errorCode: 'cancelled',
          ),
        ],
      ),
    );
    final controller = await newController();

    await controller.load();

    expect(controller.backup.value?.outcome, BackupOutcome.cancelled);
    expect(controller.dataNeedsFix, isFalse);
    expect(
      SettingsHubCopy.dataValue(status: controller.backupStatus),
      startsWith(SettingsHubCopy.dataCancelled),
    );
    expect(controller.fixCount, 0);
  });

  test('a failed status read keeps the last run and marks it stale', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    final controller = await newController();
    await controller.load();
    final lastRun = controller.backupLastRunAt;
    expect(lastRun, isNotNull);

    when(() => exports.status(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/exports',
      ),
    );
    await controller.load();

    expect(controller.backupLastRunAt, lastRun);
    expect(controller.backup.value?.stale, isTrue);
    expect(controller.backup.value?.outcome, BackupOutcome.unavailable);
    expect(controller.dataStale, isTrue);
    expect(controller.dataNeedsFix, isTrue);
    expect(controller.fixCount, 1);
  });

  test('an older status read never replaces a newer one', () async {
    when(() => profile.fetchProfile()).thenAnswer((_) async => _details);
    final first = Completer<ExportJob>();
    final second = Completer<ExportJob>();
    var calls = 0;
    when(() => exports.status(any())).thenAnswer((_) {
      calls++;
      return calls == 1 ? first.future : second.future;
    });
    final controller = await newController();

    final older = controller.load();
    final newer = controller.load();
    second.complete(
      ExportJob(
        jobId: 'exp_01',
        state: ExportState.ready,
        runs30: [ExportRun(at: DateTime.utc(2026, 12, 11, 3), ok: true)],
      ),
    );
    await newer;
    first.complete(
      ExportJob(
        jobId: 'exp_01',
        state: ExportState.ready,
        runs30: [
          ExportRun(
            at: DateTime.utc(2026, 12, 9, 3),
            ok: false,
            errorCode: 'folder_missing',
          ),
        ],
      ),
    );
    await older;

    expect(controller.backup.value?.outcome, BackupOutcome.saved);
    expect(controller.backupLastRunAt, DateTime.utc(2026, 12, 11, 3));
  });
}
