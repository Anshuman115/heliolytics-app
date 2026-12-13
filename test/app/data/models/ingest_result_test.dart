import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/core/errors/protocol_exception.dart';

Map<String, dynamic> _response() => {
  'sessionId': 'sess-0001',
  'complete': false,
  'types': {
    '0x01': {
      'status': 'partial',
      'rows': 1234,
      'dropped': 0,
      'trailingBytes': 4,
      'warnings': ['trailing_fragment offset=16892 count=4'],
      'dataThrough': '2026-10-01T18:30:00Z',
    },
    '0x26': {
      'status': 'raw_only',
      'rows': 0,
      'dropped': 13,
      'trailingBytes': 0,
      'warnings': ['spo2_sleep_placeholder offset=1 count=13'],
      'dataThrough': null,
    },
  },
  'warnings': <String>[],
};

void main() {
  test('parses the C2 response with every key present', () {
    final result = IngestResult.fromJson(_response());
    expect(result.sessionId, 'sess-0001');
    expect(result.complete, isFalse);
    expect(result.types, hasLength(2));
    expect(result.types['0x01']!.status, IngestStatus.partial);
    expect(result.types['0x01']!.dropped, 0);
    expect(result.types['0x26']!.status, IngestStatus.rawOnly);
    expect(result.partialCodes, ['0x01']);
    expect(result.droppedRows, 13);
  });

  test('rejects a session id mismatch', () {
    expect(
      () => IngestResult.fromJson(_response(), expectedSessionId: 'other'),
      throwsA(isA<ProtocolException>()),
    );
  });

  test('rejects missing top-level keys', () {
    for (final mutate in <void Function(Map<String, dynamic>)>[
      (j) => j.remove('sessionId'),
      (j) => j.remove('complete'),
      (j) => j.remove('types'),
      (j) => j.remove('warnings'),
      (j) => j['complete'] = 'yes',
    ]) {
      final response = _response();
      mutate(response);
      expect(
        () => IngestResult.fromJson(response),
        throwsA(isA<ProtocolException>()),
      );
    }
  });

  test('rejects an unknown status and non-numeric counts', () {
    final badStatus = _response();
    (badStatus['types'] as Map)['0x01']['status'] = 'skipped';
    expect(
      () => IngestResult.fromJson(badStatus),
      throwsA(isA<ProtocolException>()),
    );

    final badCount = _response();
    (badCount['types'] as Map)['0x01']['dropped'] = 'many';
    expect(
      () => IngestResult.fromJson(badCount),
      throwsA(isA<ProtocolException>()),
    );
  });

  group('per-type fields', () {
    test('parses rows, dropped, flagged, trailingBytes, warnings and dataThrough', () {
      final response = _response();
      (response['types'] as Map)['0x01']['flagged'] = 7;

      final type = IngestResult.fromJson(response).types['0x01']!;

      expect(type.status, IngestStatus.partial);
      expect(type.rows, 1234);
      expect(type.dropped, 0);
      expect(type.flagged, 7);
      expect(type.trailingBytes, 4);
      expect(type.warnings, ['trailing_fragment offset=16892 count=4']);
      expect(type.dataThrough, DateTime.utc(2026, 10, 1, 18, 30));
      expect(type.dataThrough!.isUtc, isTrue);
    });

    test('a dataThrough with an offset becomes the same UTC instant', () {
      final response = _response();
      (response['types'] as Map)['0x01']['dataThrough'] =
          '2026-10-02T00:00:00+05:30';

      final type = IngestResult.fromJson(response).types['0x01']!;

      expect(type.dataThrough, DateTime.utc(2026, 10, 1, 18, 30));
    });

    test('absent optional fields read as empty, a null dataThrough as none', () {
      final result = IngestResult.fromJson({
        'sessionId': 's',
        'complete': true,
        'types': {
          '0x25': {'status': 'accepted', 'dropped': 0},
        },
        'warnings': <String>[],
      });

      final type = result.types['0x25']!;
      expect(type.rows, 0);
      expect(type.flagged, 0);
      expect(type.trailingBytes, 0);
      expect(type.warnings, isEmpty);
      expect(type.dataThrough, isNull);
    });

    test('a present field of the wrong kind is a protocol error', () {
      for (final (key, value) in <(String, Object)>[
        ('rows', 'many'),
        ('flagged', 'some'),
        ('trailingBytes', true),
        ('warnings', 'trailing'),
        ('dataThrough', 'yesterday'),
        ('dataThrough', 5),
      ]) {
        final response = _response();
        (response['types'] as Map)['0x01'][key] = value;
        expect(
          () => IngestResult.fromJson(response),
          throwsA(isA<ProtocolException>()),
          reason: '$key=$value',
        );
      }
    });
  });

  group('type_rejected', () {
    Map<String, dynamic> withWarnings(
      Map<String, List<String>> warningsByCode,
    ) => {
      'sessionId': 's',
      'complete': false,
      'types': {
        for (final e in warningsByCode.entries)
          e.key: {
            'status': 'partial',
            'rows': 10,
            'dropped': 0,
            'warnings': e.value,
          },
      },
      'warnings': <String>[],
    };

    test('a warning starting type_rejected is a structural rejection', () {
      final result = IngestResult.fromJson(
        withWarnings({
          '0x01': ['type_rejected reason=bad_stride'],
          '0x13': ['trailing_fragment offset=1 count=2'],
        }),
      );

      expect(result.types['0x01']!.typeRejected, isTrue);
      expect(result.types['0x13']!.typeRejected, isFalse);
      expect(result.rejectedCodes, {'0x01'});
      expect(result.partialCodes, ['0x13']);
    });

    test('a rejected type stored no rows', () {
      final result = IngestResult.fromJson(
        withWarnings({
          '0x01': ['type_rejected'],
          '0x13': <String>[],
        }),
      );

      expect(result.storedRows, 10);
    });

    test('a warning that only mentions type_rejected is not a rejection', () {
      final result = IngestResult.fromJson(
        withWarnings({
          '0x01': ['note: type_rejected earlier'],
        }),
      );

      expect(result.rejectedCodes, isEmpty);
      expect(result.partialCodes, ['0x01']);
    });

    test('rejecting 0x05 or 0x06 rejects both', () {
      for (final code in ['0x05', '0x06']) {
        final other = code == '0x05' ? '0x06' : '0x05';
        final result = IngestResult.fromJson(
          withWarnings({
            code: ['type_rejected'],
            other: <String>[],
          }),
        );

        expect(result.rejectedCodes, {'0x05', '0x06'}, reason: code);
        expect(result.storedRows, 0, reason: code);
      }
    });
  });
}
