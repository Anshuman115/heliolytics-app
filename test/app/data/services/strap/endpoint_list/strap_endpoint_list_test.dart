import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/band_alerts/zepp_service_registry.dart';
import 'package:heliolytics/app/data/services/strap/endpoint_list/strap_endpoint_list.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';

/// One reply captured on the June dump, 87 bytes: 28 entries after a 3-byte
/// header.
final Uint8List capturedReply = _hex(
  '04 1c 00 00 00 00 81 00 01 15 00 00 47 00 00 29 00 00 17 00 01 '
  '28 00 00 43 00 00 0a 00 01 30 00 01 0d 00 00 48 00 00 16 00 00 '
  '22 00 00 49 00 00 32 00 00 36 00 01 1d 00 00 31 00 00 18 00 01 '
  '82 00 00 25 00 00 4b 00 00 0c 00 01 4d 00 01 19 00 01 0f 00 00 '
  '1a 00 01',
);

Uint8List _hex(String text) => Uint8List.fromList([
  for (final byte in text.trim().split(' ')) int.parse(byte, radix: 16),
]);

/// A list as the strap would send it, for tests that do not need the capture.
Uint8List replyOf(List<int> endpoints) => Uint8List.fromList([
  0x04,
  endpoints.length,
  0x00,
  for (final endpoint in endpoints) ...[
    endpoint & 0xff,
    endpoint >> 8,
    0x00,
  ],
]);

class _ScriptedLink extends BandLink {
  _ScriptedLink({void Function(String)? log}) : super(log ?? (_) {});

  Uint8List? reply;
  final requests = <({int endpoint, List<int> payload, bool encrypt})>[];
  int waits = 0;

  @override
  Future<Uint8List?> awaitEndpointPayload(
    int endpoint, {
    Duration timeout = const Duration(seconds: 4),
  }) async {
    waits++;
    expect(endpoint, strapEndpointListEndpoint);
    return reply;
  }

  @override
  Future<void> sendEndpointPayload(
    int endpoint,
    List<int> payload, {
    bool encrypt = false,
  }) async {
    requests.add((endpoint: endpoint, payload: payload, encrypt: encrypt));
  }
}

void main() {
  group('StrapEndpointList', () {
    test('parses the captured 87 byte reply into 28 endpoints', () {
      final list = StrapEndpointList.fromReply(capturedReply);

      expect(list, isNotNull);
      expect(list!.entries, hasLength(28));
      expect(list.raw, hasLength(87));
      for (final endpoint in [0x004b, 0x0049, 0x0022, 0x0032, 0x0028]) {
        expect(
          list.isListed(endpoint),
          isTrue,
          reason: '0x${endpoint.toRadixString(16)} is in the capture',
        );
      }
      expect(list.isListed(0x0001), isFalse);
      expect(list.entries.first.endpoint, 0x0000);
      expect(list.isListed(0x0000), isTrue);
    });

    test('keeps the flag byte of every entry as received', () {
      final list = StrapEndpointList.fromReply(capturedReply)!;

      final flagged = {
        for (final entry in list.entries)
          if (entry.flag != 0) entry.endpoint: entry.flag,
      };
      expect(flagged, {
        0x0081: 0x01,
        0x0017: 0x01,
        0x000a: 0x01,
        0x0030: 0x01,
        0x0036: 0x01,
        0x0018: 0x01,
        0x000c: 0x01,
        0x004d: 0x01,
        0x0019: 0x01,
        0x001a: 0x01,
      });
    });

    test('rejects a reply too short for its count', () {
      expect(StrapEndpointList.fromReply(Uint8List.fromList([0x04, 0x02])), isNull);
      expect(
        StrapEndpointList.fromReply(
          Uint8List.fromList([0x04, 0x02, 0x00, 0x28, 0x00, 0x00]),
        ),
        isNull,
      );
    });

    test('rejects a reply that does not start with 04', () {
      final reply = Uint8List.fromList(replyOf([0x0028]));
      reply[0] = 0x02;

      expect(StrapEndpointList.fromReply(reply), isNull);
    });
  });

  group('endpointListAllows', () {
    test('a read list decides its listed jobs and nothing else', () {
      final list = StrapEndpointList.fromReply(replyOf([0x0028, 0x0048]))!;

      expect(endpointListAllows(list, 0x0048), isTrue);
      expect(endpointListAllows(list, 0x0049), isFalse);
      expect(endpointListAllows(list, 0x0022), isFalse);
      expect(endpointListAllows(list, 0x01), isTrue);
    });

    test('a missing list asks every endpoint', () {
      for (final endpoint in endpointListedJobs) {
        expect(endpointListAllows(null, endpoint), isTrue);
      }
    });
  });

  group('BandLink.readEndpointList', () {
    test('sends 03 unencrypted on 0x0000 and keeps the parsed list', () async {
      final link = _ScriptedLink()..reply = capturedReply;

      final list = await link.readEndpointList();

      expect(list, isNotNull);
      expect(list!.entries, hasLength(28));
      expect(link.endpointList, same(list));
      expect(link.requests, hasLength(1));
      expect(link.requests.single.endpoint, 0x0000);
      expect(link.requests.single.payload, [0x03]);
      expect(link.requests.single.encrypt, isFalse);
    });

    test('reads once per connection', () async {
      final link = _ScriptedLink()..reply = capturedReply;

      final first = await link.readEndpointList();
      final second = await link.readEndpointList();

      expect(second, same(first));
      expect(link.waits, 1);
      expect(link.requests, hasLength(1));
    });

    test('no reply leaves every endpoint listed and is not retried', () async {
      final link = _ScriptedLink();

      expect(await link.readEndpointList(), isNull);
      expect(await link.readEndpointList(), isNull);

      expect(link.endpointList, isNull);
      expect(link.waits, 1);
      expect(link.requests, hasLength(1));
      expect(endpointListAllows(link.endpointList, 0x0049), isTrue);
    });

    test('a reply that does not parse leaves every endpoint listed', () async {
      final link = _ScriptedLink()
        ..reply = Uint8List.fromList([0x04, 0x02, 0x00, 0x28]);

      expect(await link.readEndpointList(), isNull);
      expect(link.endpointList, isNull);
    });

    test('logs a reply that never came', () async {
      final lines = <String>[];
      final link = _ScriptedLink(log: lines.add);

      await link.readEndpointList();

      expect(lines, contains(contains('every endpoint counts as listed')));
    });
  });

  test('the band alerts registry returns the shared parse', () async {
    final link = _ScriptedLink()..reply = capturedReply;
    final lines = <String>[];

    final list = await ZeppServiceRegistry(log: lines.add).requestServices(link);

    expect(list, same(link.endpointList));
    expect(list!.entries, hasLength(28));
    expect(link.requests.single.payload, [0x03]);
    expect(lines.last, contains('28 endpoints'));
  });

  test('the band alerts registry logs a missing list', () async {
    final link = _ScriptedLink();
    final lines = <String>[];

    expect(
      await ZeppServiceRegistry(log: lines.add).requestServices(link),
      isNull,
    );

    expect(lines.last, contains('every endpoint counts as listed'));
  });
}
