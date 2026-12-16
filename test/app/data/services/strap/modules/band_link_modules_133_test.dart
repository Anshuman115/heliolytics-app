import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/endpoint_list/strap_endpoint_list.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/link/device_handshake.dart';
import 'package:heliolytics/app/data/services/strap/link/encrypted_endpoint.dart';
import 'package:heliolytics/app/data/services/strap/link/gatt_framing.dart';
import 'package:heliolytics/app/data/services/strap/modules/strap_auth_info_module.dart';
import 'package:heliolytics/app/data/services/strap/modules/strap_battery_module.dart';
import 'package:heliolytics/app/data/services/strap/modules/strap_connection_size_module.dart';
import 'package:heliolytics/app/data/services/strap/modules/strap_live_activity_module.dart';
import 'package:heliolytics/app/data/services/strap/modules/strap_sport_list_module.dart';
import 'package:heliolytics/app/data/services/strap/probe/probe_entry.dart';

import '../../../../../support/fake_band_radio.dart';
import '../../../../../support/fake_band_scanner.dart';
import '../../../../../support/memory_store.dart';
import '../../../../../support/memory_settings.dart';

Uint8List _hex(String text) => Uint8List.fromList([
  for (final byte in text.trim().split(' ')) int.parse(byte, radix: 16),
]);

String _hexOf(Uint8List bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

StrapEndpointList _listed(List<int> endpoints) => StrapEndpointList.fromReply(
  Uint8List.fromList([
    0x04,
    endpoints.length,
    0x00,
    for (final e in endpoints) ...[e & 0xff, e >> 8, 0x01],
  ]),
)!;

class _ScriptedModuleLink extends BandLink {
  _ScriptedModuleLink({
    required DateTime Function() now,
    this.onDelay,
    EncryptedEndpoint? endpoint,
    this.characteristicLevel,
  }) : super.withEndpoint(
         (_) {},
         endpoint ??
             EncryptedEndpoint(
               writeChunk: (_) async {},
               writeAck: (_) async {},
               onPayload: (_, _) {},
             ),
         now: now,
         delay: (duration) async => onDelay?.call(duration),
       );

  final void Function(Duration)? onDelay;
  final int? characteristicLevel;
  final replies = <int, List<Uint8List?>>{};
  final sent = <({int endpoint, List<int> payload, bool encrypt})>[];
  int characteristicReads = 0;
  bool ready = true;

  @override
  bool get isCommsReady => ready;

  @override
  Future<Uint8List?> awaitEndpointPayload(
    int endpoint, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    final queue = replies[endpoint];
    if (queue == null || queue.isEmpty) return null;
    return queue.removeAt(0);
  }

  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async {
    sent.add((
      endpoint: endpoint,
      payload: List<int>.unmodifiable(payload),
      encrypt: encrypt,
    ));
  }

  @override
  Future<int?> readBatteryCharacteristic() async {
    characteristicReads++;
    if (characteristicLevel != null) {
      batteryPercent = characteristicLevel;
    }
    return characteristicLevel;
  }

  @override
  Future<void> disconnect() async {
    ready = false;
    await super.disconnect();
  }
}

class _ScriptedSession extends BandSession {
  _ScriptedSession(this._linkBuilder);

  final _ScriptedModuleLink Function() _linkBuilder;
  _ScriptedModuleLink? current;

  @override
  BandLink? get link => current;

  @override
  bool get isReady => current?.isCommsReady ?? false;

  @override
  Future<BandConnectResult> connect({
    required String mac,
    required Uint8List authKey,
  }) async => BandConnected(current = _linkBuilder());

  @override
  Future<void> disconnect() async {
    final old = current;
    current = null;
    await old?.disconnect();
  }
}

Future<void> _flush() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  var tick = 0;
  DateTime clock() => DateTime.utc(2026, 12, 13, 9, 0, tick++);
  setUp(() => tick = 0);

  group('battery module (0x0029)', () {
    test(
      'queries `01` then `03`, keeps replies, and skips characteristic read',
      () async {
        final link = _ScriptedModuleLink(now: clock, characteristicLevel: 99)
          ..endpointList = _listed([strapBatteryEndpoint])
          ..replies[strapBatteryEndpoint] = [
            _hex('02 01'),
            _hex(
              '04 0f 28 00 b2 07 01 01 05 1e 00 16 ea 07 06 15 0b 10 27 16 3e',
            ),
          ];

        final status = await link.readBattery();

        expect(status, isNotNull);
        expect(status!.level, 40);
        expect(status.isCharging, isFalse);
        expect(link.batteryPercent, 40);
        expect(link.batteryVersion?.version, 1);
        expect(link.characteristicReads, 0);
        expect(link.sent.map((e) => e.endpoint), [
          strapBatteryEndpoint,
          strapBatteryEndpoint,
        ]);
        expect(link.sent.map((e) => e.payload), [
          [0x01],
          [0x03],
        ]);
        expect(link.sent.map((e) => e.encrypt), [false, false]);
        expect(link.probeEntries.map((e) => e.kind), ['battery', 'battery']);
        expect(link.probeEntries.every((e) => e.endpoint == 0x0029), isTrue);
      },
    );

    test(
      'retries `03` once after 2 seconds when the first reply is missing',
      () async {
        final delays = <Duration>[];
        final link = _ScriptedModuleLink(now: clock, onDelay: delays.add)
          ..replies[strapBatteryEndpoint] = [
            _hex('02 01'),
            null,
            _hex('04 01 27 01'),
          ];

        final status = await link.readBattery();

        expect(delays, [const Duration(seconds: 2)]);
        expect(status?.level, 39);
        expect(status?.isCharging, isTrue);
        expect(link.batteryPercent, 39);
        expect(link.sent.where((s) => s.payload.single == 0x03), hasLength(2));
        expect(link.probeEntries.map((e) => _hexOf(e.bytes)), [
          '0201',
          '',
          '04012701',
        ]);
      },
    );

    test(
      'uses 2A19 characteristic read only when 0x0029 is absent from endpoint list',
      () async {
        final link = _ScriptedModuleLink(now: clock, characteristicLevel: 73)
          ..endpointList = _listed([strapConnectionSizeEndpoint]);

        final status = await link.readBattery();

        expect(status, isNull);
        expect(link.characteristicReads, 1);
        expect(link.batteryPercent, 73);
        expect(link.sent, isEmpty);
      },
    );

    test(
      'unsolicited push `05` updates level, charging flag, callback and probe',
      () {
        final updates = <StrapBatteryStatus>[];
        final link = _ScriptedModuleLink(now: clock)
          ..onBatteryUpdate = updates.add;

        link.handleEndpointPayload(strapBatteryEndpoint, _hex('05 01 4b 01'));

        expect(link.batteryPercent, 75);
        expect(link.batteryStatus?.chargeState, StrapChargeState.charging);
        expect(link.batteryStatus?.isCharging, isTrue);
        expect(updates.single.level, 75);
        expect(link.probeEntries.single.kind, 'battery');
        expect(link.probeEntries.single.endpoint, strapBatteryEndpoint);
        expect(_hexOf(link.probeEntries.single.bytes), '05014b01');
      },
    );
  });

  group('connection size (0x0015) and live activity (0x0016)', () {
    test(
      'updates EncryptedEndpoint MTU for in-range values and ignores out-of-range',
      () async {
        final comms = EncryptedEndpoint(
          writeChunk: (_) async {},
          writeAck: (_) async {},
          onPayload: (_, _) {},
        );
        final link = _ScriptedModuleLink(now: clock, endpoint: comms)
          ..replies[strapConnectionSizeEndpoint] = [_hex('02 14 00')];

        expect(await link.readConnectionSize(), 20);
        expect(link.channelPayloadSize, 20);
        expect(comms.mtu, 23);

        link.handleEndpointPayload(
          strapConnectionSizeEndpoint,
          _hex('02 f5 00'),
        );
        expect(link.channelPayloadSize, 20);
        expect(comms.mtu, 23);

        link.handleEndpointPayload(
          strapConnectionSizeEndpoint,
          _hex('02 f4 00'),
        );
        expect(link.channelPayloadSize, 244);
        expect(comms.mtu, 247);
        expect(
          link.probeEntries.every(
            (e) => e.endpoint == strapConnectionSizeEndpoint,
          ),
          isTrue,
        );
      },
    );

    test(
      'ping `03` on 0x0015 answers `04` and triggers live activity `03`',
      () async {
        final link = _ScriptedModuleLink(now: clock)
          ..replies[strapLiveActivityEndpoint] = [
            _hex('04 01 0c 7c 0e 00 00 09 0a 00 00 e8 02 00 00'),
          ];

        link.handleEndpointPayload(strapConnectionSizeEndpoint, _hex('03'));
        await _flush();

        expect(link.sent.map((e) => e.endpoint), [
          strapConnectionSizeEndpoint,
          strapLiveActivityEndpoint,
        ]);
        expect(link.sent.map((e) => e.payload), [
          [0x04],
          [0x03],
        ]);
        expect(link.liveActivity?.steps, 3708);
        expect(link.liveActivity?.distanceMeters, 2569);
        expect(link.liveActivity?.caloriesKcal, 744);
        expect(link.probeEntries.map((e) => e.kind), [
          'connection_size',
          'live_activity',
        ]);
      },
    );

    test('live activity push `07` updates totals and probe', () {
      final link = _ScriptedModuleLink(now: clock);

      link.handleEndpointPayload(
        strapLiveActivityEndpoint,
        _hex('07 0c ed 00 00 00 b1 00 00 00 0e 00 00 00'),
      );

      expect(link.liveActivity?.steps, 237);
      expect(link.liveActivity?.distanceMeters, 177);
      expect(link.liveActivity?.caloriesKcal, 14);
      expect(link.probeEntries.single.kind, 'live_activity');
      expect(link.probeEntries.single.endpoint, strapLiveActivityEndpoint);
    });
  });

  group('sport list (0x004d) and auth info (0x0082)', () {
    test(
      'sport list sends encrypted `04` on 0x004d and keeps raw reply',
      () async {
        final link = _ScriptedModuleLink(now: clock)
          ..endpointList = _listed([strapSportListEndpoint])
          ..replies[strapSportListEndpoint] = [_hex('05 01 02 03')];

        final raw = await link.readSportList();

        expect(raw, _hex('05 01 02 03'));
        expect(link.sportListRaw, _hex('05 01 02 03'));
        expect(link.sent.single.endpoint, strapSportListEndpoint);
        expect(link.sent.single.payload, [0x04]);
        expect(link.sent.single.encrypt, isTrue);
        expect(link.probeEntries.single.kind, 'sport_list');
        expect(link.probeEntries.single.endpoint, strapSportListEndpoint);
      },
    );

    test(
      'sport list skips when 0x004d is omitted from endpoint list',
      () async {
        final link = _ScriptedModuleLink(now: clock)
          ..endpointList = _listed([strapBatteryEndpoint]);

        expect(await link.readSportList(), isNull);
        expect(link.sent, isEmpty);
      },
    );

    test(
      'DeviceHandshake sends unencrypted `00`, decodes reply, and ignores timeout before key exchange',
      () async {
        final sentFrames = <HuamiFrame>[];
        final unknown = <Uint8List>[];
        final decoder = GattChunkDecoder();
        late final DeviceHandshake handshake;
        handshake = DeviceHandshake(
          authKey: Uint8List(16),
          writeChunk: (chunk) async {
            final frame = decoder.feed(chunk);
            if (frame != null) sentFrames.add(frame);
          },
          onUnknownFrame: unknown.add,
        );

        final pending = handshake.requestAuthInfo();
        final reply = _hex('10 00 01 01 02 00 00 01 01 00 01');
        for (final chunk in GattChunkEncoder().encode(
          strapAuthInfoEndpoint,
          reply,
        )) {
          handshake.onNotify(chunk);
        }

        final bytes = await pending;
        expect(bytes, reply);
        expect(unknown, isEmpty);
        expect(sentFrames.single.endpoint, strapAuthInfoEndpoint);
        expect(sentFrames.single.payload, [0x00]);
        expect(sentFrames.single.encrypted, isFalse);
        expect(parseStrapAuthInfo(bytes!)?.apiLevel, 2);

        final timedOut = await handshake.requestAuthInfo(
          timeout: Duration.zero,
        );
        expect(timedOut, isNull);
        await handshake.start();
        expect(sentFrames.last.payload.sublist(0, 4), [0x04, 0x02, 0x00, 0x02]);
      },
    );
  });

  group('BandSessionService lifecycle and probe upload', () {
    test(
      'sends `05 01` in foreground and `05 00` on pause (idle and held)',
      () async {
        final links = <_ScriptedModuleLink>[];
        final session = _ScriptedSession(() {
          final link = _ScriptedModuleLink(now: clock)
            ..replies[strapLiveActivityEndpoint] = [
              _hex('06 01 01'),
              _hex('06 00 01'),
              _hex('06 01 01'),
              _hex('06 00 01'),
            ];
          links.add(link);
          return link;
        });
        final auth = AuthKeyStorage(store: MemoryStore(), settings: testSettings);
        await auth.save('0102030405060708090a0b0c0d0e0f10');
        await auth.saveMac('AA:BB:CC:DD:EE:FF');
        final service = BandSessionService(
          session: session,
          auth: auth,
          radio: FakeBandRadio(),
          scanner: FakeBandScanner(),
        );

        final lease = await service.open(BandSessionOp.bandAlerts);
        expect(links.single.sent.single.endpoint, strapLiveActivityEndpoint);
        expect(links.single.sent.single.payload, [0x05, 0x01]);

        // Pause while held sends `05 00` without disconnecting.
        await service.onAppPaused();
        expect(links.single.sent[1].payload, [0x05, 0x00]);
        expect(links.single.ready, isTrue);

        // Resuming re-enables `05 01` on the same link.
        await service.onAppResumed();
        expect(links.single.sent[2].payload, [0x05, 0x01]);

        // Battery and live-activity pushes flow through the service observables.
        links.single.handleEndpointPayload(
          strapBatteryEndpoint,
          _hex('05 01 52 01'),
        );
        links.single.handleEndpointPayload(
          strapLiveActivityEndpoint,
          _hex('07 0c ed 00 00 00 b1 00 00 00 0e 00 00 00'),
        );
        await _flush();
        expect(service.batteryStatus.value?.level, 82);
        expect(await service.savedBattery(), 82);
        expect(service.liveActivity.value?.steps, 237);

        // Pause while idle sends `05 00` before dropping the link.
        lease.release();
        await service.onAppPaused();
        expect(links.single.sent[3].payload, [0x05, 0x00]);
        expect(links.single.ready, isFalse);
      },
    );

    test(
      'probe part holds replies from all five endpoints in receipt order',
      () async {
        final link = _ScriptedModuleLink(now: clock)
          ..replies[strapBatteryEndpoint] = [
            _hex('02 01'),
            _hex(
              '04 0f 28 00 b2 07 01 01 05 1e 00 16 ea 07 06 15 0b 10 27 16 3e',
            ),
          ]
          ..replies[strapConnectionSizeEndpoint] = [_hex('02 f4 00')]
          ..replies[strapLiveActivityEndpoint] = [
            _hex('04 01 0c 7c 0e 00 00 09 0a 00 00 e8 02 00 00'),
          ]
          ..replies[strapSportListEndpoint] = [_hex('05 01 02')];

        link.recordProbe(
          ProbeKind.authInfo,
          _hex('10 00 01 01 02 00 00 01 01 00 01'),
          endpoint: strapAuthInfoEndpoint,
        );
        await link.readConnectionSize();
        await link.readBattery();
        await link.readLiveActivity();
        await link.readSportList();

        final part = encodeProbePart(link.probeEntries);
        final decoded = jsonDecode(utf8.decode(part)) as List<dynamic>;
        expect(decoded.map((e) => (e as Map)['kind']), [
          'auth_info',
          'connection_size',
          'battery',
          'battery',
          'live_activity',
          'sport_list',
        ]);
        expect(decoded.map((e) => (e as Map)['endpoint']), [
          0x0082,
          0x0015,
          0x0029,
          0x0029,
          0x0016,
          0x004d,
        ]);
        expect(decodeProbePart(part), hasLength(6));
      },
    );
  });
}
