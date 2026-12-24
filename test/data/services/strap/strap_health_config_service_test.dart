import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/sync/pending_upload_store.dart';
import 'package:heliolytics/data/services/sync/pending_upload.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import '../../../support/fake_band_scanner.dart';
import 'package:heliolytics/data/services/strap/link/band_session.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_preferences_storage.dart';

import 'health_config/health_config_service_test.dart'
    show FakeHealthPort, response;
import '../../../support/fake_band_radio.dart';
import '../../../support/memory_store.dart';
import '../../../support/memory_settings.dart';

class HealthBandLink extends BandLink {
  final FakeHealthPort port;
  bool ready = true;
  HealthBandLink(this.port) : super((_) {});
  @override
  bool get isCommsReady => ready;
  @override
  Future<Uint8List?> awaitEndpointPayload(
    int endpoint, {
    Duration timeout = const Duration(seconds: 4),
  }) => port.awaitEndpointPayload(endpoint, timeout: timeout);
  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) => port.sendEndpointPayload(
    endpoint,
    Uint8List.fromList(payload),
    encrypt: encrypt,
  );

  @override
  Future<void> disconnect() async {
    final wasReady = ready;
    ready = false;
    try {
      if (wasReady) await port.retireConfigChannel();
    } finally {
      await super.disconnect();
    }
  }
}

class TestBandSession extends BandSession {
  final HealthBandLink Function() createLink;
  HealthBandLink? current;
  TestBandSession(this.createLink);
  @override
  BandLink? get link => current;
  @override
  bool get isReady => current?.isCommsReady ?? false;
  @override
  Future<BandConnectResult> connect({
    required String mac,
    required Uint8List authKey,
  }) async {
    return BandConnected(current = createLink());
  }

  @override
  Future<void> disconnect() async {
    final old = current;
    current = null;
    await old?.disconnect();
  }
}

/// The services one test runs, built the way main.dart builds them.
class Harness {
  Harness(this.band, this.health, this.sync);

  final BandSessionService band;
  final StrapHealthConfigService health;
  final SyncOrchestratorService sync;
}

Future<(Harness, AuthKeyStorage, StrapHealthPreferencesStorage)> harness(
  TestBandSession session,
) async {
  final memory = MemoryStore();
  final auth = AuthKeyStorage(store: memory, settings: testSettings);
  await auth.save('0102030405060708090a0b0c0d0e0f10');
  await auth.saveMac('AA:BB:CC:DD:EE:FF');
  final preferences = StrapHealthPreferencesStorage(testSettings);
  final band = BandSessionService(
    session: session,
    auth: auth,
    radio: FakeBandRadio(),
    scanner: FakeBandScanner(),
  );
  final health = StrapHealthConfigService(band: band, preferences: preferences);
  final sync = SyncOrchestratorService(
    band: band,
    auth: auth,
    reconcileWithinSession: health.reconcileWithinSession,
    fetchCoverage: () => throw UnimplementedError(),
    repository: () => throw UnimplementedError(),
    afterUpload: () async {},
    pendingStore: _NoPendingUploads(),
  );
  addTearDown(() {
    sync.onDelete();
    health.onDelete();
    band.onDelete();
  });
  return (Harness(band, health, sync), auth, preferences);
}

class _NoPendingUploads implements PendingUploadStore {
  @override
  Future<List<PendingUpload>> load() async => const [];

  @override
  Future<void> save(List<PendingUpload> parts) async {}

  @override
  Future<void> clear() async {}
}

Uint8List _frame(String hex) => Uint8List.fromList(
  hex.split(' ').map((byte) => int.parse(byte, radix: 16)).toList(),
);

const _f00 = '04 01 08 03 01 03 12 0b 01 31 0b 00 32 10 00 04 00 50 55 5a';
const _f10 = '04 01 08 03 01 03 12 0b 01 31 0b 01 32 10 00 04 00 50 55 5a';
const _f085 = '04 01 08 03 01 03 12 0b 01 31 0b 00 32 10 55 04 00 50 55 5a';
const _f090 = '04 01 08 03 01 03 12 0b 01 31 0b 00 32 10 5a 04 00 50 55 5a';
const _f185 = '04 01 08 03 01 03 12 0b 01 31 0b 01 32 10 55 04 00 50 55 5a';
const _ack = '06 01';
const _read = [0x03, 0x01, 0x08, 0x03, 0x12, 0x31, 0x32];
const _setOn = [0x05, 0x08, 0x03, 0x00, 0x01, 0x31, 0x0b, 0x01];
const _setLow85 = [0x05, 0x08, 0x03, 0x00, 0x01, 0x32, 0x10, 0x55];
const _setLow90 = [0x05, 0x08, 0x03, 0x00, 0x01, 0x32, 0x10, 0x5a];

/// Runs setup connect through the orchestrator; true when it connected.
Future<bool> _connectForSetup(Harness h) => h.sync.connectForSetup();

void main() {
  test('matching saved choices send no SET', () async {
    for (final scenario in [
      (allDay: false, low: 0, frame: _f00),
      (allDay: true, low: 85, frame: _f185),
    ]) {
      final port = FakeHealthPort([_frame(scenario.frame)]);
      final (h, _, preferences) = await harness(
        TestBandSession(() => HealthBandLink(port)),
      );
      await preferences.saveAllDay(scenario.allDay);
      await preferences.saveLowAlert(scenario.low);

      final connected = await _connectForSetup(h);

      expect(port.sent, [_read]);
      final state = h.health.state.value;
      expect(state.config!.spo2AllDay, scenario.allDay);
      expect(state.config!.spo2LowAlert, scenario.low);
      expect(state.phase, StrapHealthConfigPhase.ready);
      expect(state.error, isNull);
      expect(connected, isTrue);
    }
  });

  test('unset choices only read and remain unset', () async {
    for (final scenario in [
      (allDay: false, low: 0, frame: _f00),
      (allDay: true, low: 85, frame: _f185),
    ]) {
      final port = FakeHealthPort([_frame(scenario.frame)]);
      final (h, _, preferences) = await harness(
        TestBandSession(() => HealthBandLink(port)),
      );

      await _connectForSetup(h);

      expect(port.sent, [_read]);
      final state = h.health.state.value;
      expect(state.desired.allDay, isNull);
      expect(state.desired.lowAlert, isNull);
      expect(state.config!.spo2AllDay, scenario.allDay);
      expect(state.config!.spo2LowAlert, scenario.low);
      expect(state.error, isNull);
      expect((await preferences.load()).allDay, isNull);
      expect((await preferences.load()).lowAlert, isNull);
    }
  });

  test('differing all-day choice is sent once then read back', () async {
    final port = FakeHealthPort([_frame(_f00), _frame(_ack), _frame(_f10)]);
    final (h, _, preferences) = await harness(
      TestBandSession(() => HealthBandLink(port)),
    );
    await preferences.saveAllDay(true);

    await _connectForSetup(h);

    expect(port.sent, [_read, _setOn, _read]);
    final state = h.health.state.value;
    expect(state.config!.spo2AllDay, isTrue);
    expect(state.config!.spo2LowAlert, 0);
    expect(state.error, isNull);
  });

  test('low alert is sent while all-day is off', () async {
    final port = FakeHealthPort([_frame(_f00), _frame(_ack), _frame(_f085)]);
    final (h, _, preferences) = await harness(
      TestBandSession(() => HealthBandLink(port)),
    );
    await preferences.saveLowAlert(85);

    await _connectForSetup(h);

    expect(port.sent, [_read, _setLow85, _read]);
    final state = h.health.state.value;
    expect(state.config!.spo2AllDay, isFalse);
    expect(state.config!.spo2LowAlert, 85);
    expect(state.error, isNull);
  });

  test('only the differing choice is sent', () async {
    final port = FakeHealthPort([_frame(_f00), _frame(_ack), _frame(_f085)]);
    final (h, _, preferences) = await harness(
      TestBandSession(() => HealthBandLink(port)),
    );
    await preferences.saveAllDay(false);
    await preferences.saveLowAlert(85);

    await _connectForSetup(h);

    expect(port.sent, [_read, _setLow85, _read]);
    expect(h.health.state.value.error, isNull);
  });

  test('both differing choices are each sent once', () async {
    final port = FakeHealthPort([
      _frame(_f00),
      _frame(_ack),
      _frame(_f10),
      _frame(_ack),
      _frame(_f185),
    ]);
    final (h, _, preferences) = await harness(
      TestBandSession(() => HealthBandLink(port)),
    );
    await preferences.saveAllDay(true);
    await preferences.saveLowAlert(85);

    await _connectForSetup(h);

    expect(port.sent, [_read, _setOn, _read, _setLow85, _read]);
    final state = h.health.state.value;
    expect(state.config!.spo2AllDay, isTrue);
    expect(state.config!.spo2LowAlert, 85);
    expect(state.error, isNull);
  });

  test('readback mismatch shows an error and the actual value', () async {
    final port = FakeHealthPort([_frame(_f00), _frame(_ack), _frame(_f00)]);
    final (h, _, preferences) = await harness(
      TestBandSession(() => HealthBandLink(port)),
    );
    await preferences.saveAllDay(true);
    await preferences.saveLowAlert(85);

    await _connectForSetup(h);

    expect(port.sent, [_read, _setOn, _read]);
    final state = h.health.state.value;
    expect(state.phase, StrapHealthConfigPhase.error);
    expect(state.error, contains('did not match readback'));
    expect(state.config!.spo2AllDay, isFalse);
    expect(state.config!.spo2LowAlert, 0);
    expect(state.desired.allDay, isTrue);
    expect(state.desired.lowAlert, 85);
    expect((await preferences.load()).allDay, isTrue);
    expect((await preferences.load()).lowAlert, 85);
    expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
  });

  test('unreadable reply shows an error and setup still connects', () async {
    final port = FakeHealthPort([_frame('04 01 08')]);
    final session = TestBandSession(() => HealthBandLink(port));
    final (h, _, preferences) = await harness(session);
    await preferences.saveAllDay(true);

    final connected = await _connectForSetup(h);

    expect(port.sent, [_read]);
    expect(connected, isTrue);
    final state = h.health.state.value;
    expect(state.phase, StrapHealthConfigPhase.error);
    expect(state.error, 'Invalid HEALTH response header');
    expect(state.config, isNull);
    expect(h.band.snapshot.value.isConnected, isTrue);
    expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
  });

  test('user setLowAlert(90) with all-day off sends one SET', () async {
    final port = FakeHealthPort([
      _frame(_f00),
      _frame(_f00),
      _frame(_ack),
      _frame(_f090),
    ]);
    final (h, _, preferences) = await harness(
      TestBandSession(() => HealthBandLink(port)),
    );
    final health = h.health;
    await health.load();

    await health.setLowAlert(90);

    expect(port.sent, [_read, _read, _setLow90, _read]);
    final state = h.health.state.value;
    expect(state.config!.spo2AllDay, isFalse);
    expect(state.config!.spo2LowAlert, 90);
    expect(state.desired.allDay, isNull);
    expect(state.desired.lowAlert, 90);
    expect(state.error, isNull);
    expect((await preferences.load()).lowAlert, 90);
    expect((await preferences.load()).allDay, isNull);
  });

  test('setLowAlert rejects values outside 0/80/85/90', () async {
    final port = FakeHealthPort([]);
    final session = TestBandSession(() => HealthBandLink(port));
    final (h, _, preferences) = await harness(session);

    await expectLater(h.health.setLowAlert(70), throwsArgumentError);

    expect((await preferences.load()).allDay, isNull);
    expect((await preferences.load()).lowAlert, isNull);
    expect(port.sent, isEmpty);
    expect(h.band.snapshot.value.isConnected, isFalse);
  });

  test('an unexpected failure ends the read in the error phase', () async {
    final (h, _, _) = await harness(
      TestBandSession(() => throw StateError('connect crashed')),
    );

    await h.health.load();

    final state = h.health.state.value;
    expect(state.phase, StrapHealthConfigPhase.error);
    expect(state.isBusy, isFalse);
    expect(state.error, isNotNull);
    expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
  });

  test('blocked lane saves nothing', () async {
    final port = FakeHealthPort([]);
    final session = TestBandSession(() => HealthBandLink(port));
    final (h, _, preferences) = await harness(session);
    final band = h.band;
    final lease = await band.open(BandSessionOp.sync);

    await h.health.setAllDay(true);

    final state = h.health.state.value;
    expect(state.phase, StrapHealthConfigPhase.error);
    expect(state.error, isNotNull);
    expect(state.desired.allDay, isNull);
    expect((await preferences.load()).allDay, isNull);
    expect(port.sent, isEmpty);
    expect(h.band.snapshot.value.activeOp, BandSessionOp.sync);
    lease.release();
    expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
  });

  test(
    'saved preference is reapplied once and verified using reported version',
    () async {
      final port = FakeHealthPort([
        response(allDay: false, version: 7),
        Uint8List.fromList([6, 1]),
        response(version: 7),
      ]);
      final (h, _, preferences) = await harness(
        TestBandSession(() => HealthBandLink(port)),
      );
      await preferences.saveAllDay(true);
      await h.health.load();
      final state = h.health.state.value;
      expect(state.config!.spo2AllDay, isTrue);
      expect(port.sent, [
        _read,
        [5, 8, 7, 0, 1, 0x31, 0x0b, 1],
        _read,
      ]);
      expect(state.desired.allDay, isTrue);
      expect((await preferences.load()).allDay, isTrue);
      expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
    },
  );

  test('disconnect clears actual state and shows an error', () async {
    final port = FakeHealthPort([response()]);
    final session = TestBandSession(() => HealthBandLink(port));
    final (h, _, preferences) = await harness(session);
    await preferences.saveAllDay(true);
    await preferences.saveLowAlert(85);
    await h.health.load();
    final link = session.link!;
    expect(h.health.state.value.config, isNotNull);
    await link.disconnect();
    final state = h.health.state.value;
    expect(state.config, isNull);
    expect(state.phase, StrapHealthConfigPhase.error);
    expect(state.error, 'Strap disconnected.');
    expect(state.desired.allDay, isTrue);
    expect(state.desired.lowAlert, 85);
    expect((await preferences.load()).allDay, isTrue);
    expect((await preferences.load()).lowAlert, 85);
    expect(h.band.snapshot.value.isConnected, isFalse);
  });

  test(
    'disconnect during user readback retains desire, clears actual and releases the lane',
    () async {
      final port = FakeHealthPort([
        response(allDay: false),
        response(allDay: false),
        Uint8List.fromList([6, 1]),
      ]);
      final session = TestBandSession(() => HealthBandLink(port));
      final (h, _, preferences) = await harness(session);
      final health = h.health;
      await health.load();
      final pending = health.setAllDay(true);
      await Future<void>.delayed(Duration.zero);
      expect(port.sent, [_read, _read, _setOn, _read]);
      await session.link!.disconnect();
      await pending;
      final state = h.health.state.value;
      expect(state.config, isNull);
      expect(state.desired.allDay, isTrue);
      expect((await preferences.load()).allDay, isTrue);
      expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
      expect(state.phase, StrapHealthConfigPhase.error);
      expect(state.error, 'HEALTH response timed out');
    },
  );

  test(
    'ACK with unchanged readback retains desire and exposes verified mismatch',
    () async {
      final port = FakeHealthPort([
        response(allDay: false),
        Uint8List.fromList([6, 1]),
        response(allDay: false),
      ]);
      final (h, _, preferences) = await harness(
        TestBandSession(() => HealthBandLink(port)),
      );
      await h.health.setAllDay(true);
      final state = h.health.state.value;
      expect(state.desired.allDay, isTrue);
      expect(state.config!.spo2AllDay, isFalse);
      expect(state.error, contains('did not match readback'));
      expect((await preferences.load()).allDay, isTrue);
      expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
    },
  );

  test(
    'overlapping user operations ignore the second change without interrupting the first',
    () async {
      final port = FakeHealthPort([]);
      final (h, _, preferences) = await harness(
        TestBandSession(() => HealthBandLink(port)),
      );
      final health = h.health;
      final first = health.setAllDay(true);
      await Future<void>.delayed(Duration.zero);
      expect(port.sent, [_read]);
      await health.setLowAlert(85);
      expect(port.sent, [_read]);
      expect(h.health.state.value.isBusy, isTrue);
      expect(h.health.state.value.desired.lowAlert, isNull);
      expect((await preferences.load()).lowAlert, isNull);
      port.replies.addAll([
        Uint8List.fromList([6, 1]),
        response(low: 0),
      ]);
      port.deliver(response(allDay: false, low: 0));
      await first;
      expect(port.sent, [_read, _setOn, _read]);
      expect((await preferences.load()).lowAlert, isNull);
      final state = h.health.state.value;
      expect(state.config!.spo2AllDay, isTrue);
      expect(state.desired.lowAlert, isNull);
      expect(state.error, isNull);
      expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
    },
  );

  for (final holder in [
    BandSessionOp.sync,
    BandSessionOp.strapConfig,
  ]) {
    test('$holder blocks health commands and releases its lock', () async {
      final port = FakeHealthPort([]);
      final (h, _, _) = await harness(
        TestBandSession(() => HealthBandLink(port)),
      );
      final band = h.band;
      final lease = await band.open(holder);
      await h.health.load();
      expect(port.sent, isEmpty);
      expect(h.band.snapshot.value.activeOp, holder);
      lease.release();
      expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
    });
  }

  test('a read works while band alerts hold the link', () async {
    final port = FakeHealthPort([_frame(_f090)]);
    final (h, _, _) = await harness(
      TestBandSession(() => HealthBandLink(port)),
    );
    await h.band.open(BandSessionOp.bandAlerts);

    await h.health.load();

    expect(port.sent, isNotEmpty);
    expect(h.health.state.value.phase, StrapHealthConfigPhase.ready);
    expect(h.band.snapshot.value.activeOp, BandSessionOp.bandAlerts);
  });

  test(
    'a read refused by another operation runs when the strap frees',
    () async {
      final port = FakeHealthPort([_frame(_f090)]);
      final (h, _, preferences) = await harness(
        TestBandSession(() => HealthBandLink(port)),
      );
      final live = await h.band.open(BandSessionOp.dump);

      await h.health.load();

      expect(h.health.state.value.phase, StrapHealthConfigPhase.idle);
      expect(h.health.state.value.error, isNull);
      expect(port.sent, isEmpty);

      live.release();
      await pumpEventQueue();

      final state = h.health.state.value;
      expect(port.sent, [_read]);
      expect(state.phase, StrapHealthConfigPhase.ready);
      expect(state.config!.spo2LowAlert, 90);
      expect(state.desired.lowAlert, isNull);
      expect((await preferences.load()).lowAlert, isNull);
      expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
    },
  );

  test('a freed strap is read once, not again after the read', () async {
    final port = FakeHealthPort([_frame(_f090)]);
    final (h, _, _) = await harness(
      TestBandSession(() => HealthBandLink(port)),
    );
    final live = await h.band.open(BandSessionOp.liveHr);
    await h.health.load();
    live.release();
    await pumpEventQueue();

    final other = await h.band.open(BandSessionOp.motorProof);
    other.release();
    await pumpEventQueue();

    expect(port.sent, [_read]);
  });

  for (final failure in ['throw', 'timeout']) {
    test(
      'user SET $failure retains explicit desire, invalidates actual and cancels its lane',
      () async {
        final port = FakeHealthPort([
          response(allDay: false),
          response(allDay: false),
          if (failure == 'timeout') null,
        ]);
        if (failure == 'throw') {
          port.failOnSend = 3;
          port.sendError = StateError('send failed');
        }
        final session = TestBandSession(() => HealthBandLink(port));
        final (h, _, preferences) = await harness(session);
        final health = h.health;
        await health.load();
        expect(h.health.state.value.config, isNotNull);
        await health.setAllDay(true);
        final state = h.health.state.value;
        expect(port.sent, [_read, _read, _setOn]);
        expect(h.band.snapshot.value.isConnected, isFalse);
        expect(state.config, isNull);
        expect(state.desired.allDay, isTrue);
        expect(state.error, isNotNull);
        expect((await preferences.load()).allDay, isTrue);
        expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
      },
    );
  }

  for (final failure in ['read', 'ACK', 'readback']) {
    test(
      'user malformed $failure clears actual; only a bad ACK drops the link',
      () async {
        final port = FakeHealthPort([
          response(allDay: false),
          if (failure != 'read') response(allDay: false),
          if (failure == 'readback') Uint8List.fromList([6, 1]),
          Uint8List.fromList(failure == 'ACK' ? [6] : [4, 1, 8]),
        ]);
        final session = TestBandSession(() => HealthBandLink(port));
        final (h, _, preferences) = await harness(session);
        final health = h.health;
        await health.load();
        expect(h.health.state.value.config, isNotNull);
        await health.setAllDay(true);
        final state = h.health.state.value;
        expect(state.config, isNull);
        expect(state.isBusy, isFalse);
        expect(
          state.error,
          failure == 'ACK'
              ? 'Malformed HEALTH ACK'
              : 'Invalid HEALTH response header',
        );
        expect(state.desired.allDay, isTrue);
        expect((await preferences.load()).allDay, isTrue);
        final dropsLink = failure == 'ACK';
        expect(h.band.snapshot.value.isConnected, !dropsLink);
        expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
      },
    );
  }

  test(
    'explicit low-alert on and off use supported values without writing any other key',
    () async {
      final port = FakeHealthPort([
        response(low: 0),
        Uint8List.fromList([6, 1]),
        response(low: 85),
        response(low: 85),
        Uint8List.fromList([6, 1]),
        response(low: 0),
      ]);
      final (h, _, preferences) = await harness(
        TestBandSession(() => HealthBandLink(port)),
      );
      final health = h.health;
      await health.setLowAlert(85);
      await health.setLowAlert(0);
      expect(port.sent.where((frame) => frame.first == 5), [
        [5, 8, 3, 0, 1, 0x32, 0x10, 85],
        [5, 8, 3, 0, 1, 0x32, 0x10, 0],
      ]);
      expect((await preferences.load()).lowAlert, 0);
      expect(h.health.state.value.config!.spo2LowAlert, 0);
    },
  );

  for (final failure in ['read', 'ACK', 'readback']) {
    test('setup malformed $failure: only a bad ACK aborts setup', () async {
      final port = FakeHealthPort([
        response(allDay: false),
        if (failure != 'read') response(allDay: false),
        if (failure == 'readback') Uint8List.fromList([6, 1]),
        Uint8List.fromList(failure == 'ACK' ? [6] : [4, 1, 8]),
      ]);
      final session = TestBandSession(() => HealthBandLink(port));
      final (h, _, preferences) = await harness(session);
      await h.health.load();
      expect(h.health.state.value.config, isNotNull);
      if (failure != 'read') {
        await preferences.saveAllDay(true);
      }
      final connected = await _connectForSetup(h);
      final dropsLink = failure == 'ACK';
      expect(connected, !dropsLink);
      if (dropsLink) {
        expect(h.sync.lastError.value, 'Malformed HEALTH ACK');
      } else {
        expect(h.health.state.value.error, 'Invalid HEALTH response header');
      }
      expect(h.band.snapshot.value.isConnected, !dropsLink);
      expect(h.health.state.value.config, isNull);
      expect(h.band.snapshot.value.activeOp, BandSessionOp.none);
    });
  }
}
