import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/models/ingest_result.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/sync/dump_entry.dart';
import 'package:heliolytics/app/data/services/sync/dump_status.dart';
import 'package:heliolytics/app/data/services/sync/session.dart';
import 'package:heliolytics/app/data/services/sync/session_catalog.dart';
import 'package:heliolytics/app/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/app/data/services/sync/sync_payload.dart';

final DateTime _at = DateTime.utc(2026, 12, 10, 9);

SyncPayload _payload({
  Map<String, int> bytes = const {},
  Map<String, TypeFetchOutcome> incomplete = const {},
}) => SyncPayload(
  session: Session(sessionId: '1', startedAt: _at, endedAt: _at),
  catalog: SessionCatalog(
    chunked: [
      for (final entry in bytes.entries)
        DumpEntry(
          code: entry.key,
          status: DumpStatus.ok,
          samples: entry.value ~/ 4,
          bytes: entry.value,
        ),
    ],
  ),
  rawByCode: {
    for (final entry in bytes.entries)
      if (entry.value > 0) entry.key: Uint8List(entry.value),
  },
  incompleteTypes: incomplete,
);

IngestTypeResult _row(
  String code,
  int rows, {
  List<String> warnings = const [],
}) => IngestTypeResult(
  code: code,
  status: warnings.isEmpty ? IngestStatus.accepted : IngestStatus.partial,
  dropped: 0,
  rows: rows,
  warnings: warnings,
);

void main() {
  test('every type a production sync fetches belongs to a kind', () {
    final grouped = {for (final kind in SyncKind.values) ...kind.typeKeys};

    for (final type in productionRecordTypes) {
      expect(grouped, contains(type.key), reason: type.label);
    }
    expect(grouped, contains(paiChannelJobPart));
  });

  test('OpenPencil lists sixteen kinds', () {
    expect(SyncKind.values, hasLength(16));
    expect(SyncKindsSnapshot.initial().total, 16);
  });

  group('fetch progress', () {
    test('reaching a type starts its kind and leaves the rest waiting', () {
      final kinds = SyncKindsSnapshot.initial().begin().reached('0x48');

      expect(kinds.entryOf(SyncKind.restingHr).status, SyncKindStatus.waiting);
      expect(kinds.entryOf(SyncKind.sleep).status, SyncKindStatus.pulling);
      expect(kinds.entryOf(SyncKind.stress).status, SyncKindStatus.waiting);
      expect(kinds.current, SyncKind.sleep);
      expect(kinds.position, 1);
      expect(kinds.started, isTrue);
    });

    test('a kind with two types is pulling until its last type starts', () {
      final kinds = SyncKindsSnapshot.initial().begin().reached('0x48');

      // 0x42 is sleep's other type; the kind stays pulling while it reads.
      expect(kinds.entryOf(SyncKind.sleep).status, SyncKindStatus.pulling);
      final bothSleep = kinds.reached('0x42');
      expect(bothSleep.entryOf(SyncKind.sleep).status, SyncKindStatus.pulling);
      // Another type starting means sleep has finished.
      expect(
        bothSleep.reached('0x01').entryOf(SyncKind.sleep).status,
        SyncKindStatus.done,
      );
    });

    test('a type outside the table changes nothing', () {
      final kinds = SyncKindsSnapshot.initial().begin();

      expect(identical(kinds.reached('0x99'), kinds), isTrue);
    });

    test('a pushed type never counts the kinds it jumped over', () {
      // A push reads sleep before the earlier kinds.
      final pushed = SyncKindsSnapshot.initial().begin().reached('0x48');

      expect(pushed.entryOf(SyncKind.restingHr).status, SyncKindStatus.waiting);
      expect(pushed.entryOf(SyncKind.activity).status, SyncKindStatus.waiting);
      expect(pushed.entryOf(SyncKind.sleep).status, SyncKindStatus.pulling);
      expect(pushed.doneCount, 0);
      expect(pushed.position, 1);

      // The fetch resumes at the first type; the count never steps back.
      final resumed = pushed.reached('0x3A');
      expect(resumed.position, 1);
      expect(resumed.entryOf(SyncKind.restingHr).status, SyncKindStatus.pulling);
    });

    test('a pushed type read again keeps its done row and count', () {
      final kinds = SyncKindsSnapshot.initial()
          .begin()
          .reached('0x05')
          .reached('0x3B')
          .reached('0x01');
      final done = kinds.entryOf(SyncKind.workouts).status;
      final position = kinds.position;

      final again = kinds.reached('0x05');

      expect(done, SyncKindStatus.done);
      expect(again.entryOf(SyncKind.workouts).status, SyncKindStatus.done);
      expect(again.current, SyncKind.workouts);
      expect(again.position, position);
    });

    test('a long read counts each kind once, never ahead or back', () {
      var kinds = SyncKindsSnapshot.initial().begin();
      var last = kinds.position;
      for (final type in productionRecordTypes) {
        if (type.code == 0x06) continue;
        // The PAI channel job runs before 0x0D and shares its kind.
        if (type.code == 0x0D) kinds = kinds.reached(paiChannelJobPart);
        kinds = kinds.reached(type.key);
        expect(kinds.position, greaterThanOrEqualTo(last), reason: type.key);
        expect(kinds.position, lessThanOrEqualTo(SyncKind.values.length));
        last = kinds.position;
      }

      expect(kinds.doneCount, SyncKind.values.length - 1);
      expect(kinds.position, SyncKind.values.length);
    });

    test('a skipped kind is done without counting before its types', () {
      final kinds = SyncKindsSnapshot.initial().begin();
      expect(kinds.entryOf(SyncKind.hrv).status, SyncKindStatus.waiting);

      // A skip still reports the type; only then does the kind leave waiting.
      final skipped = kinds.reached('0x49').reached('0x4E');
      expect(skipped.entryOf(SyncKind.hrv).status, SyncKindStatus.pulling);

      final past = skipped.reached('0x25');
      expect(past.entryOf(SyncKind.hrv).status, SyncKindStatus.done);
      expect(past.entryOf(SyncKind.hrv).bytes, 0);
    });

    test('a drop fails only the kind being pulled', () {
      final kinds = SyncKindsSnapshot.initial()
          .begin()
          .reached('0x3A')
          .reached('0x48')
          .interrupted();

      expect(kinds.entryOf(SyncKind.sleep).status, SyncKindStatus.failed);
      expect(
        kinds.entryOf(SyncKind.sleep).fetchOutcome,
        TypeFetchOutcome.disconnected,
      );
      expect(kinds.entryOf(SyncKind.restingHr).status, SyncKindStatus.done);
      expect(kinds.entryOf(SyncKind.stress).status, SyncKindStatus.waiting);
    });
  });

  group('after the fetch', () {
    test('an unfinished type fails its kind with the strap outcome', () {
      final kinds = SyncKindsSnapshot.initial().begin().fetched(
        _payload(
          bytes: {'0x48': 594},
          incomplete: {'0x38': TypeFetchOutcome.timedOut},
        ),
        _at,
      );

      final rate = kinds.entryOf(SyncKind.breathingRate);
      expect(rate.status, SyncKindStatus.failed);
      expect(rate.fetchOutcome, TypeFetchOutcome.timedOut);
      expect(kinds.entryOf(SyncKind.sleep).bytes, 594);
      expect(kinds.entryOf(SyncKind.sleep).status, SyncKindStatus.done);
      expect(kinds.failedCount, 1);
      expect(kinds.doneCount, 15);
    });

    test('with nothing to upload a done kind is good now', () {
      final kinds = SyncKindsSnapshot.initial().begin().fetched(
        _payload(),
        _at,
      );

      expect(kinds.entryOf(SyncKind.sleep).lastGoodAt, _at);
    });

    test('with bytes to upload only the upload makes a kind good', () {
      final kinds = SyncKindsSnapshot.initial().begin().fetched(
        _payload(bytes: {'0x48': 594}),
        _at,
      );

      expect(kinds.entryOf(SyncKind.sleep).lastGoodAt, isNull);
    });
  });

  group('per kind clocks', () {
    test('a fetch stamps every kind as checked and a failed one with its error', () {
      final kinds = SyncKindsSnapshot.initial().begin().fetched(
        _payload(
          bytes: {'0x48': 594},
          incomplete: {'0x38': TypeFetchOutcome.timedOut},
        ),
        _at,
      );

      expect(kinds.entries.every((e) => e.lastCheckedAt == _at), isTrue);
      final rate = kinds.entryOf(SyncKind.breathingRate);
      expect(rate.lastError, 'timedOut');
      expect(rate.lastErrorAt, _at);
      expect(kinds.entryOf(SyncKind.sleep).lastError, isNull);
    });

    test('the newest sample is the latest data time the server reports', () {
      final through = DateTime.utc(2026, 12, 10, 8, 30);
      final kinds = SyncKindsSnapshot.initial()
          .begin()
          .fetched(_payload(bytes: {'0x13': 60}), _at)
          .uploaded(
            IngestResult(
              sessionId: '1',
              complete: true,
              types: {
                '0x13': IngestTypeResult(
                  code: '0x13',
                  status: IngestStatus.accepted,
                  dropped: 0,
                  rows: 4,
                  dataThrough: through,
                ),
              },
            ),
            _at,
          );

      expect(kinds.entryOf(SyncKind.stress).newestSampleAt, through);
      expect(kinds.entryOf(SyncKind.sleep).newestSampleAt, isNull);
    });

    test('a later answer without a time never moves the newest sample back', () {
      final through = DateTime.utc(2026, 12, 10, 8, 30);
      IngestResult answer(DateTime? at) => IngestResult(
        sessionId: '1',
        complete: true,
        types: {
          '0x13': IngestTypeResult(
            code: '0x13',
            status: IngestStatus.accepted,
            dropped: 0,
            rows: 1,
            dataThrough: at,
          ),
        },
      );
      final kinds = SyncKindsSnapshot.initial()
          .begin()
          .fetched(_payload(bytes: {'0x13': 60}), _at)
          .uploaded(answer(through), _at)
          .begin()
          .fetched(_payload(bytes: {'0x13': 60}), _at)
          .uploaded(answer(null), _at);

      expect(kinds.entryOf(SyncKind.stress).newestSampleAt, through);
    });

    test('a new run keeps every clock and a rejection records its error', () {
      final kinds = SyncKindsSnapshot.initial()
          .begin()
          .fetched(_payload(bytes: {'0x13': 60}), _at)
          .uploaded(
            IngestResult(
              sessionId: '1',
              complete: false,
              types: {
                '0x13': _row('0x13', 0, warnings: ['type_rejected reason=x']),
              },
            ),
            _at,
          )
          .begin();

      final stress = kinds.entryOf(SyncKind.stress);
      expect(stress.lastCheckedAt, _at);
      expect(stress.lastError, 'type_rejected');
      expect(stress.lastErrorAt, _at);
      expect(stress.status, SyncKindStatus.waiting);
    });

    test('a drop records the error of the kind being pulled', () {
      final kinds = SyncKindsSnapshot.initial()
          .begin()
          .reached('0x48')
          .interrupted(TypeFetchOutcome.disconnected, _at);

      expect(kinds.entryOf(SyncKind.sleep).lastError, 'disconnected');
      expect(kinds.entryOf(SyncKind.sleep).lastErrorAt, _at);
      expect(kinds.entryOf(SyncKind.stress).lastError, isNull);
    });
  });

  group('after the upload', () {
    SyncKindsSnapshot fetched() => SyncKindsSnapshot.initial().begin().fetched(
      _payload(bytes: {'0x48': 594, '0x13': 60}),
      _at,
    );

    test('rows and the good time come from the server answer', () {
      final later = _at.add(const Duration(minutes: 1));
      final kinds = fetched().uploaded(
        IngestResult(
          sessionId: '1',
          complete: true,
          types: {'0x48': _row('0x48', 2), '0x13': _row('0x13', 1440)},
        ),
        later,
      );

      expect(kinds.entryOf(SyncKind.stress).rows, 1440);
      expect(kinds.entryOf(SyncKind.stress).lastGoodAt, later);
      expect(kinds.entryOf(SyncKind.sleep).uploadStatus, IngestStatus.accepted);
    });

    test('a partial answer keeps its kind done and counts it once', () {
      final kinds = fetched().uploaded(
        IngestResult(
          sessionId: '1',
          complete: false,
          types: {
            '0x13': _row('0x13', 10, warnings: ['dropped=2']),
            '0x48': _row('0x48', 2),
          },
        ),
        _at,
      );

      expect(kinds.entryOf(SyncKind.stress).status, SyncKindStatus.done);
      expect(
        kinds.entryOf(SyncKind.stress).uploadStatus,
        IngestStatus.partial,
      );
      expect(kinds.doneCount, SyncKind.values.length);
      expect(kinds.position, SyncKind.values.length);
    });

    test('rows add up over upload parts', () {
      final first = fetched().uploaded(
        IngestResult(
          sessionId: '1',
          complete: true,
          types: {'0x13': _row('0x13', 100)},
        ),
        _at,
      );
      final second = first.uploaded(
        IngestResult(
          sessionId: '2',
          complete: true,
          types: {'0x13': _row('0x13', 40)},
        ),
        _at,
      );

      expect(second.entryOf(SyncKind.stress).rows, 140);
    });

    test('a structural rejection fails the kind and keeps no good time', () {
      final kinds = fetched().uploaded(
        IngestResult(
          sessionId: '1',
          complete: false,
          types: {
            '0x13': _row('0x13', 0, warnings: ['type_rejected reason=x']),
          },
        ),
        _at,
      );

      final stress = kinds.entryOf(SyncKind.stress);
      expect(stress.status, SyncKindStatus.failed);
      expect(stress.rejected, isTrue);
      expect(stress.lastGoodAt, isNull);
    });

    test('a rejected workout summary fails the detail kind with it', () {
      final kinds = SyncKindsSnapshot.initial()
          .begin()
          .fetched(_payload(bytes: {'0x05': 40, '0x06': 40}), _at)
          .uploaded(
            IngestResult(
              sessionId: '1',
              complete: false,
              types: {
                '0x05': _row('0x05', 0, warnings: ['type_rejected x']),
                '0x06': _row('0x06', 9),
              },
            ),
            _at,
          );

      final workouts = kinds.entryOf(SyncKind.workouts);
      expect(workouts.status, SyncKindStatus.failed);
      expect(workouts.rows, 0);
    });
  });

  test('a new run keeps the last good time and clears the status', () {
    final good = SyncKindsSnapshot.initial()
        .begin()
        .fetched(_payload(), _at)
        .begin();

    expect(good.entryOf(SyncKind.sleep).status, SyncKindStatus.waiting);
    expect(good.entryOf(SyncKind.sleep).lastGoodAt, _at);
    expect(good.hasRun, isTrue);
  });
}
