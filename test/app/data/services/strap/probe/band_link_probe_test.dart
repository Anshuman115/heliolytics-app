import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/device_handshake.dart';
import 'package:heliolytics/app/data/services/strap/link/gatt_framing.dart';
import 'package:heliolytics/app/data/services/strap/probe/probe_entry.dart';

Uint8List _hex(String text) => Uint8List.fromList([
  for (final byte in text.trim().split(' ')) int.parse(byte, radix: 16),
]);

String _hexOf(Uint8List bytes) =>
    bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

/// Serves endpoint replies from [replies] in order (null once empty) and
/// never touches GATT. A clock ticking one second per read stamps each entry.
class _ScriptedLink extends BandLink {
  _ScriptedLink(DateTime Function() now) : super((_) {}, now: now);

  final replies = <int, List<Uint8List>>{};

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
  }) async {}
}

/// A link whose strap answers a send on the real waiter path.
class _AnsweringLink extends BandLink {
  _AnsweringLink(DateTime Function() now) : super((_) {}, now: now);

  final answers = <int, Uint8List>{};

  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async {
    final answer = answers[endpoint];
    if (answer != null) handleEndpointPayload(endpoint, answer);
  }
}

Uint8List _endpointList(List<int> endpoints) => Uint8List.fromList([
  0x04,
  endpoints.length,
  0x00,
  for (final e in endpoints) ...[e & 0xff, e >> 8, 0x01],
]);

Uint8List _advertised() => _hex('10 00 01 02 00 01 00 01 00');

void main() {
  var tick = 0;
  DateTime clock() => DateTime.utc(2026, 12, 13, 8, 0, tick++);
  setUp(() => tick = 0);

  test('the probe keeps every query reply in order of receipt', () async {
    final link = _ScriptedLink(clock)
      ..replies[0x0000] = [_endpointList([0x0028, 0x004b, 0x0047])]
      ..replies[0x0028] = [_hex('02 01 01 01 ff')]
      ..replies[0x004b] = [_advertised()]
      ..replies[0x0047] = [_hex('02 02'), _hex('06 01')];

    await link.readEndpointList();
    await link.readFeatureBits();
    await link.readAdvertisedTypes();
    await link.writeClock();
    // A push after the asks is one more entry, in its place.
    link.handleEndpointPayload(0x0028, _hex('03 01 01 01 ff'));

    final entries = link.probeEntries;
    expect(entries.map((e) => e.kind), [
      'endpoint_list',
      'feature_blob',
      'history_version',
      'clock_write',
      'clock_write',
      'feature_blob',
    ]);
    expect(_hexOf(entries[1].bytes), '02010101ff');
    expect(_hexOf(entries[2].bytes), '100001020001000100');
    expect(_hexOf(entries[3].bytes), '0202');
    expect(_hexOf(entries[4].bytes), '0601');
    expect(_hexOf(entries[5].bytes), '03010101ff');
    expect(entries.map((e) => e.receivedAt), [
      for (var i = 0; i < 6; i++) DateTime.utc(2026, 12, 13, 8, 0, i),
    ]);
    expect(entries.every((e) => e.endpoint == null), isTrue);
  });

  test('a reply a waiter takes is kept once, not twice', () async {
    final link = _AnsweringLink(clock)
      ..answers[0x0028] = _hex('02 01 01 01 ff');

    await link.readFeatureBits();

    expect(link.probeEntries.map((e) => e.kind), ['feature_blob']);
  });

  test('a failed query keeps an entry with no bytes, never dropped', () async {
    final link = _ScriptedLink(clock);

    await link.readEndpointList();
    await link.readFeatureBits();
    await link.readAdvertisedTypes();
    await link.writeClock();

    final entries = link.probeEntries;
    expect(entries.map((e) => e.kind), [
      'endpoint_list',
      'feature_blob',
      'history_version',
      'clock_write',
    ]);
    expect(entries.every((e) => e.bytes.isEmpty), isTrue);
    expect(entries.map((e) => e.toJson()['hex']), everyElement(''));
  });

  test('battery, connection size, live activity, auth info and the sport '
      'list are kept as separate entries with their endpoint', () {
    final link = _ScriptedLink(clock);
    final messages = <(int, String, String)>[
      (0x0029, 'battery', '01 55'),
      (0x0015, 'connection_size', '02 00 f7'),
      (0x0016, 'live_activity', '03 aa bb'),
      (0x0029, 'battery', '04 0f 28'),
      (0x0082, 'auth_info', '10 09 01'),
      (0x004d, 'sport_list', '01 02 03 04'),
    ];

    for (final (endpoint, _, hex) in messages) {
      link.handleEndpointPayload(endpoint, _hex(hex));
    }

    final entries = link.probeEntries;
    expect(entries.map((e) => e.kind), [for (final m in messages) m.$2]);
    expect(entries.map((e) => e.endpoint), [for (final m in messages) m.$1]);
    expect(entries.map((e) => _hexOf(e.bytes)), [
      for (final m in messages) m.$3.replaceAll(' ', ''),
    ]);
  });

  test('a message on an unmapped endpoint is kept as endpoint_<hex>', () {
    final link = _ScriptedLink(clock);

    link.handleEndpointPayload(0x0077, _hex('01 02'));

    final entry = link.probeEntries.single;
    expect(entry.kind, 'endpoint_0077');
    expect(entry.endpoint, 0x77);
    expect(_hexOf(entry.bytes), '0102');
  });

  test('the handshake hands its unexpected 0x0082 frames to the probe', () {
    final seen = <Uint8List>[];
    final handshake = DeviceHandshake(
      authKey: Uint8List(16),
      writeChunk: (_) async {},
      onUnknownFrame: seen.add,
    );
    final unknown = Uint8List.fromList(List.generate(11, (i) => i + 1));

    for (final chunk in GattChunkEncoder().encode(
      DeviceHandshake.endpoint,
      unknown,
    )) {
      handshake.onNotify(chunk);
    }

    expect(seen, [unknown]);
  });

  test('the probe part is a UTF-8 JSON array in receipt order', () {
    final entries = [
      ProbeEntry(
        kind: 'battery',
        receivedAt: DateTime.utc(2026, 6, 21, 5, 46, 39),
        bytes: _hex('04 0f 28'),
        endpoint: 0x29,
      ),
      ProbeEntry(
        kind: 'feature_blob',
        receivedAt: DateTime.utc(2026, 6, 21, 5, 46, 40),
        bytes: Uint8List(0),
      ),
    ];

    final decoded = jsonDecode(utf8.decode(encodeProbePart(entries)));

    expect(decoded, [
      {
        'kind': 'battery',
        'receivedAt': '2026-06-21T05:46:39.000Z',
        'hex': '040f28',
        'endpoint': 41,
      },
      {
        'kind': 'feature_blob',
        'receivedAt': '2026-06-21T05:46:40.000Z',
        'hex': '',
      },
    ]);
  });

  test('the probe part decodes to the entries it was encoded from', () {
    final entries = [
      ProbeEntry(
        kind: 'battery',
        receivedAt: DateTime.utc(2026, 6, 21, 5, 46, 39),
        bytes: _hex('04 0f 28'),
        endpoint: 0x29,
      ),
      ProbeEntry(
        kind: 'auth_info',
        receivedAt: DateTime.utc(2026, 6, 21, 5, 46, 40),
        bytes: Uint8List(0),
      ),
    ];

    final decoded = decodeProbePart(encodeProbePart(entries));

    expect(decoded, hasLength(2));
    expect(decoded[0].kind, 'battery');
    expect(decoded[0].receivedAt, DateTime.utc(2026, 6, 21, 5, 46, 39));
    expect(decoded[0].bytes, _hex('04 0f 28'));
    expect(decoded[0].endpoint, 0x29);
    expect(decoded[1].kind, 'auth_info');
    expect(decoded[1].bytes, isEmpty);
    expect(decoded[1].endpoint, isNull);
  });
}
