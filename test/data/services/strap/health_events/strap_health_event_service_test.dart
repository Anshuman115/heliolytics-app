import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:heliolytics/data/models/strap_health_event.dart';
import 'package:heliolytics/data/services/notifications/health_event_notifier.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/health_events/strap_health_event_service.dart';
import 'package:heliolytics/data/services/strap/health_events/strap_health_event_storage.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session.dart';
import 'package:heliolytics/data/services/strap/link/encrypted_endpoint.dart';
import 'package:heliolytics/data/services/strap/link/live_hr_stream.dart';

import '../../../../support/fake_band_radio.dart';
import '../../../../support/fake_band_scanner.dart';
import '../../../../support/memory_settings.dart';
import '../../../../support/memory_store.dart';

const _mac = 'AA:BB:CC:DD:EE:01';
final _now = DateTime.utc(2026, 1, 10, 12);

/// 14:05 IST on 10 January 2026.
final _at = DateTime.utc(2026, 1, 10, 8, 35).millisecondsSinceEpoch ~/ 1000;

class _Notifier implements HealthEventNotifier {
  final shown = <StrapHealthEvent>[];

  @override
  Future<void> show(StrapHealthEvent event) async => shown.add(event);
}

class _Session extends BandSession {
  _Session(this.current);

  final BandLink current;
  bool up = false;

  @override
  BandLink? get link => up ? current : null;

  @override
  bool get isReady => up;

  @override
  Future<BandConnectResult> connect({
    required String mac,
    required Uint8List authKey,
  }) async {
    up = true;
    return BandConnected(current);
  }

  @override
  Future<void> disconnect() async => up = false;
}

Uint8List _push(int type, int timestamp, int value, {int opcode = 0x0d}) {
  final data = ByteData(10)
    ..setUint8(0, opcode)
    ..setUint8(1, type)
    ..setUint32(2, timestamp, Endian.little)
    ..setUint32(6, value, Endian.little);
  return data.buffer.asUint8List();
}

void main() {
  late Directory directory;
  late Box<String> box;
  late List<int> commands;
  late EncryptedEndpoint endpoint;
  late BandLink link;
  late BandSessionService band;
  late _Notifier notifier;
  late StrapHealthEventService service;

  StrapHealthEventService build() => StrapHealthEventService(
    band: band,
    storage: StrapHealthEventStorage(box: box),
    notifier: notifier,
    now: () => _now,
    log: (_) {},
  );

  Future<void> settle() => pumpEventQueue();

  Future<void> receive(Uint8List payload) async {
    link.handleEndpointPayload(liveHrControlEndpoint, payload);
    await settle();
  }

  setUp(() async {
    directory = Directory.systemTemp.createTempSync('health_events');
    Hive.init(directory.path);
    box = await Hive.openBox<String>(strapHealthEventBoxName);
    commands = [];
    endpoint = EncryptedEndpoint(
      writeChunk: (chunk) async => commands.add(chunk.length),
      writeAck: (_) async {},
      onPayload: (_, _) {},
    );
    link = BandLink.withEndpoint((_) {}, endpoint);
    final auth = AuthKeyStorage(store: MemoryStore(), settings: testSettings);
    await auth.save('0102030405060708090a0b0c0d0e0f10');
    await auth.saveMac(_mac);
    band = BandSessionService(
      session: _Session(link),
      auth: auth,
      radio: FakeBandRadio(),
      scanner: FakeBandScanner(),
    );
    notifier = _Notifier();
    expect(await band.connectStrap(), isNull);
    service = build();
    await settle();
  });

  tearDown(() async {
    service.onClose();
    await Hive.close();
    directory.deleteSync(recursive: true);
  });

  test('stores an event with its raw timestamp and receipt time', () async {
    await receive(_push(1, _at, 152));

    final stored = (await StrapHealthEventStorage(box: box).read(_mac)).single;
    expect(stored.type, StrapHealthEventType.highHeartRate);
    expect(stored.timestamp, _at);
    expect(stored.value, 152);
    expect(stored.receivedAt, _now);
    expect(service.events, hasLength(1));
    expect(notifier.shown, hasLength(1));
  });

  test('events survive a restart of the service', () async {
    await receive(_push(2, _at, 41));
    service.onClose();

    service = build();
    await settle();

    expect(service.events.single.value, 41);
  });

  test('a duplicate delivery adds no row and does not ring again', () async {
    await receive(_push(1, _at, 152));
    await receive(_push(1, _at, 152));

    expect(service.events, hasLength(1));
    expect(notifier.shown, hasLength(1));
  });

  test('a later alert of the same type adds a row and a new note', () async {
    await receive(_push(1, _at, 152));
    await receive(_push(1, _at + 600, 160));

    expect(service.events.map((e) => e.value), [152, 160]);
    expect(notifier.shown.map((e) => e.value), [152, 160]);
  });

  test('ignores a wrong opcode, unknown type and short message', () async {
    await receive(_push(1, _at, 152, opcode: 0x0e));
    await receive(_push(0, _at, 152));
    await receive(_push(6, _at, 152));
    await receive(Uint8List.sublistView(_push(1, _at, 152), 0, 9));

    expect(service.events, isEmpty);
    expect(notifier.shown, isEmpty);
  });

  test(
    'a timestamp that is not epoch seconds shows the receipt time',
    () async {
      await receive(_push(1, 1234, 152));

      expect(service.events.single.timestamp, 1234);
      expect(service.events.single.time, _now);
    },
  );

  test('keeps only the newest ${StrapHealthEventStorage.maxEvents}', () async {
    const extra = 2;
    for (var i = 0; i < StrapHealthEventStorage.maxEvents + extra; i++) {
      link.handleEndpointPayload(liveHrControlEndpoint, _push(1, _at + i, 150));
    }
    await pumpEventQueue(times: 2000);

    expect(service.events, hasLength(StrapHealthEventStorage.maxEvents));
    expect(service.events.first.timestamp, _at + extra);
  });

  test('forgetting the strap clears only its events', () async {
    final storage = StrapHealthEventStorage(box: box);
    await storage.write('other', [
      StrapHealthEvent(
        timestamp: _at,
        type: StrapHealthEventType.highStress,
        value: 90,
        receivedAt: _now,
      ),
    ]);
    await receive(_push(1, _at, 152));

    await service.forgetStrap(_mac);

    expect(service.events, isEmpty);
    expect(await storage.read(_mac), isEmpty);
    expect(await storage.read('other'), hasLength(1));
  });

  test('says when the strap is not connected', () async {
    expect(service.connected, isTrue);

    await band.disconnect();

    expect(service.connected, isFalse);
  });

  test(
    'an event during a live heart rate run is stored and the run goes on',
    () async {
      final live = LiveHrStream(
        comms: endpoint,
        hrChar: null,
        log: (_) {},
        usesSampleEndpoint: () => true,
      );
      link.liveHr = live;
      final seen = <int>[];
      final starting = link.startLiveHeartRate();
      await settle();
      link.handleEndpointPayload(
        liveHrControlEndpoint,
        Uint8List.fromList([0x05, 0x00]),
      );
      (await starting).listen(seen.add);
      void sample(int bpm) => link.handleEndpointPayload(
        liveHrSampleEndpoint,
        Uint8List.fromList([0x05, bpm, 0]),
      );
      sample(70);
      final sentBefore = commands.length;

      await receive(_push(1, _at, 152));
      sample(71);
      await settle();

      expect(service.events.single.value, 152);
      expect(seen, [70, 71]);
      expect(live.isRunning, isTrue);
      expect(commands, hasLength(sentBefore));
      await link.stopLiveHeartRate();
    },
  );
}
