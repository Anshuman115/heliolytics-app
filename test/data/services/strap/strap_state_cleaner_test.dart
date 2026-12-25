import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/storage/sync_clocks_storage.dart';
import 'package:heliolytics/data/services/storage/sync_kinds_storage.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session.dart';
import 'package:heliolytics/data/services/sync/pending_upload.dart';
import 'package:heliolytics/data/services/sync/pending_upload_store.dart';

import '../../../support/fake_band_radio.dart';
import '../../../support/fake_band_scanner.dart';
import '../../../support/memory_settings.dart';
import '../../../support/memory_store.dart';
import '../../../support/strap_state_cleaner_support.dart';
import '../../../support/test_server.dart';

const _mac = 'AA:BB:CC:DD:EE:01';

void main() {
  late MemoryStore secrets;
  late AuthKeyStorage auth;
  late MockBatteryReminder battery;
  late MockOffBody offBody;
  late MockHealthEvents healthEvents;
  late MockBackgroundLink backgroundLink;
  late SetupStateService setup;

  setUp(() {
    secrets = MemoryStore();
    auth = AuthKeyStorage(store: secrets, settings: testSettings);
    battery = MockBatteryReminder();
    offBody = MockOffBody();
    healthEvents = MockHealthEvents();
    backgroundLink = MockBackgroundLink();
    when(backgroundLink.forget).thenAnswer((_) async {});
    when(() => healthEvents.forgetStrap(any())).thenAnswer((_) async {});
    when(() => battery.clearFor(any())).thenAnswer((_) async {});
    when(() => offBody.forgetStrap(any())).thenAnswer((_) async {});
    setup = SetupStateService(
      server: testServer(),
      profiles: UserProfileStorage(testSettings),
      auth: auth,
      band: BandSessionService(
        session: BandSession(),
        auth: auth,
        radio: FakeBandRadio(),
        scanner: FakeBandScanner(),
      ),
      strapState: cleanerFor(
        auth,
        testSettings,
        battery: battery,
        offBody: offBody,
        healthEvents: healthEvents,
        backgroundLink: backgroundLink,
      ),
      onboardingDone: true,
      hasKey: true,
    );
  });

  test('Forget clears the strap state by the address read before the key '
      'goes', () async {
    await auth.saveMac(_mac);
    await auth.saveBattery(80);
    await auth.saveLastFetchAt(DateTime.utc(2026, 1, 1));
    await SyncClocksStorage(
      testSettings,
    ).saveSyncDone(DateTime.utc(2026, 1, 1));
    await SyncClocksStorage(
      testSettings,
    ).saveWorkoutRelinkDone(DateTime.utc(2026, 1, 1));
    await testSettings.set(SyncKindsStorage.storageKey, '{}');

    await setup.forgetStrap();

    verify(backgroundLink.forget).called(1);
    verify(() => battery.clearFor(_mac)).called(1);
    verify(() => offBody.forgetStrap(_mac)).called(1);
    verify(() => healthEvents.forgetStrap(_mac)).called(1);
    expect(await auth.readMac(), isNull);
    expect(await auth.readBattery(), isNull);
    expect(await auth.readLastFetchAt(), isNull);
    final clocks = SyncClocksStorage(testSettings);
    expect(clocks.lastSyncDone, isNull);
    expect(clocks.workoutRelinkDone, isTrue);
    expect(testSettings.getString(SyncKindsStorage.storageKey), isNull);
  });

  test('Forget keeps health history and the user settings', () async {
    await auth.saveMac(_mac);
    await testSettings.set('heliolytics.sport_history', 'kept');
    await testSettings.set('theme_mode', 'dark');

    await setup.forgetStrap();

    expect(testSettings.getString('heliolytics.sport_history'), 'kept');
    expect(testSettings.getString('theme_mode'), 'dark');
  });

  test('a pending upload survives Forget byte for byte', () async {
    final base = Directory.systemTemp.createTempSync('forget_pending');
    addTearDown(() => base.deleteSync(recursive: true));
    final store = FilePendingUploadStore(
      metadata: MemoryStore(),
      baseDirectory: () async => base,
    );
    final part = PendingUpload(
      sessionId: '1700000000',
      body: Uint8List.fromList([1, 2, 3, 250]),
      contentType: 'application/octet-stream',
      destination: 'https://api.example/key',
      deviceMac: _mac,
    );
    await store.save([part]);
    await auth.saveMac(_mac);

    await setup.forgetStrap();

    final loaded = await store.load();
    expect(loaded, hasLength(1));
    expect(loaded.single.sessionId, '1700000000');
    expect(loaded.single.deviceMac, _mac);
    expect(loaded.single.body, [1, 2, 3, 250]);
  });

  test('with no saved strap the address-free stores still clear', () async {
    await auth.saveBattery(55);

    await setup.forgetStrap();

    verifyNever(() => battery.clearFor(any()));
    expect(await auth.readBattery(), isNull);
  });
}
