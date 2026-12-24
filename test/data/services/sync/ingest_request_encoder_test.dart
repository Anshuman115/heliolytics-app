import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/data/services/strap/probe/probe_entry.dart';
import 'package:heliolytics/data/services/sync/dump_entry.dart';
import 'package:heliolytics/data/services/sync/dump_status.dart';
import 'package:heliolytics/data/services/sync/session.dart';
import 'package:heliolytics/data/services/sync/session_catalog.dart';
import 'package:heliolytics/data/services/sync/sync_payload.dart';
import 'package:heliolytics/data/services/sync/ingest_request_encoder.dart';

SyncPayload _payload({
  String mac = '02:00:00:00:00:01',
  DateTime? endedAt,
  Map<String, Uint8List>? raw,
}) {
  final start = DateTime.utc(2026, 10, 1, 20);
  return SyncPayload(
    session: Session(
      sessionId: 'sess-0001',
      startedAt: start,
      endedAt: endedAt ?? start.add(const Duration(hours: 8)),
      deviceMac: mac,
      batteryPercent: 84,
    ),
    catalog: const SessionCatalog(chunked: []),
    rawByCode:
        raw ??
        {
          '0x25': Uint8List.fromList([0x00, 0xFF, 0x0D, 0x0A, 0x7F, 0x80]),
        },
  );
}

void main() {
  final encoder = IngestRequestEncoder();

  test('finalizes one body whose boundary matches the returned type', () async {
    final encoded = await encoder.encode(_payload());
    final boundary = encoded.contentType.split('boundary=').last;
    expect(encoded.contentType, startsWith('multipart/form-data; boundary='));
    expect(boundary, isNotEmpty);

    final text = latin1.decode(encoded.body);
    expect(text, startsWith('--$boundary\r\n'));
    expect(text, endsWith('--$boundary--\r\n'));
    expect(text, contains('name="session"'));
    expect(text, contains('name="catalog"'));
    expect(text, contains('name="0x25_raw.bin"'));
    expect(text, contains('filename="0x25_raw.bin"'));
    expect(encoded.sessionId, 'sess-0001');
  });

  test('uploads probe_raw.bin with every entry, and none when empty', () async {
    final withProbe = _payload().withProbe([
      ProbeEntry(
        kind: 'history_version',
        receivedAt: DateTime.utc(2026, 12, 13, 8),
        bytes: Uint8List(0),
      ),
      ProbeEntry(
        kind: 'battery',
        receivedAt: DateTime.utc(2026, 12, 13, 8, 0, 1),
        bytes: Uint8List.fromList([0x04, 0x0f]),
        endpoint: 0x29,
      ),
    ]);

    final text = latin1.decode((await encoder.encode(withProbe)).body);
    final plain = latin1.decode((await encoder.encode(_payload())).body);

    expect(text, contains('name="probe_raw.bin"'));
    expect(
      text,
      contains(
        '[{"kind":"history_version","receivedAt":"2026-12-13T08:00:00.000Z",'
        '"hex":""},{"kind":"battery","receivedAt":"2026-12-13T08:00:01.000Z",'
        '"hex":"040f","endpoint":41}]',
      ),
    );
    expect(plain, isNot(contains('probe_raw.bin')));
  });

  test('keeps binary bytes, CRLF and non-ASCII JSON intact', () async {
    final encoded = await encoder.encode(
      _payload(
        raw: {
          '0x01': Uint8List.fromList([0x00, 0xFF, 0x0D, 0x0A, 0x7F, 0x80]),
        },
      ),
    );
    final haystack = encoded.body;
    var found = false;
    for (var i = 0; i + 6 <= haystack.length; i++) {
      if (haystack[i] == 0x00 &&
          haystack[i + 1] == 0xFF &&
          haystack[i + 2] == 0x0D &&
          haystack[i + 3] == 0x0A &&
          haystack[i + 4] == 0x7F &&
          haystack[i + 5] == 0x80) {
        found = true;
        break;
      }
    }
    expect(found, isTrue, reason: 'raw part bytes must be copied verbatim');

    final session = utf8.decode(haystack, allowMalformed: true);
    expect(session, contains('"batteryPercent":84'));
    expect(session, contains('"deviceMac":"02:00:00:00:00:01"'));
  });

  test('a second encode freezes its own boundary', () async {
    final first = await encoder.encode(_payload());
    final second = await encoder.encode(_payload());
    expect(first.contentType, isNot(second.contentType));
    for (final encoded in [first, second]) {
      final boundary = encoded.contentType.split('boundary=').last;
      expect(latin1.decode(encoded.body), startsWith('--$boundary\r\n'));
    }
  });

  test('rejects a session that ends before it starts', () async {
    await expectLater(
      encoder.encode(_payload(endedAt: DateTime.utc(2026, 10, 1, 19))),
      throwsA(isA<IngestEncodingException>()),
    );
  });

  test('rejects an invalid MAC and an empty upload', () async {
    await expectLater(
      encoder.encode(_payload(mac: '00:11:22')),
      throwsA(isA<IngestEncodingException>()),
    );
    await expectLater(
      encoder.encode(_payload(raw: {})),
      throwsA(isA<IngestEncodingException>()),
    );
    await expectLater(
      encoder.encode(_payload(raw: {'0x25': Uint8List(0)})),
      throwsA(isA<IngestEncodingException>()),
    );
  });

  test('enforces the byte cap and the part cap', () async {
    final tiny = IngestRequestEncoder(maxBytes: 64);
    await expectLater(
      tiny.encode(_payload()),
      throwsA(isA<IngestEncodingException>()),
    );
    final onePart = IngestRequestEncoder(maxParts: 2);
    await expectLater(
      onePart.encode(_payload()),
      throwsA(isA<IngestEncodingException>()),
    );
  });

  test('ignores codes outside the production fetch list', () async {
    final encoded = await encoder.encode(
      _payload(
        raw: {
          '0x25': Uint8List.fromList([1, 2, 3]),
          '0x07': Uint8List.fromList([9, 9, 9]),
        },
      ),
    );
    final text = latin1.decode(encoded.body);
    expect(text, contains('0x25_raw.bin'));
    expect(text, isNot(contains('0x07_raw.bin')));
  });

  test('uploads per-minute activity as 0x58_raw.bin', () async {
    final encoded = await encoder.encode(
      _payload(raw: {'0x58': Uint8List(24)}),
    );
    expect(latin1.decode(encoded.body), contains('name="0x58_raw.bin"'));
  });

  test('a channel job reply uploads as its own part', () async {
    final encoded = await encoder.encode(
      _payload(
        raw: {
          '0x25': Uint8List.fromList([1, 2, 3]),
          paiChannelJobPart: Uint8List.fromList([0x0d, 0, 1, 7, 7]),
        },
      ),
    );

    expect(latin1.decode(encoded.body), contains('ch0022_0c_raw.bin'));
  });

  group('upload part limit', () {
    final types = [for (final type in productionRecordTypes) type.key];
    final probe = ProbeEntry(
      kind: 'history_version',
      receivedAt: DateTime.utc(2026, 12, 13, 8),
      bytes: Uint8List(0),
    );

    /// Every record type, the probe, session and catalog (37 parts) and
    /// [jobs].
    Future<({List<String> jobs, String text})> encode(
      List<String> jobs, {
      int maxParts = 40,
    }) async {
      final base = _payload(
        raw: {
          for (final key in [...types, ...jobs]) key: Uint8List(1),
        },
      );
      final encoded = await IngestRequestEncoder(maxParts: maxParts).encode(
        SyncPayload(
          session: base.session,
          catalog: SessionCatalog(
            chunked: [
              for (final job in jobs)
                DumpEntry(
                  code: job,
                  status: DumpStatus.ok,
                  samples: 0,
                  bytes: 1,
                ),
            ],
          ),
          rawByCode: base.rawByCode,
          probe: [probe],
        ),
      );
      return (jobs: encoded.jobParts, text: latin1.decode(encoded.body));
    }

    test('40 parts go whole', () async {
      final sent = await encode(readinessParts);

      expect(sent.jobs, readinessParts);
    });

    test('41 parts leave out 06', () async {
      final sent = await encode(channelJobParts);

      expect(sent.jobs, [
        readinessScorePart,
        readinessStressPart,
        paiChannelJobPart,
      ]);
      expect(sent.text, isNot(contains(readinessDataPart)));
    });

    test('three over leaves out all readiness and keeps PAI', () async {
      final sent = await encode(channelJobParts, maxParts: 38);

      expect(sent.jobs, [paiChannelJobPart]);
      expect(sent.text, isNot(contains('ch0049')));
    });
  });
}
