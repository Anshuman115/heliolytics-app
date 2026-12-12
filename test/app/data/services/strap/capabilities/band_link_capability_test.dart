import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_advertised_types.dart';
import 'package:heliolytics/app/data/services/strap/capabilities/strap_feature_bits.dart';
import 'package:heliolytics/app/data/services/strap/endpoint_list/strap_endpoint_list.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';

Uint8List _hex(String text) => Uint8List.fromList([
  for (final byte in text.trim().split(' ')) int.parse(byte, radix: 16),
]);

Uint8List _endpointListReply(List<int> endpoints) => Uint8List.fromList([
  0x04,
  endpoints.length,
  0x00,
  for (final endpoint in endpoints) ...[endpoint & 0xff, endpoint >> 8, 0x00],
]);

Uint8List _advertisedReply(List<int> types) => Uint8List.fromList([
  0x10,
  0x00,
  0x01,
  0x02,
  0x00,
  types.length & 0xff,
  types.length >> 8,
  for (final type in types) ...[type, 0x00],
]);

/// A link whose endpoint replies and control writes are scripted, so the
/// capability queries run without a GATT connection.
class _ScriptedCapabilityLink extends BandLink {
  _ScriptedCapabilityLink(this.logLines) : super(logLines.add);

  final List<String> logLines;
  final replies = <int, List<Uint8List>>{};
  final requests = <({int endpoint, List<int> payload, bool encrypt})>[];
  final controlWrites = <List<int>>[];
  final controlReplies = <Uint8List>[];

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
    requests.add((endpoint: endpoint, payload: payload, encrypt: encrypt));
  }

  @override
  Future<void> writeControlCommand(List<int> command) async {
    controlWrites.add(command);
    final queued = List<Uint8List>.from(controlReplies);
    controlReplies.clear();
    for (final reply in queued) {
      onControlValue(reply);
    }
  }
}

void main() {
  group('readFeatureBits', () {
    test('asks 01 unencrypted on 0x0028 and keeps the blob', () async {
      final logs = <String>[];
      final link = _ScriptedCapabilityLink(logs)
        ..replies[strapFeatureEndpoint] = [_hex('02 01 02 01 ff')];

      final bits = await link.readFeatureBits();

      expect(bits, isNotNull);
      expect(bits!.version, 1);
      expect(link.featureBits, same(bits));
      expect(link.requests, hasLength(1));
      expect(link.requests.single.endpoint, strapFeatureEndpoint);
      expect(link.requests.single.payload, [0x01]);
      expect(link.requests.single.encrypt, isFalse);
      expect(link.probeEntries.map((e) => e.kind), ['feature_blob']);
      expect(link.probeEntries.single.bytes.first, 0x02);
      expect(logs, contains(contains('feature bits: version 1')));
    });

    test('skips the ask when the endpoint list omits 0x0028', () async {
      final link = _ScriptedCapabilityLink(<String>[])
        ..endpointList = StrapEndpointList.fromReply(
          _endpointListReply([0x004b, 0x0048]),
        );

      expect(await link.readFeatureBits(), isNull);
      expect(link.requests, isEmpty);
      expect(link.featureBits, isNull);
    });

    test('no reply logs unknown and keeps the link up', () async {
      final logs = <String>[];
      final link = _ScriptedCapabilityLink(logs);

      expect(await link.readFeatureBits(), isNull);
      expect(link.featureBits, isNull);
      // A failed ask is kept as an entry with no bytes.
      expect(link.probeEntries.single.kind, 'feature_blob');
      expect(link.probeEntries.single.bytes, isEmpty);
      expect(logs, contains(contains('feature bits unknown')));
    });

    test('a 03 push replaces the stored bits', () async {
      final link = _ScriptedCapabilityLink(<String>[]);

      link.handleEndpointPayload(strapFeatureEndpoint, _hex('03 02 02 01 ff'));

      expect(link.featureBits, isNotNull);
      expect(link.featureBits!.version, 2);
      expect(link.featureBits!.bit(2, 0), isTrue);
      expect(link.probeEntries.single.kind, 'feature_blob');
      expect(link.probeEntries.single.bytes.first, 0x03);
    });

    test('a push with a short blob is ignored but kept', () async {
      final link = _ScriptedCapabilityLink(<String>[]);

      link.handleEndpointPayload(strapFeatureEndpoint, _hex('03 01'));

      expect(link.featureBits, isNull);
      expect(link.probeEntries.single.bytes, [0x03, 0x01]);
    });
  });

  group('readAdvertisedTypes', () {
    test('uses endpoint 0x004b when the endpoint list names it', () async {
      final logs = <String>[];
      final link = _ScriptedCapabilityLink(logs)
        ..endpointList = StrapEndpointList.fromReply(
          _endpointListReply([0x004b]),
        )
        ..replies[historyVersionEndpoint] = [
          _advertisedReply([0x01, 0x48]),
        ];

      final advertised = await link.readAdvertisedTypes();

      expect(advertised, isNotNull);
      expect(advertised!.types, [0x01, 0x48]);
      expect(link.advertisedTypes, same(advertised));
      expect(link.requests.single.endpoint, historyVersionEndpoint);
      expect(link.requests.single.payload, historyVersionRequest);
      expect(link.requests.single.encrypt, isFalse);
      expect(link.controlWrites, isEmpty);
      expect(link.probeEntries.map((e) => e.kind), ['history_version']);
      expect(logs, contains(contains('history version reply:')));
    });

    test('uses the control characteristic when 0x004b is not listed', () async {
      final link = _ScriptedCapabilityLink(<String>[])
        ..endpointList = StrapEndpointList.fromReply(
          _endpointListReply([0x0048]),
        )
        ..controlReplies.addAll([
          _advertisedReply([0x01, 0x49]),
        ]);

      final advertised = await link.readAdvertisedTypes();

      expect(advertised, isNotNull);
      expect(advertised!.types, [0x01, 0x49]);
      expect(link.controlWrites, [
        [0x00],
      ]);
      expect(link.requests, isEmpty);
      expect(link.probeEntries.map((e) => e.kind), ['history_version']);
    });

    test('returns the cached value without a second query', () async {
      final link = _ScriptedCapabilityLink(<String>[])
        ..endpointList = StrapEndpointList.fromReply(
          _endpointListReply([0x004b]),
        )
        ..replies[historyVersionEndpoint] = [
          _advertisedReply([0x01]),
          _advertisedReply([0x02]),
        ];

      final first = await link.readAdvertisedTypes();
      final second = await link.readAdvertisedTypes();

      expect(second, same(first));
      expect(link.requests, hasLength(1));
    });

    test('a failed query is not cached', () async {
      final logs = <String>[];
      final link = _ScriptedCapabilityLink(logs)
        ..endpointList = StrapEndpointList.fromReply(
          _endpointListReply([0x004b]),
        );

      expect(await link.readAdvertisedTypes(), isNull);
      expect(link.advertisedTypes, isNull);
      expect(logs, contains(contains('history version unknown')));

      link.replies[historyVersionEndpoint] = [
        _advertisedReply([0x01]),
      ];

      final retried = await link.readAdvertisedTypes();
      expect(retried, isNotNull);
      expect(retried!.types, [0x01]);
      expect(link.requests, hasLength(2));
    });

    test('a reply that does not parse is not cached', () async {
      final link = _ScriptedCapabilityLink(<String>[])
        ..endpointList = StrapEndpointList.fromReply(
          _endpointListReply([0x004b]),
        )
        ..replies[historyVersionEndpoint] = [_hex('11 00 01')];

      expect(await link.readAdvertisedTypes(), isNull);
      expect(link.advertisedTypes, isNull);
      expect(link.probeEntries.map((e) => e.kind), ['history_version']);
    });
  });
}
