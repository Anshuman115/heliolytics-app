import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/modules/strap/views/strap_copy.dart';

import '../../sync_kinds/sync_kinds_test_support.dart';
import '../strap_test_support.dart';

void main() {
  tearDown(Get.reset);

  group('page states', () {
    test('connected', () async {
      final fixture = StrapFixture(
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        healthState: healthReady(reported: 85, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.connected);
    });

    test('ready never synced', () async {
      final fixture = StrapFixture(
        bandState: unlinked,
        initialBattery: 92,
        healthState: healthPhase(StrapHealthConfigPhase.idle),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.readyNeverSynced);
    });

    test('battery unknown on a connected strap', () async {
      final fixture = StrapFixture(
        initialBattery: null,
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        healthState: healthReady(reported: 85, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.batteryUnknown);
      expect(controller.batteryPercent.value, isNull);
    });

    test('upload complete after an accepted upload', () async {
      final fixture = StrapFixture(
        runState: stopped(const SyncAccepted()),
        initialBattery: 84,
        initialLastSyncAt: strapNow,
        healthState: healthReady(reported: 85, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.uploadComplete);
    });

    test('upload complete ends after a minute or when the link drops', () async {
      for (final (ago, link) in [
        (const Duration(minutes: 5), linked),
        (Duration.zero, unlinked),
      ]) {
        final controller = await StrapFixture(
          bandState: link,
          runState: stopped(const SyncAccepted()),
          initialLastSyncAt: strapNow.subtract(ago),
          healthState: healthReady(reported: 85, choice: 85),
        ).putAndLoad();

        expect(controller.state, isNot(StrapPageState.uploadComplete));
        Get.reset();
      }
    });

    test('an old Bluetooth refusal gives way once the radio is on', () async {
      final controller = await StrapFixture(
        runState: stopped(
          const SyncFailed('off', cause: SyncFailureCause.bluetoothOff),
        ),
        initialLastSyncAt: strapNow,
        healthState: healthReady(reported: 85, choice: 85),
      ).putAndLoad();

      expect(controller.state, StrapPageState.connected);
    });

    test('an upload the server needs more time for waits, and claims no lost '
        'network', () async {
      final controller = await StrapFixture(
        runState: stopped(
          const SyncFailed(
            'more time',
            hasPendingUpload: true,
            failureType: ApiFailureType.serverBusy,
            serverNeedsTime: true,
          ),
        ),
        initialHasPendingUpload: true,
        initialLastSyncAt: strapNow,
      ).putAndLoad();

      expect(controller.state, StrapPageState.uploadWaiting);
      expect(controller.uploadHeld, isTrue);
    });

    test('an upload held by the upload choices waits, with or without the run '
        'that held it, and claims no lost network', () async {
      for (final run in [
        stopped(
          const SyncFailed('held', hasPendingUpload: true, held: true),
        ),
        const SyncRunSnapshot(),
      ]) {
        final controller = await StrapFixture(
          runState: run,
          initialHasPendingUpload: true,
          initialUploadHeld: true,
          initialLastSyncAt: strapNow,
        ).putAndLoad();

        expect(controller.state, StrapPageState.uploadWaiting);
        expect(
          StrapCopy.uploadWaitingLine(
            controller.kinds,
            held: controller.uploadHeld,
          ),
          isNot(contains('No internet')),
        );
        Get.reset();
      }
    });

    test('nothing new is not upload complete', () async {
      final fixture = StrapFixture(
        runState: stopped(const SyncNothingNew()),
        initialLastSyncAt: strapNow,
        healthState: healthReady(reported: 85, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.connected);
    });

    test('spo2 loading while the settings read', () async {
      final fixture = StrapFixture(
        healthState: healthPhase(StrapHealthConfigPhase.loading),
        initialLastSyncAt: strapNow,
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.spo2Loading);
    });

    test('applying while the settings write', () async {
      final fixture = StrapFixture(
        healthState: healthReady(
          reported: 85,
          choice: 85,
          phase: StrapHealthConfigPhase.applying,
        ),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.applying);
    });

    test('strap unknown when the strap reports no settings', () async {
      final fixture = StrapFixture(
        healthState: healthReady(reported: null, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.strapUnknown);
      expect(controller.thresholdValue, StrapThresholdValue.notSet);
    });

    test('mismatch when the app and strap differ', () async {
      final fixture = StrapFixture(
        healthState: healthReady(reported: 90, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.mismatch);
      expect(controller.lowAlertChoice, 85);
      expect(controller.lowAlertReported, 90);
      expect(controller.healthCaption, StrapHealthCaption.mismatch);
    });

    test('upload failed while held bytes have no in-memory run', () async {
      final fixture = StrapFixture(
        initialHasPendingUpload: true,
        healthState: healthReady(reported: 85, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.uploadFailed);
      expect(controller.hasPendingUpload, isTrue);
      expect(controller.failureType, isNull);
      expect(controller.failureProgressPct, isNull);
    });

    test('upload failed while the bytes are held', () async {
      final fixture = StrapFixture(
        runState: stopped(
          const SyncFailed(
            'Server busy',
            hasPendingUpload: true,
            canRetryUpload: true,
            failureType: ApiFailureType.serverBusy,
          ),
        ),
        healthState: healthReady(reported: 85, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.uploadFailed);
      expect(controller.failureType, ApiFailureType.serverBusy);
    });

    test('a never-synced strap with no level is ready to connect', () async {
      final fixture = StrapFixture(
        bandState: unlinked,
        initialBattery: null,
        healthState: healthPhase(StrapHealthConfigPhase.idle),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.readyNeverSynced);
      expect(controller.batteryPercent.value, isNull);
    });

    test('spo2 error when the settings read failed', () async {
      final fixture = StrapFixture(
        healthState: healthPhase(StrapHealthConfigPhase.error),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.spo2Error);
      expect(controller.thresholdValue, StrapThresholdValue.failed);
      expect(controller.healthCaption, StrapHealthCaption.failed);
    });

    test('disconnected with history', () async {
      final fixture = StrapFixture(
        bandState: unlinked,
        initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.disconnected);
    });

    test('out of range only after a connection attempt failed', () async {
      final fixture = StrapFixture(
        bandState: unlinked,
        initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
      );
      final controller = await fixture.putAndLoad();
      expect(controller.state, StrapPageState.disconnected);
      expect(controller.outOfRange, isFalse);

      fixture.bandRx.value = const BandSessionSnapshot(
        linkState: BandLinkState.connecting,
      );
      expect(controller.outOfRange, isFalse);

      fixture.bandRx.value = unreachableBand;
      expect(controller.state, StrapPageState.disconnected);
      expect(controller.outOfRange, isTrue);

      // An explicit disconnect clears the snapshot's reason, not the session's.
      fixture.bandRx.value = unlinked;
      expect(controller.outOfRange, isTrue);

      fixture.bandRx.value = const BandSessionSnapshot(
        linkState: BandLinkState.connecting,
      );
      expect(controller.outOfRange, isFalse);
    });

    test('a failure that is not about range is not out of range', () async {
      final fixture = StrapFixture(
        bandState: const BandSessionSnapshot(
          linkState: BandLinkState.error,
          failure: BandFailure.bluetoothOff,
        ),
        initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.outOfRange, isFalse);
    });

    test('a failed attempt before the page opened still counts', () async {
      final fixture = StrapFixture(
        bandState: unreachableBand,
        initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.outOfRange, isTrue);
    });

    test('connecting while the link opens', () async {
      final fixture = StrapFixture(
        bandState: const BandSessionSnapshot(
          linkState: BandLinkState.connecting,
        ),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.connecting);
    });

    test('syncing with progress left', () async {
      final fixture = StrapFixture(
        runState: running(
          progress: 61,
          startedAt: strapNow.subtract(const Duration(minutes: 6)),
        ),
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        healthState: healthReady(reported: 85, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.syncing);
      expect(controller.syncProgressPct, 61);
      expect(controller.syncEstimateMinutes, 4);
    });

    test('sync error when the server rejected and holds nothing', () async {
      final fixture = StrapFixture(
        runState: stopped(
          const SyncFailed(
            'Cloud rejected',
            failureType: ApiFailureType.conflict,
          ),
        ),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.syncError);
      expect(controller.lastFailure?.failureType, ApiFailureType.conflict);
    });

    test('key required without a stored key', () async {
      final fixture = StrapFixture(
        initialHasKey: false,
        initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.keyRequired);
    });
  });

  group('state priority', () {
    test('an unreadable status beats a missing key', () async {
      final fixture = StrapFixture(
        initialHasKey: false,
        initialIdentityFails: true,
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.statusUnavailable);
      expect(controller.loadStatus.value, LoadStatus.failed);
    });

    test('a rejected key beats history', () async {
      final fixture = StrapFixture(
        initialAutomaticConnectBlocked: true,
        initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.keyRequired);
    });

    test('a rejected key beats a failed upload', () async {
      final fixture = StrapFixture(
        initialAutomaticConnectBlocked: true,
        runState: stopped(const SyncFailed('Held', hasPendingUpload: true)),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.keyRequired);
    });

    test('opening the link beats a running sync', () async {
      final fixture = StrapFixture(
        bandState: const BandSessionSnapshot(
          linkState: BandLinkState.connecting,
        ),
        runState: running(progress: 10),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.connecting);
    });

    test('a running sync beats a settings read', () async {
      final fixture = StrapFixture(
        runState: running(progress: 20),
        healthState: healthPhase(StrapHealthConfigPhase.loading),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.syncing);
    });

    test('a settings read beats the last upload result', () async {
      final fixture = StrapFixture(
        runState: stopped(const SyncAccepted()),
        healthState: healthPhase(StrapHealthConfigPhase.loading),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.spo2Loading);
    });

    test('a held upload beats a settings mismatch', () async {
      final fixture = StrapFixture(
        healthState: healthReady(reported: 90, choice: 85),
        runState: stopped(const SyncFailed('Held', hasPendingUpload: true)),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.uploadFailed);
    });

    test('a held upload beats a disconnected strap', () async {
      final fixture = StrapFixture(
        bandState: unlinked,
        runState: stopped(const SyncFailed('Held', hasPendingUpload: true)),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.uploadFailed);
    });

    test('a settings error beats an unknown battery', () async {
      final fixture = StrapFixture(
        initialBattery: null,
        healthState: healthPhase(StrapHealthConfigPhase.error),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.spo2Error);
    });

    test('a dropped link closes the live settings states', () async {
      final fixture = StrapFixture(
        healthState: healthReady(reported: 90, choice: 85),
        initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
      );
      final controller = await fixture.putAndLoad();
      expect(controller.state, StrapPageState.mismatch);

      fixture.bandRx.value = unlinked;
      fixture.healthRx.value = const StrapHealthConfigState(
        desired: StrapHealthDesiredState(allDay: true, lowAlert: 85),
      );

      expect(controller.state, StrapPageState.disconnected);
      expect(controller.healthConfig?.spo2LowAlert, 90);
      expect(controller.healthCaption, StrapHealthCaption.mismatch);
    });
  });

  group('threshold value', () {
    test('the app choice is drawn when the strap agrees', () async {
      final fixture = StrapFixture(
        healthState: healthReady(reported: 85, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.thresholdValue, StrapThresholdValue.chosen);
      expect(controller.lowAlertChoice, 85);
      expect(controller.healthCaption, StrapHealthCaption.agrees);
    });

    test('the saved choice wins over the default', () async {
      final fixture = StrapFixture(
        healthState: healthReady(reported: 90, choice: 90),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.lowAlertChoice, 90);
      expect(controller.thresholdValue, StrapThresholdValue.chosen);
      expect(controller.state, StrapPageState.connected);
    });

    test('the default choice is used before one is saved', () async {
      final fixture = StrapFixture(
        healthState: healthPhase(StrapHealthConfigPhase.idle),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.lowAlertChoice, StrapController.defaultLowAlert);
      // Nothing was read, so the default is not drawn as selected.
      expect(controller.lowAlertSelected, isNull);
      expect(controller.thresholdValue, StrapThresholdValue.unread);
      expect(controller.healthCaption, StrapHealthCaption.neverRead);
    });

    test('not set when the strap reported nothing', () async {
      final fixture = StrapFixture(
        healthState: healthReady(reported: null, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.thresholdValue, StrapThresholdValue.notSet);
      expect(controller.healthCaption, StrapHealthCaption.strapUnknown);
    });

    test('failed when the read failed', () async {
      final fixture = StrapFixture(
        healthState: healthPhase(StrapHealthConfigPhase.error),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.thresholdValue, StrapThresholdValue.failed);
      expect(controller.lowAlertReported, isNull);
    });

    test('reading and applying captions', () async {
      final loading = StrapFixture(
        healthState: healthPhase(StrapHealthConfigPhase.loading),
      );
      final applying = StrapFixture(
        healthState: healthReady(
          reported: 85,
          choice: 85,
          phase: StrapHealthConfigPhase.applying,
        ),
      );

      final loadingController = await loading.putAndLoad();
      expect(loadingController.healthCaption, StrapHealthCaption.reading);
      Get.reset();
      final applyingController = await applying.putAndLoad();
      expect(applyingController.healthCaption, StrapHealthCaption.applying);
      expect(applyingController.state, StrapPageState.applying);
    });

    test(
      'the all-day setting is unread until the strap reported once',
      () async {
        final fixture = StrapFixture(
          bandState: unlinked,
          healthState: const StrapHealthConfigState(),
        );
        final controller = await fixture.putAndLoad();
        expect(controller.allDayUnread, isTrue);
        expect(controller.healthCaption, StrapHealthCaption.neverRead);

        fixture.healthRx.value = healthReady(reported: 85, choice: 85);
        expect(controller.allDayUnread, isFalse);

        // After a drop the last report is kept, so it is no longer unread.
        fixture.healthRx.value = const StrapHealthConfigState();
        expect(controller.allDayUnread, isFalse);
      },
    );

    test('all-day choice falls back to the strap report', () async {
      final fixture = StrapFixture(
        healthState: const StrapHealthConfigState(
          phase: StrapHealthConfigPhase.ready,
          config: HealthConfigSnapshot(
            version: 3,
            spo2AllDay: false,
            sleepBreathing: true,
            spo2LowAlert: 85,
          ),
        ),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.allDayChoice, isFalse);
      expect(controller.allDayReported, isFalse);
    });
  });

  group('loading', () {
    test('reads the note for the day', () async {
      final fixture = StrapFixture(
        initialNote: 'pulling 61%',
        healthState: healthReady(reported: 85, choice: 85),
        initialLastSyncAt: strapNow,
      );

      final controller = await fixture.putAndLoad();

      expect(controller.note, 'pulling 61%');
      verify(() => fixture.notes.fetchDay(strapDayKey)).called(1);
    });

    test('a notes failure leaves the note null and the page ready', () async {
      final fixture = StrapFixture(
        initialNotesFail: true,
        healthState: healthReady(reported: 85, choice: 85),
        initialLastSyncAt: strapNow,
      );

      final controller = await fixture.putAndLoad();

      expect(controller.note, isNull);
      expect(controller.loadStatus.value, LoadStatus.ready);
      expect(controller.state, StrapPageState.connected);
    });

    test('an identity failure marks the status unavailable', () async {
      final fixture = StrapFixture(
        initialIdentityFails: true,
        initialNote: 'in range',
      );

      final controller = await fixture.putAndLoad();

      expect(controller.loadStatus.value, LoadStatus.failed);
      expect(controller.state, StrapPageState.statusUnavailable);
      expect(controller.note, 'in range');
    });

    test('a battery failure leaves the level unknown', () async {
      final fixture = StrapFixture(
        initialBatteryFails: true,
        healthState: healthReady(reported: 85, choice: 85),
        initialLastSyncAt: strapNow,
      );

      final controller = await fixture.putAndLoad();

      expect(controller.loadStatus.value, LoadStatus.ready);
      expect(controller.batteryPercent.value, isNull);
      expect(controller.state, StrapPageState.batteryUnknown);
    });

    test('a fetch whose upload failed is not the last sync', () async {
      final fixture = StrapFixture(bandState: unlinked);
      when(
        () => fixture.auth.readLastFetchAt(),
      ).thenAnswer((_) async => strapNow);

      final controller = await fixture.putAndLoad();

      expect(controller.lastSyncAt.value, isNull);
      expect(controller.state, StrapPageState.readyNeverSynced);
    });

    test('the battery follows the strap', () async {
      final fixture = StrapFixture(initialBattery: 84);
      final controller = await fixture.putAndLoad();

      fixture.batteryStatusRx.value = const StrapBatteryStatus(
        flags: 0,
        level: 12,
      );
      await pumpEventQueue();

      expect(controller.batteryPercent.value, 12);
    });

    test('a health read failure does not fail the page', () async {
      final fixture = StrapFixture(
        initialHealthLoadFails: true,
        healthState: healthReady(reported: 85, choice: 85),
        initialLastSyncAt: strapNow,
      );

      final controller = await fixture.putAndLoad();

      expect(controller.loadStatus.value, LoadStatus.ready);
      expect(controller.state, StrapPageState.connected);
    });

    test('health is read only while connected', () async {
      final connected = StrapFixture();
      final offlink = StrapFixture(bandState: unlinked);

      await connected.putAndLoad();
      verify(() => connected.health.load()).called(1);
      Get.reset();
      await offlink.putAndLoad();
      verifyNever(() => offlink.health.load());
    });

    test('the status, battery and note start together', () async {
      final fixture = StrapFixture();
      final statusGate = Completer<String?>();
      final noteGate = Completer<DayNotes>();
      when(() => fixture.auth.readMac()).thenAnswer((_) => statusGate.future);
      when(
        () => fixture.notes.fetchDay(strapDayKey),
      ).thenAnswer((_) => noteGate.future);
      final controller = fixture.put();
      await Future<void>.delayed(Duration.zero);

      verify(() => fixture.auth.readMac()).called(greaterThanOrEqualTo(1));
      verify(() => fixture.notes.fetchDay(strapDayKey)).called(1);

      statusGate.complete('AA:BB:CC:DD:EE:FF');
      noteGate.complete(
        const DayNotes(dayKey: strapDayKey, notes: {'strap.strap': 'x'}),
      );
      await controller.loaded;
      expect(controller.note, 'x');
    });
  });

  group('actions', () {
    test('Find starts the buzz and the next tap stops it', () async {
      final fixture = StrapFixture();
      final controller = await fixture.putAndLoad();

      await controller.findDevice();
      expect(controller.finding.value, isTrue);

      await controller.findDevice();
      expect(controller.finding.value, isFalse);
      verify(() => fixture.find.start()).called(1);
      verify(() => fixture.find.stop()).called(1);
    });

    test('sync now connects and refreshes the saved status', () async {
      final fixture = StrapFixture(bandState: unlinked);
      final controller = await fixture.putAndLoad();
      expect(controller.state, StrapPageState.readyNeverSynced);

      fixture.battery = 61;
      fixture.lastSyncDoneRx.value = strapNow;
      await controller.syncNow();

      verify(() => fixture.sync.manualSync()).called(1);
      expect(controller.batteryPercent.value, 61);
      expect(controller.lastSyncAt.value, strapNow);
    });

    test('sync now within 120 s of a success still checks the delta', () async {
      final fixture = StrapFixture(bandState: unlinked);
      fixture.lastSyncDoneRx.value = strapNow.subtract(
        const Duration(seconds: 119),
      );
      final controller = await fixture.putAndLoad();

      await controller.syncNow();

      verify(() => fixture.sync.manualSync()).called(1);
    });

    test('sync now with no full sync on record syncs', () async {
      final fixture = StrapFixture(bandState: unlinked);
      final controller = await fixture.putAndLoad();

      await controller.syncNow();

      verify(() => fixture.sync.manualSync()).called(1);
    });

    test('sync now while a run is active joins that run', () async {
      final fixture = StrapFixture(runState: running(progress: 30));
      final controller = await fixture.putAndLoad();

      await controller.syncNow();

      verify(() => fixture.sync.manualSync()).called(1);
    });

    test('Bluetooth off says so and offers the radio action', () async {
      final fixture = StrapFixture(bandState: unlinked)
        ..bluetooth = BandRadioState.off;
      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.bluetoothOff);

      await controller.syncNow();
      expect(controller.bluetoothState.value, BandRadioState.off);

      fixture.emitBluetooth(BandRadioState.ready);
      await pumpEventQueue();
      expect(controller.bluetoothState.value, BandRadioState.ready);
    });

    test('a missing permission is asked for, then the sync runs', () async {
      final fixture = StrapFixture(bandState: unlinked)
        ..nearby = SetupPermissionStatus.askable;
      when(() => fixture.permissions.requestNearby()).thenAnswer((_) async {
        fixture.nearby = SetupPermissionStatus.granted;
      });
      final controller = await fixture.putAndLoad();
      expect(controller.state, StrapPageState.permissionMissing);
      expect(controller.nearbyBlocked, isFalse);

      await controller.allowNearby();

      verify(() => fixture.sync.manualSync()).called(1);
      expect(controller.state, isNot(StrapPageState.permissionMissing));
    });

    test('a final refusal leads to the phone settings', () async {
      final fixture = StrapFixture(bandState: unlinked)
        ..nearby = SetupPermissionStatus.askable;
      when(() => fixture.permissions.requestNearby()).thenAnswer((_) async {
        fixture.nearby = SetupPermissionStatus.blocked;
      });
      when(() => fixture.permissions.openSettings()).thenAnswer((_) async {});
      final controller = await fixture.putAndLoad();

      await controller.allowNearby();
      expect(controller.nearbyBlocked, isTrue);
      verifyNever(() => fixture.permissions.openSettings());

      await controller.allowNearby();
      verify(() => fixture.permissions.openSettings()).called(1);
      verifyNever(() => fixture.sync.manualSync());

      // Allowed in the settings; the app comes back.
      fixture.nearby = SetupPermissionStatus.granted;
      controller.resumed();
      await pumpEventQueue();
      expect(controller.state, StrapPageState.readyNeverSynced);
    });

    test('a radio read that began before a radio event never wins', () async {
      final fixture = StrapFixture(bandState: unlinked);
      final controller = await fixture.putAndLoad();

      final staleReady = Completer<BandRadioState>();
      when(
        () => fixture.band.bluetoothState(),
      ).thenAnswer((_) => staleReady.future);
      final run = controller.syncNow();
      await pumpEventQueue();
      fixture.radioChanges.add(BandRadioState.off);
      await pumpEventQueue();
      staleReady.complete(BandRadioState.ready);
      await run;

      expect(controller.bluetoothState.value, BandRadioState.off);

      when(() => fixture.band.bluetoothState()).thenThrow(Exception('read'));
      await controller.retryStatus();

      expect(controller.bluetoothState.value, BandRadioState.off);
    });

    test('retry upload resends the held bytes', () async {
      final fixture = StrapFixture(
        runState: stopped(const SyncFailed('Held', hasPendingUpload: true)),
      );
      final controller = await fixture.putAndLoad();

      await controller.retryUpload();

      verify(() => fixture.sync.retryLastUpload()).called(1);
    });

    test('a refused upload says why', () async {
      final fixture = StrapFixture(initialHasPendingUpload: true);
      when(() => fixture.sync.retryLastUpload()).thenAnswer(
        (_) async => const SyncFailed('Waiting for Wi-Fi.'),
      );
      final controller = await fixture.putAndLoad();

      await controller.retryUpload();

      expect(controller.refusal.value, 'Waiting for Wi-Fi.');
    });

    test('read again names what holds the strap', () async {
      final fixture = StrapFixture(
        bandState: const BandSessionSnapshot(
          linkState: BandLinkState.connected,
          activeOp: BandSessionOp.dump,
        ),
      );
      final controller = await fixture.putAndLoad();
      clearInteractions(fixture.health);

      await controller.readAgain();

      expect(controller.refusal.value, isNotNull);
      verifyNever(() => fixture.health.load());
    });

    test('a settings failure ends once the settings read again', () async {
      final fixture = StrapFixture(
        runState: stopped(
          const SyncFailed(
            'Settings failed',
            cause: SyncFailureCause.strapSettings,
          ),
        ),
      );
      final controller = await fixture.putAndLoad();
      expect(controller.state, StrapPageState.settingsFailed);

      fixture.healthRx.value = healthReady(reported: 85, choice: 85);
      await pumpEventQueue();

      expect(controller.state, StrapPageState.connected);
    });

    test('read again asks the settings service', () async {
      final fixture = StrapFixture(bandState: unlinked);
      final controller = await fixture.putAndLoad();

      await controller.readAgain();

      verify(() => fixture.health.load()).called(1);
      expect(controller.justRead.value, isFalse, reason: 'nothing was read');
    });

    test('a good read says so even when no value changed', () async {
      final fixture = StrapFixture();
      final controller = await fixture.putAndLoad();
      fixture.healthRx.value = healthReady(reported: 90, choice: 90);

      await controller.readAgain();

      expect(controller.justRead.value, isTrue);
    });

    test('retry status reloads the stored status', () async {
      final fixture = StrapFixture(initialIdentityFails: true);
      final controller = await fixture.putAndLoad();
      expect(controller.state, StrapPageState.statusUnavailable);

      fixture.identityFails = false;
      await controller.retryStatus();

      expect(controller.state, StrapPageState.connected);
      expect(controller.batteryPercent.value, 84);
    });

    test('progress and estimate follow the live run', () async {
      final fixture = StrapFixture(
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        healthState: healthReady(reported: 85, choice: 85),
      );
      final controller = await fixture.putAndLoad();
      expect(controller.syncEstimateMinutes, isNull);

      fixture.runRx.value = running(
        progress: 61,
        startedAt: strapNow.subtract(const Duration(minutes: 6)),
      );

      expect(controller.state, StrapPageState.syncing);
      expect(controller.syncProgressPct, 61);
      expect(controller.syncEstimateMinutes, 4);

      fixture.runRx.value = stopped(
        const SyncFailed(
          'Server busy',
          hasPendingUpload: true,
          failureType: ApiFailureType.serverBusy,
        ),
      );

      expect(controller.state, StrapPageState.uploadFailed);
      expect(controller.failureProgressPct, 61);
    });

    test(
      'the estimate is null below five per cent and zero at the end',
      () async {
        final fixture = StrapFixture();
        final controller = await fixture.putAndLoad();

        fixture.runRx.value = running(
          progress: 4,
          startedAt: strapNow.subtract(const Duration(minutes: 4)),
        );
        expect(controller.syncEstimateMinutes, isNull);

        fixture.runRx.value = running(
          progress: 5,
          startedAt: strapNow.subtract(const Duration(minutes: 4)),
        );
        expect(controller.syncEstimateMinutes, 76);

        fixture.runRx.value = running(
          progress: 100,
          startedAt: strapNow.subtract(const Duration(minutes: 4)),
        );
        expect(controller.syncEstimateMinutes, 0);
      },
    );
  });

  group('sync by kind and sync failures', () {
    SyncRunSnapshot failed(
      SyncFailureCause cause, {
      bool pending = false,
      ApiFailureType? type,
    }) => stopped(
      SyncFailed(
        'Sync failed',
        cause: cause,
        hasPendingUpload: pending,
        canRetryUpload: pending,
        failureType: type,
      ),
    );

    Future<StrapController> load({
      SyncRunSnapshot run = const SyncRunSnapshot(),
      SyncKindsSnapshot? kinds,
    }) => StrapFixture(
      runState: run,
      kindsState: kinds,
      initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
      healthState: healthReady(reported: 85, choice: 85),
    ).putAndLoad();

    test('a run open with no kind reached is preparing', () async {
      final controller = await load(
        run: running(phase: SyncPhase.connecting),
        kinds: kindsWith(),
      );

      expect(controller.state, StrapPageState.preparing);
      expect(controller.kindsHero, isTrue);
      expect(controller.kinds.position, 0);
    });

    test(
      'a run open with a kind pulling is syncing with the kind dots',
      () async {
        final controller = await load(
          run: running(progress: 61),
          kinds: kindsWith(
            done: [SyncKind.activity, SyncKind.heartRate],
            pulling: SyncKind.sleep,
          ),
        );

        expect(controller.state, StrapPageState.syncing);
        expect(controller.kindsHero, isTrue);
        expect(controller.kinds.current, SyncKind.sleep);
        expect(controller.kinds.position, 3);
      },
    );

    test('the kind being read comes from the run snapshot', () async {
      final controller = await load(
        run: running(
          progress: 14,
          kind: SyncKind.workouts,
          kindPosition: 3,
          kindTotal: 16,
          pages: 12,
          bytes: 1153433,
        ),
        kinds: kindsWith(done: firstKinds(2), pulling: SyncKind.workouts),
      );

      expect(controller.syncKind, SyncKind.workouts);
      expect(controller.syncProgressPct, 14);
      expect(controller.kinds.position, 3);
    });

    test('a run with no per-kind data keeps the progress bar card', () async {
      final controller = await load(run: running(progress: 61));

      expect(controller.state, StrapPageState.syncing);
      expect(controller.kindsHero, isFalse);
    });

    test('an accepted run with kinds is done and draws the dots', () async {
      final controller = await StrapFixture(
        runState: stopped(const SyncAccepted()),
        kindsState: kindsWith(done: SyncKind.values),
        initialLastSyncAt: strapNow,
        healthState: healthReady(reported: 85, choice: 85),
      ).putAndLoad();

      expect(controller.state, StrapPageState.uploadComplete);
      expect(controller.kindsHero, isTrue);
    });

    test('a drop after six kinds is a dropped link with the count', () async {
      final controller = await load(
        run: failed(SyncFailureCause.linkDropped),
        kinds: kindsWith(done: firstKinds(6), failed: [SyncKind.hrRecovery]),
      );

      expect(controller.state, StrapPageState.linkDropped);
      expect(controller.kindsHero, isTrue);
      expect(controller.kinds.doneCount, 6);
    });

    test('a drop before any kind is an interrupted sync', () async {
      final controller = await load(
        run: failed(SyncFailureCause.linkDropped),
        kinds: kindsWith(),
      );

      expect(controller.state, StrapPageState.syncInterrupted);
      expect(controller.kindsHero, isFalse);
    });

    test('a held upload with no server answer waits for the network', () async {
      final controller = await load(
        run: failed(SyncFailureCause.other, pending: true),
        kinds: kindsWith(done: SyncKind.values),
      );

      expect(controller.state, StrapPageState.uploadWaiting);
      expect(controller.kindsHero, isTrue);
    });

    test('a held upload the server refused is an upload failure', () async {
      final controller = await load(
        run: failed(
          SyncFailureCause.other,
          pending: true,
          type: ApiFailureType.serverBusy,
        ),
        kinds: kindsWith(done: SyncKind.values),
      );

      expect(controller.state, StrapPageState.uploadFailed);
    });

    test(
      'a held upload with no kinds, after a restart, is an upload failure',
      () async {
        final controller = await load(
          run: failed(SyncFailureCause.other, pending: true),
        );

        expect(controller.state, StrapPageState.uploadFailed);
      },
    );

    test('each typed cause has its own page state', () async {
      final states = {
        SyncFailureCause.bandBusy: StrapPageState.strapBusy,
        SyncFailureCause.strapSettings: StrapPageState.settingsFailed,
      };
      for (final entry in states.entries) {
        final controller = await load(run: failed(entry.key));
        expect(controller.state, entry.value, reason: entry.key.name);
        Get.reset();
      }
    });

    test(
      'an untyped stop with no server answer is a generic failure',
      () async {
        final controller = await load(run: failed(SyncFailureCause.other));

        expect(controller.state, StrapPageState.syncFailed);
      },
    );

    test('an untyped stop the server answered is the cloud error', () async {
      final controller = await load(
        run: failed(SyncFailureCause.other, type: ApiFailureType.clientError),
      );

      expect(controller.state, StrapPageState.syncError);
    });

    test(
      'the page follows the kinds as the orchestrator publishes them',
      () async {
        final fixture = StrapFixture(
          runState: running(phase: SyncPhase.fetching),
          kindsState: kindsWith(),
          initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
          healthState: healthReady(reported: 85, choice: 85),
        );
        final controller = await fixture.putAndLoad();
        expect(controller.state, StrapPageState.preparing);

        fixture.kindsRx.value = kindsWith(pulling: SyncKind.restingHr);
        await Future<void>.delayed(Duration.zero);

        expect(controller.state, StrapPageState.syncing);
      },
    );
  });

  group('a stopped sync names its real cause', () {
    SyncRunSnapshot stoppedWith({
      SyncFailureCause cause = SyncFailureCause.other,
      BandSessionOp? heldBy,
      ApiFailureType? type,
    }) => stopped(
      SyncFailed(
        'Sync failed',
        cause: cause,
        heldBy: heldBy,
        failureType: type,
      ),
    );

    test('a strap that was not reached is out of range', () async {
      for (final lastSync in [
        strapNow.subtract(const Duration(minutes: 19)),
        null,
      ]) {
        final fixture = StrapFixture(
          bandState: unreachableBand,
          runState: stoppedWith(),
          initialLastSyncAt: lastSync,
          healthState: healthPhase(StrapHealthConfigPhase.idle),
        );

        final controller = await fixture.putAndLoad();

        expect(controller.state, StrapPageState.disconnected);
        expect(controller.outOfRange, isTrue);
        expect(StrapCopy.heroNote(controller.state), isNull);
        Get.reset();
      }
    });

    test('a server answer still reads as the cloud error', () async {
      final fixture = StrapFixture(
        bandState: unreachableBand,
        runState: stoppedWith(type: ApiFailureType.clientError),
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 19)),
        healthState: healthPhase(StrapHealthConfigPhase.idle),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.syncError);
    });

    test('a strap held by live HR names live HR', () async {
      final fixture = StrapFixture(
        runState: stoppedWith(
          cause: SyncFailureCause.bandBusy,
          heldBy: BandSessionOp.liveHr,
        ),
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 19)),
        healthState: healthReady(reported: 85, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.strapBusy);
      expect(controller.busyHeldBy, BandSessionOp.liveHr);
      expect(
        StrapCopy.busyLine(controller.busyHeldBy),
        'Stop live HR before syncing',
      );
      expect(StrapCopy.heroNote(controller.state), isNull);
      expect(StrapCopy.primary(controller.state), StrapCopy.retrySync);
    });

    test('a strap running its own workout says so', () async {
      final fixture = StrapFixture(
        runState: stoppedWith(cause: SyncFailureCause.bandBusy),
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 19)),
        healthState: healthReady(reported: 85, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.state, StrapPageState.strapBusy);
      expect(
        StrapCopy.busyLine(controller.busyHeldBy),
        'Stop the workout on the strap, then retry.',
      );
      expect(StrapCopy.heroNote(controller.state), isNull);
    });
  });

  group('the low-alert choice before the user picks one', () {
    test('adopts what the strap reports, with no mismatch', () async {
      final fixture = StrapFixture(
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 19)),
        healthState: healthReady(reported: 90, choice: null),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.lowAlertChoice, 90);
      expect(controller.healthCaption, StrapHealthCaption.agrees);
      expect(controller.state, StrapPageState.connected);
    });

    test('a saved choice that differs is still a mismatch', () async {
      final fixture = StrapFixture(
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 19)),
        healthState: healthReady(reported: 90, choice: 85),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.lowAlertChoice, 85);
      expect(controller.state, StrapPageState.mismatch);
    });

    test('falls back to the default when the strap reports nothing', () async {
      final fixture = StrapFixture(
        healthState: healthReady(reported: null, choice: null),
      );

      final controller = await fixture.putAndLoad();

      expect(controller.lowAlertChoice, StrapController.defaultLowAlert);
    });
  });

  group('the relative sync time', () {
    test('a resume reads the clock again', () async {
      var now = strapNow;
      final fixture = StrapFixture(
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 19)),
        healthState: healthReady(reported: 85, choice: 85),
      );
      final controller = await fixture.putAndLoad(now: () => now);
      expect(controller.syncedAgo, const Duration(minutes: 19));

      now = strapNow.add(const Duration(hours: 2));
      fixture.lastSyncDoneRx.value = now.subtract(const Duration(minutes: 3));
      controller.tick();

      expect(controller.clock.value, now);
      expect(controller.syncedAgo, const Duration(minutes: 3));
    });

    test('a run that ends moves the last sync time', () async {
      var now = strapNow;
      final fixture = StrapFixture(
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 19)),
        healthState: healthReady(reported: 85, choice: 85),
      );
      final controller = await fixture.putAndLoad(now: () => now);

      now = strapNow.add(const Duration(minutes: 5));
      fixture.lastSyncDoneRx.value = now;
      fixture.runRx.value = stopped(const SyncAccepted());
      await pumpEventQueue();

      expect(controller.syncedAgo, Duration.zero);
    });
  });

  group('strap health group', () {
    Future<StrapFixture> loaded({
      BandSessionSnapshot bandState = linked,
      SyncRunSnapshot runState = const SyncRunSnapshot(),
      Map<StrapHealthSetting, StrapHealthReading> readings = const {},
    }) async {
      final fixture = StrapFixture(
        bandState: bandState,
        runState: runState,
        healthState: healthReady(reported: 85, choice: 85),
      );
      fixture.readings.addAll(readings);
      await fixture.putAndLoad();
      return fixture;
    }

    test('is read after the SpO2 settings and again on Read again', () async {
      final fixture = await loaded();
      await pumpEventQueue();
      verifyInOrder([
        () => fixture.health.load(),
        () => fixture.settings.refresh(),
      ]);

      await Get.find<StrapController>().readAgain();

      verify(() => fixture.settings.refresh()).called(1);
    });

    test('is not read while disconnected or syncing', () async {
      final offline = await loaded(bandState: unlinked);
      verifyNever(() => offline.settings.refresh());
      Get.reset();

      final syncing = await loaded(runState: running(progress: 10));
      verifyNever(() => syncing.settings.refresh());
    });

    test('is read once a sync has connected the strap', () async {
      final fixture = await loaded(bandState: unlinked);
      fixture.bandRx.value = linked;
      fixture.runRx.value = running(progress: 10);
      await pumpEventQueue();
      verifyNever(() => fixture.settings.refresh());

      fixture.runRx.value = stopped(const SyncNothingNew());
      await pumpEventQueue();
      verify(() => fixture.settings.refresh()).called(1);
    });

    test('only a reading reported off is offered', () async {
      await loaded(
        readings: const {
          StrapHealthSetting.stress: StrapHealthOff(),
          StrapHealthSetting.detailedSleep: StrapHealthOn(),
          StrapHealthSetting.allDaySpo2: StrapHealthOff(),
        },
      );

      expect(Get.find<StrapController>().readingsOff, [
        StrapHealthSetting.stress,
      ]);
    });

    test('turning on the interval picks every minute, else the first', () async {
      final fixture = await loaded();
      final controller = Get.find<StrapController>();
      fixture.choices[StrapHealthSetting.interval] = [0xfe, 1, 5];

      await controller.turnOn(StrapHealthSetting.interval);
      fixture.choices[StrapHealthSetting.interval] = [5, 10];
      await controller.turnOn(StrapHealthSetting.interval);
      await controller.turnOn(StrapHealthSetting.stress);

      verifyInOrder([
        () => fixture.settings.setValue(StrapHealthSetting.interval, 1),
        () => fixture.settings.setValue(StrapHealthSetting.interval, 5),
        () => fixture.settings.setSwitch(StrapHealthSetting.stress, true),
      ]);
    });

    test('a second tap while a write runs is ignored', () async {
      final fixture = await loaded(
        readings: const {StrapHealthSetting.broadcast: StrapHealthOff()},
      );
      final controller = Get.find<StrapController>();
      final reply = Completer<List<StrapHealthUnconfirmed>>();
      when(
        () => fixture.settings.setSwitch(StrapHealthSetting.broadcast, true),
      ).thenAnswer((_) => reply.future);

      final first = controller.toggleSharing();
      await controller.toggleSharing();
      await controller.turnOn(StrapHealthSetting.stress);
      expect(controller.settingsLocked, isTrue);
      reply.complete(const []);
      await first;

      verify(
        () => fixture.settings.setSwitch(StrapHealthSetting.broadcast, true),
      ).called(1);
      verifyNever(
        () => fixture.settings.setSwitch(StrapHealthSetting.stress, true),
      );
      expect(controller.settingsLocked, isFalse);
    });

    test('a refused write keeps the old value and says why', () async {
      final fixture = await loaded(
        readings: const {StrapHealthSetting.broadcast: StrapHealthOff()},
      );
      final controller = Get.find<StrapController>();
      when(
        () => fixture.settings.setSwitch(StrapHealthSetting.broadcast, true),
      ).thenThrow(const StrapHealthSettingsFailure('The strap is busy.'));

      await controller.toggleSharing();

      expect(controller.sharing, isFalse);
      expect(
        StrapCopy.settingFailure(
          controller.settingFailureFor(StrapHealthSetting.broadcast),
        ),
        'The strap is busy.',
      );
    });

    test('an unconfirmed write says so', () async {
      final fixture = await loaded();
      final controller = Get.find<StrapController>();
      when(
        () => fixture.settings.setSwitch(StrapHealthSetting.stress, true),
      ).thenAnswer(
        (_) async => const [
          StrapHealthUnconfirmed(StrapHealthSetting.stress, 1, 0),
        ],
      );

      await controller.turnOn(StrapHealthSetting.stress);

      expect(
        StrapCopy.settingFailure(
          controller.settingFailureFor(StrapHealthSetting.stress),
        ),
        StrapCopy.settingNotConfirmed,
      );
    });

    test('SpO2 choices are those of the strap plus off, else the known value', () async {
      final fixture = await loaded();
      final controller = Get.find<StrapController>();
      fixture.choices[StrapHealthSetting.lowSpo2Alert] = [82, 88];
      expect(controller.lowAlertChoices, [0, 82, 88]);

      fixture.choices.clear();
      expect(controller.lowAlertChoices, [85]);
    });
  });
}
