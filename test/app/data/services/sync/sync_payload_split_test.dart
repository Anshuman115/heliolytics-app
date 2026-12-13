import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/strap/probe/probe_entry.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/sync/dump_entry.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';
import 'package:heliolytics/app/data/services/sync/ingest_request_encoder.dart';
import 'package:heliolytics/app/data/services/sync/session.dart';
import 'package:heliolytics/app/data/services/sync/session_catalog.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload_split.dart';

DateTime _at(int hour) => DateTime.utc(2026, 12, 1, hour);

SyncPayload _payload({
  String sessionId = 'sess-1',
  Map<String, int> sizes = const {},
  List<DumpEntry> chunked = const [],
  HealthConfigSnapshot? strapConfig,
}) => SyncPayload(
  session: Session(
    sessionId: sessionId,
    startedAt: _at(8),
    endedAt: _at(9),
    deviceMac: 'AA:BB:CC:DD:EE:FF',
    batteryPercent: 71,
  ),
  catalog: SessionCatalog(chunked: chunked, strapConfig: strapConfig),
  rawByCode: {
    for (final entry in sizes.entries) entry.key: Uint8List(entry.value),
  },
  incompleteTypes: const {'0x13': TypeFetchOutcome.timedOut},
);

DumpEntry _entry(
  String code, {
  int bytes = 0,
  int samples = 0,
  List<SyncPageAnchor> segments = const [],
  DateTime? roundStart,
}) => DumpEntry(
  code: code,
  status: DumpStatus.ok,
  samples: samples,
  bytes: bytes,
  file: '${code}_raw.bin',
  roundStart:
      roundStart ?? (segments.isEmpty ? null : segments.first.roundStart),
  roundSegments: segments,
);

void main() {
  test('the probe goes with the first part and a cut keeps page facts', () {
    final probe = ProbeEntry(
      kind: 'feature_blob',
      receivedAt: _at(8),
      bytes: Uint8List.fromList([2, 1]),
    );
    final base = _payload(
      sizes: {'0x01': 60},
      chunked: [
        _entry(
          '0x01',
          bytes: 60,
          segments: [
            SyncPageAnchor(byteOffset: 0, roundStart: _at(8), status: 1),
            SyncPageAnchor(
              byteOffset: 30,
              roundStart: _at(9),
              status: 1,
              size: 30,
              headerTime: _at(9),
              tzQuarterHours: 22,
              expansionHex: '01',
              compressed: true,
              wireSize: 12,
            ),
          ],
        ),
      ],
    ).withProbe([probe]);

    final parts = splitForUpload(base, budgetBytes: 30, largeBudgetBytes: 500);

    expect(parts, hasLength(2));
    expect(parts[0].probe, [probe]);
    expect(parts[1].probe, isEmpty);
    final moved = parts[1].catalog.chunked.single.roundSegments.single;
    expect(moved.byteOffset, 0);
    expect(moved.size, 30);
    expect(moved.tzQuarterHours, 22);
    expect(moved.expansionHex, '01');
    expect(moved.compressed, isTrue);
    expect(moved.wireSize, 12);
    expect(moved.headerTime, _at(9));
  });

  test('a payload within the budget is returned unchanged', () {
    final payload = _payload(sizes: {'0x01': 60, '0x13': 40});

    final parts = splitForUpload(
      payload,
      budgetBytes: 100,
      largeBudgetBytes: 500,
    );

    expect(parts, hasLength(1));
    expect(identical(parts.single, payload), isTrue);
  });

  test('three types over the budget become two parts in fetch order', () {
    const snapshot = HealthConfigSnapshot(
      version: 1,
      spo2AllDay: false,
      sleepBreathing: null,
      spo2LowAlert: 0,
    );
    final payload = _payload(
      sizes: {'0x2E': 20, '0x01': 60, '0x13': 30},
      strapConfig: snapshot,
    );

    final parts = splitForUpload(
      payload,
      budgetBytes: 100,
      largeBudgetBytes: 500,
    );

    expect(parts, hasLength(2));
    expect(parts[0].rawByCode.keys, ['0x01', '0x13']);
    expect(parts[1].rawByCode.keys, ['0x2E']);
    expect(parts[0].session.sessionId, 'sess-1');
    expect(parts[1].session.sessionId, 'sess-1-p2');
    expect(parts[0].catalog.strapConfig, same(snapshot));
    expect(parts[1].catalog.strapConfig, isNull);
    for (final part in parts) {
      expect(part.session.startedAt, payload.session.startedAt);
      expect(part.session.endedAt, payload.session.endedAt);
      expect(part.session.deviceMac, payload.session.deviceMac);
      expect(part.session.batteryPercent, payload.session.batteryPercent);
      expect(part.incompleteTypes, same(payload.incompleteTypes));
    }
  });

  test(
    'a type over the budget is cut at page offsets with rebased anchors',
    () {
      final anchors = [
        SyncPageAnchor(byteOffset: 0, roundStart: _at(0)),
        SyncPageAnchor(byteOffset: 40, roundStart: _at(1)),
        SyncPageAnchor(byteOffset: 90, roundStart: _at(2)),
        SyncPageAnchor(byteOffset: 130, roundStart: _at(3)),
        SyncPageAnchor(byteOffset: 160, roundStart: _at(4)),
      ];
      final payload = _payload(
        sizes: {'0x01': 220},
        chunked: [_entry('0x01', bytes: 220, samples: 55, segments: anchors)],
      );

      final parts = splitForUpload(
        payload,
        budgetBytes: 100,
        largeBudgetBytes: 500,
      );

      expect(parts, hasLength(3));
      expect(
        [for (final part in parts) part.rawByCode['0x01']!.length],
        [90, 70, 60],
      );
      final entries = [for (final part in parts) part.catalog.chunked.single];
      expect(entries[0].samples, 55);
      expect(entries[0].bytes, 90);
      expect(entries[0].roundStart, _at(0));
      expect(entries[0].roundSegments.map((s) => s.byteOffset), [0, 40]);
      expect(entries[1].samples, 0);
      expect(entries[1].bytes, 70);
      expect(entries[1].roundStart, _at(2));
      expect(entries[1].roundSegments.map((s) => s.byteOffset), [0, 40]);
      expect(entries[1].roundSegments.map((s) => s.roundStart), [
        _at(2),
        _at(3),
      ]);
      expect(entries[2].bytes, 60);
      expect(entries[2].roundStart, _at(4));
      expect(entries[2].roundSegments.single.byteOffset, 0);
      expect(parts[1].session.sessionId, 'sess-1-p2');
      expect(parts[2].session.sessionId, 'sess-1-p3');
    },
  );

  test('a page larger than the budget throws', () {
    final payload = _payload(
      sizes: {'0x01': 220},
      chunked: [
        _entry(
          '0x01',
          bytes: 220,
          segments: [
            SyncPageAnchor(byteOffset: 0, roundStart: _at(0)),
            SyncPageAnchor(byteOffset: 150, roundStart: _at(1)),
          ],
        ),
      ],
    );

    expect(
      () => splitForUpload(payload, budgetBytes: 100, largeBudgetBytes: 500),
      throwsA(
        isA<IngestEncodingException>().having(
          (e) => e.message,
          'message',
          'One strap page is larger than the upload limit.',
        ),
      ),
    );
  });

  test('an oversized type without page anchors throws', () {
    final payload = _payload(sizes: {'0x01': 220});

    expect(
      () => splitForUpload(payload, budgetBytes: 100, largeBudgetBytes: 500),
      throwsA(isA<IngestEncodingException>()),
    );
  });

  test('a long session id stays within the 64-character limit', () {
    final payload = _payload(
      sessionId: 's' * 64,
      sizes: {'0x01': 60, '0x13': 60},
    );

    final parts = splitForUpload(
      payload,
      budgetBytes: 100,
      largeBudgetBytes: 500,
    );

    expect(parts, hasLength(2));
    expect(parts[0].session.sessionId, 's' * 64);
    expect(parts[1].session.sessionId, endsWith('-p2'));
    expect(parts[1].session.sessionId.length, 64);
  });

  test('bytes before the first anchor stay in the first piece', () {
    final payload = _payload(
      sizes: {'0x01': 150},
      chunked: [
        _entry(
          '0x01',
          bytes: 150,
          samples: 30,
          roundStart: _at(5),
          segments: [
            SyncPageAnchor(byteOffset: 10, roundStart: _at(6)),
            SyncPageAnchor(byteOffset: 80, roundStart: _at(7)),
          ],
        ),
      ],
    );

    final parts = splitForUpload(
      payload,
      budgetBytes: 100,
      largeBudgetBytes: 500,
    );

    expect(parts, hasLength(2));
    expect(parts[0].rawByCode['0x01']!.length, 80);
    final first = parts[0].catalog.chunked.single;
    expect(first.samples, 30);
    expect(first.roundStart, _at(5));
    expect(first.roundSegments.map((s) => s.byteOffset), [10]);
    expect(first.roundSegments.single.roundStart, _at(6));
    final second = parts[1].catalog.chunked.single;
    expect(second.roundStart, _at(7));
    expect(second.roundSegments.map((s) => s.byteOffset), [0]);
  });

  test('each part carries only its own catalog entries', () {
    final payload = _payload(
      sizes: {'0x01': 60, '0x13': 60},
      chunked: [
        _entry('0x01', bytes: 60),
        _entry('0x13', bytes: 60),
        _entry('0x2E', bytes: 80),
      ],
    );

    final parts = splitForUpload(
      payload,
      budgetBytes: 100,
      largeBudgetBytes: 500,
    );

    expect(parts, hasLength(2));
    expect(parts[0].catalog.chunked.map((e) => e.code), ['0x01', '0x2E']);
    expect(parts[1].catalog.chunked.map((e) => e.code), ['0x13']);
  });

  group('workout pair marks', () {
    DumpEntry withMark(String code, int bytes) => DumpEntry(
      code: code,
      status: DumpStatus.ok,
      samples: 0,
      bytes: bytes,
      file: '${code}_raw.bin',
      cursor: _at(10),
    );

    Map<String, DateTime?> marks(List<SyncPayload> parts) => {
      for (final part in parts)
        for (final entry in part.catalog.chunked) entry.code: entry.cursor,
    };

    test('0x05 and 0x06 move to the same part, each keeping its mark', () {
      final payload = _payload(
        sizes: {'0x01': 60, '0x05': 30, '0x06': 30},
        chunked: [
          _entry('0x01', bytes: 60),
          withMark('0x05', 30),
          withMark('0x06', 30),
        ],
      );

      final parts = splitForUpload(
        payload,
        budgetBytes: 100,
        largeBudgetBytes: 500,
      );

      expect(parts, hasLength(2));
      expect(parts[0].rawByCode.keys, ['0x01']);
      expect(parts[1].rawByCode.keys, ['0x05', '0x06']);
      expect(marks(parts)['0x05'], _at(10));
      expect(marks(parts)['0x06'], _at(10));
    });

    test('a pair too big for one part withholds both marks', () {
      final payload = _payload(
        sizes: {'0x05': 70, '0x06': 70},
        chunked: [withMark('0x05', 70), withMark('0x06', 70)],
      );

      final parts = splitForUpload(
        payload,
        budgetBytes: 100,
        largeBudgetBytes: 500,
      );

      expect(parts, hasLength(2));
      expect(marks(parts), {'0x05': isNull, '0x06': isNull});
      for (final part in parts) {
        for (final entry in part.catalog.chunked) {
          expect(entry.toJson().containsKey('cursor'), isFalse);
        }
      }
    });
  });

  test('the channel job reply and its entry go with the first part', () {
    final payload = _payload(
      sizes: {'0x2E': 20, '0x01': 60, '0x13': 30, paiChannelJobPart: 10},
      chunked: [
        _entry('0x2E', bytes: 20),
        _entry('0x01', bytes: 60),
        _entry('0x13', bytes: 30),
        _entry(paiChannelJobPart, bytes: 10),
      ],
    );

    final parts = splitForUpload(
      payload,
      budgetBytes: 100,
      largeBudgetBytes: 500,
    );

    expect(parts, hasLength(2));
    expect(parts.first.rawByCode.keys, contains(paiChannelJobPart));
    expect(parts.last.rawByCode.keys, isNot(contains(paiChannelJobPart)));
    expect(
      parts
          .expand((p) => p.catalog.chunked)
          .where((e) => e.code == paiChannelJobPart),
      hasLength(1),
    );
  });

  group('a firmware log page over the budget', () {
    final probe = ProbeEntry(
      kind: 'feature_blob',
      receivedAt: _at(8),
      bytes: Uint8List.fromList([2, 1]),
    );

    SyncPayload big({Map<String, int>? sizes}) => _payload(
      sizes: sizes ?? {'0x01': 60, '0x13': 60, '0x07': 101},
      chunked: [
        _entry('0x01', bytes: 60),
        _entry('0x13', bytes: 60),
        _entry(
          '0x07',
          bytes: 101,
          segments: [
            SyncPageAnchor(byteOffset: 0, roundStart: _at(8), status: 1),
          ],
        ),
      ],
    ).withProbe([probe]);

    test('goes alone in its own part with no probe', () {
      final parts = splitForUpload(
        big(),
        budgetBytes: 100,
        largeBudgetBytes: 500,
      );

      expect(parts, hasLength(3));
      expect(parts[0].rawByCode.keys, ['0x01']);
      expect(parts[1].rawByCode.keys, ['0x13']);
      final large = parts.last;
      expect(large.rawByCode.keys, ['0x07']);
      expect(large.rawByCode['0x07'], hasLength(101));
      expect(large.catalog.chunked.map((e) => e.code), ['0x07']);
      expect(large.catalog.chunked.single.bytes, 101);
      expect(large.probe, isEmpty);
      expect(large.catalog.strapConfig, isNull);
      expect(parts[0].probe, [probe]);
      for (final part in parts.take(2)) {
        expect(part.rawByCode.containsKey('0x07'), isFalse);
        expect(part.catalog.chunked.any((e) => e.code == '0x07'), isFalse);
      }
      expect(large.session.sessionId, 'sess-1-p3');
      expect(large.incompleteTypes, same(parts[0].incompleteTypes));
    });

    test('keeps the first part when the others fit in one', () {
      final parts = splitForUpload(
        big(sizes: {'0x01': 30, '0x13': 30, '0x07': 101}),
        budgetBytes: 100,
        largeBudgetBytes: 500,
      );

      expect(parts, hasLength(2));
      expect(parts[0].rawByCode.keys, ['0x01', '0x13']);
      expect(parts[0].probe, [probe]);
      expect(parts[1].rawByCode.keys, ['0x07']);
      expect(parts[1].probe, isEmpty);
    });

    test('alone it is one part with the whole catalog and no probe', () {
      final source = big(sizes: {'0x07': 101});
      final parts = splitForUpload(
        source,
        budgetBytes: 100,
        largeBudgetBytes: 500,
      );

      expect(parts, hasLength(1));
      expect(parts.single.rawByCode.keys, ['0x07']);
      expect(parts.single.probe, isEmpty);
      expect(parts.single.session.sessionId, 'sess-1');
      // Every type's status and the health settings still reach the server.
      expect(parts.single.catalog, same(source.catalog));
    });

    test('over the large budget throws', () {
      expect(
        () => splitForUpload(
          big(sizes: {'0x01': 60, '0x07': 501}),
          budgetBytes: 100,
          largeBudgetBytes: 500,
        ),
        throwsA(isA<IngestEncodingException>()),
      );
    });

    test('another type over the budget still throws', () {
      expect(
        () => splitForUpload(
          big(sizes: {'0x01': 101, '0x07': 101}),
          budgetBytes: 100,
          largeBudgetBytes: 500,
        ),
        throwsA(isA<IngestEncodingException>()),
      );
    });
  });
}
