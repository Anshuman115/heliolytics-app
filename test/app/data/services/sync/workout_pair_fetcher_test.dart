import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/sync/workout_pair_fetcher.dart';

/// One scripted exchange: the code and cursor the job must ask for, and the
/// page the strap answers with.
class _Step {
  _Step(this.code, this.since, this.result);

  final int code;
  final DateTime since;
  final TypeFetchResult result;
}

class _ScriptedStrap {
  _ScriptedStrap(this.steps);

  final List<_Step> steps;
  final List<({int code, DateTime since})> requests = [];
  int _served = 0;

  Future<TypeFetchResult> exchange(
    int code,
    DateTime since, {
    required Duration timeLeft,
  }) async {
    requests.add((code: code, since: since));
    if (_served >= steps.length) {
      fail(
        'unexpected exchange 0x${code.toRadixString(16)} at '
        '${since.toIso8601String()}',
      );
    }
    final step = steps[_served++];
    expect(
      code,
      step.code,
      reason: 'exchange $_served asks for 0x${code.toRadixString(16)}',
    );
    expect(
      since.isAtSameMomentAs(step.since),
      isTrue,
      reason:
          'exchange $_served cursor ${since.toIso8601String()} != '
          '${step.since.toIso8601String()}',
    );
    return step.result;
  }
}

class _Workout {
  const _Workout(this.start);

  final DateTime start;
}

/// A strap whose summary answer depends on the requested START: it answers
/// with the first workout whose start is at or after the request, so the same
/// request returns the same page. [repeat] returns the same first page
/// whatever is asked.
class _CursorStrap {
  _CursorStrap({required this.workouts, this.repeat = false});

  final List<_Workout> workouts;
  final bool repeat;
  final List<({int code, DateTime since})> requests = [];
  DateTime? _summaryRequest;
  _Workout? _summaryPage;

  Future<TypeFetchResult> exchange(
    int code,
    DateTime since, {
    required Duration timeLeft,
  }) async {
    requests.add((code: code, since: since));
    if (code == 0x06) {
      expect(
        _summaryRequest != null && since.isAtSameMomentAs(_summaryRequest!),
        isTrue,
        reason: 'the detail asks at the summary cursor',
      );
      final page = _summaryPage;
      return page == null
          ? _empty(since)
          : (
              raw: _detailPage(page.start),
              expected: 1,
              outcome: TypeFetchOutcome.complete,
              roundStart: page.start,
              roundSegments: const <SyncPageAnchor>[],
            );
    }
    final page = repeat ? workouts.first : _firstSince(since);
    _summaryRequest = since;
    _summaryPage = page;
    return page == null
        ? _empty(since)
        : (
            raw: _summaryBlob(page.start),
            expected: 1,
            outcome: TypeFetchOutcome.complete,
            roundStart: page.start,
            roundSegments: const <SyncPageAnchor>[],
          );
  }

  _Workout? _firstSince(DateTime since) {
    for (final workout in workouts) {
      if (!workout.start.isBefore(since)) return workout;
    }
    return null;
  }

  TypeFetchResult _empty(DateTime since) => (
    raw: Uint8List(0),
    expected: 0,
    outcome: TypeFetchOutcome.complete,
    roundStart: null,
    roundSegments: const <SyncPageAnchor>[],
  );
}

void main() {
  final start = DateTime.utc(2026, 6, 22, 14, 10);
  final header = start;
  final trackId = start.add(const Duration(minutes: 6));
  final detailBytes = _detailPage(trackId);
  final summaryBytes = _summaryBlob(trackId);
  final farNow = start.add(const Duration(hours: 1));
  final farDeadline = start.add(const Duration(days: 1));

  _Step summary(
    DateTime cursor, {
    DateTime? at,
    Uint8List? raw,
    TypeFetchOutcome outcome = TypeFetchOutcome.complete,
    int expected = 1,
  }) => _Step(0x05, cursor, (
    raw: raw ?? summaryBytes,
    expected: expected,
    outcome: outcome,
    roundStart: at ?? cursor,
    roundSegments: const [],
  ));

  _Step emptySummary(DateTime cursor) => _Step(0x05, cursor, (
    raw: Uint8List(0),
    expected: 0,
    outcome: TypeFetchOutcome.complete,
    roundStart: null,
    roundSegments: const [],
  ));

  _Step detail(
    DateTime cursor, {
    DateTime? at,
    Uint8List? raw,
    TypeFetchOutcome outcome = TypeFetchOutcome.complete,
  }) => _Step(0x06, cursor, (
    raw: raw ?? detailBytes,
    expected: 1,
    outcome: outcome,
    // The strap stamps a detail page with its workout's start, not with the
    // cursor it was asked at.
    roundStart: at ?? trackId,
    roundSegments: const [],
  ));

  final minuteAfter = start.add(const Duration(minutes: 1));
  final nextSecond = start.add(const Duration(seconds: 1));

  test('a summary is followed by its detail at the same cursor', () async {
    final strap = _ScriptedStrap([
      summary(start, at: header),
      detail(start),
      emptySummary(nextSecond),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(strap.requests.map((r) => (r.code, r.since)), [
      (0x05, start),
      (0x06, start),
      (0x05, nextSecond),
    ]);
    expect(job.outcome, TypeFetchOutcome.complete);
    expect(job.failed, isFalse);
    expect(job.incomplete, isNull);
    expect(job.summaryRaw, summaryBytes);
    expect(job.detailRaw, detailBytes);
    expect(job.summarySegments.single.byteOffset, 0);
    expect(job.detailSegments.single.byteOffset, 0);
    expect(job.summaryRoundStart, header);
    expect(job.detailRoundStart, trackId);
    expect(job.detailSegments.single.workoutTrackId, _seconds(trackId));
    expect(job.unmatchedDetailPages, 0);
  });

  test('the next START is the summary header plus one second', () async {
    final late = DateTime.utc(2026, 6, 22, 14, 16);
    final lateTrack = DateTime.utc(2026, 6, 22, 14, 17);
    final strap = _ScriptedStrap([
      summary(start, at: header),
      detail(start),
      summary(nextSecond, at: late, raw: _summaryBlob(lateTrack)),
      detail(nextSecond),
      emptySummary(late.add(const Duration(seconds: 1))),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(strap.requests[2], (code: 0x05, since: nextSecond));
    expect(job.summarySegments.map((s) => s.byteOffset), [
      0,
      summaryBytes.length,
    ]);
    expect(
      job.cursor.isAtSameMomentAs(lateTrack.add(const Duration(seconds: 1))),
      isTrue,
    );
  });

  test('both cursors end at the largest track id plus one second', () async {
    final secondHeader = minuteAfter;
    final secondTrack = DateTime.utc(2026, 6, 22, 14, 40);
    final strap = _ScriptedStrap([
      summary(start, at: header),
      detail(start),
      summary(nextSecond, at: secondHeader, raw: _summaryBlob(secondTrack)),
      detail(nextSecond, at: secondHeader),
      emptySummary(secondHeader.add(const Duration(seconds: 1))),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(
      job.cursor.isAtSameMomentAs(secondTrack.add(const Duration(seconds: 1))),
      isTrue,
    );
    expect(job.outcome, TypeFetchOutcome.complete);
  });

  test('the final cursor is capped at now', () async {
    final now = DateTime.utc(2026, 6, 22, 14, 10, 30);
    final track = DateTime.utc(2026, 6, 22, 14, 10, 29);
    final strap = _ScriptedStrap([
      summary(start, at: header, raw: _summaryBlob(track)),
      detail(start),
      emptySummary(nextSecond),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => now,
    ).fetch(start, deadline: farDeadline);

    expect(job.cursor.isAtSameMomentAs(now), isTrue);
  });

  test('a failed summary exchange stops the job without a retry', () async {
    final strap = _ScriptedStrap([
      summary(start, outcome: TypeFetchOutcome.refused, raw: Uint8List(0)),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(strap.requests, [(code: 0x05, since: start)]);
    expect(job.failedStep, WorkoutPairStep.summary);
    expect(job.outcome, TypeFetchOutcome.refused);
    expect(job.summaryRaw, isEmpty);
    expect(job.detailRaw, isEmpty);
    expect(job.cursor.isAtSameMomentAs(start), isTrue);
  });

  test(
    'a failed summary exchange drops the pairs buffered before it',
    () async {
      final strap = _ScriptedStrap([
        summary(start, at: header),
        detail(start),
        summary(
          nextSecond,
          outcome: TypeFetchOutcome.badPage,
          raw: Uint8List(0),
        ),
      ]);

      final job = await WorkoutPairFetcher(
        fetchExchange: strap.exchange,
        now: () => farNow,
      ).fetch(start, deadline: farDeadline);

      expect(job.failedStep, WorkoutPairStep.summary);
      expect(job.outcome, TypeFetchOutcome.badPage);
      expect(job.summaryRaw, isEmpty);
      expect(job.detailRaw, isEmpty);
      expect(job.summarySegments, isEmpty);
    },
  );

  test('an unreadable summary is skipped and the job is incomplete', () async {
    final next = minuteAfter;
    final strap = _ScriptedStrap([
      summary(start, at: header, raw: Uint8List.fromList([1, 2, 3])),
      summary(nextSecond, at: next),
      detail(nextSecond),
      emptySummary(next.add(const Duration(seconds: 1))),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(strap.requests.map((r) => (r.code, r.since)), [
      (0x05, start),
      (0x05, nextSecond),
      (0x06, nextSecond),
      (0x05, next.add(const Duration(seconds: 1))),
    ], reason: 'no detail is fetched for the skipped summary');
    expect(job.failed, isFalse);
    expect(job.incomplete, TypeFetchOutcome.badPage);
    expect(job.summaryRaw, summaryBytes);
    expect(job.summarySegments.single.byteOffset, 0);
  });

  test(
    'a failed detail exchange stops before buffered pairs are stored',
    () async {
      final strap = _ScriptedStrap([
        summary(start, at: header),
        detail(start),
        summary(
          nextSecond,
          at: minuteAfter,
          raw: _summaryBlob(DateTime.utc(2026, 6, 22, 14, 17)),
        ),
        detail(
          nextSecond,
          outcome: TypeFetchOutcome.refused,
          raw: Uint8List(0),
        ),
      ]);

      final job = await WorkoutPairFetcher(
        fetchExchange: strap.exchange,
        now: () => farNow,
      ).fetch(start, deadline: farDeadline);

      expect(job.failedStep, WorkoutPairStep.detail);
      expect(job.outcome, TypeFetchOutcome.refused);
      expect(job.summaryRaw, isEmpty);
      expect(job.detailRaw, isEmpty);
      expect(job.summarySegments, isEmpty);
      expect(job.detailSegments, isEmpty);
    },
  );

  test('an empty detail still keeps its summary', () async {
    final strap = _ScriptedStrap([
      summary(start, at: header),
      detail(start, raw: Uint8List(0)),
      emptySummary(nextSecond),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(job.failed, isFalse);
    expect(job.summaryRaw, summaryBytes);
    expect(job.summarySegments, hasLength(1));
    expect(job.detailRaw, isEmpty);
    expect(job.detailSegments, isEmpty);
    expect(job.detailRoundStart, isNull);
  });

  test('detail bytes are kept whatever they hold', () async {
    final oddDetail = Uint8List.fromList([0xff, 0x00, 0x7f]);
    final strap = _ScriptedStrap([
      summary(start, at: header),
      detail(start, at: start, raw: oddDetail),
      emptySummary(nextSecond),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(job.failed, isFalse);
    expect(job.detailRaw, oddDetail);
    expect(job.summaryRaw, summaryBytes);
    expect(job.detailSegments.single.workoutTrackId, isNull);
    expect(
      job.unmatchedDetailPages,
      1,
      reason: 'a detail page stamped with no summary start is counted',
    );
  });

  test(
    'an unmatched detail page is logged and counted once per page',
    () async {
      final otherTrack = DateTime.utc(2026, 6, 22, 14, 40);
      final strap = _ScriptedStrap([
        summary(start, at: header),
        detail(start, at: otherTrack),
        emptySummary(nextSecond),
      ]);
      final logs = <String>[];

      final job = await WorkoutPairFetcher(
        fetchExchange: strap.exchange,
        log: logs.add,
        now: () => farNow,
      ).fetch(start, deadline: farDeadline);

      expect(job.unmatchedDetailPages, 1);
      expect(job.detailSegments.single.workoutTrackId, isNull);
      expect(
        logs.where((line) => line.contains('no single summary')),
        hasLength(1),
      );
      expect(logs.last, contains('1 unmatched detail pages'));
    },
  );

  test('a stub page whose embedded time matches gets no id', () async {
    // A 32-byte stub embeds the summary's start but is stamped with another
    // time, so it owns no workout.
    final stub = Uint8List.fromList([
      ..._detailPage(trackId),
      ...List.filled(16, 0),
    ]);
    expect(stub, hasLength(32));
    final strap = _ScriptedStrap([
      summary(start, at: header),
      detail(start, at: start.add(const Duration(hours: 2)), raw: stub),
      emptySummary(nextSecond),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(job.detailSegments.single.workoutTrackId, isNull);
    expect(job.unmatchedDetailPages, 1);
  });

  test('a stub page stamped with the summary start gets the id', () async {
    final stub = Uint8List.fromList(List.filled(32, 0));
    final strap = _ScriptedStrap([
      summary(start, at: header),
      detail(start, raw: stub),
      emptySummary(nextSecond),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(job.detailSegments.single.workoutTrackId, _seconds(trackId));
    expect(job.unmatchedDetailPages, 0);
  });

  test(
    'two summaries with the stamped start leave the page unmatched',
    () async {
      final twice = Uint8List.fromList([...summaryBytes, ...summaryBytes]);
      final strap = _ScriptedStrap([
        summary(start, at: header, raw: twice),
        detail(start),
        emptySummary(nextSecond),
      ]);

      final job = await WorkoutPairFetcher(
        fetchExchange: strap.exchange,
        now: () => farNow,
      ).fetch(start, deadline: farDeadline);

      expect(job.detailSegments.single.workoutTrackId, isNull);
      expect(job.unmatchedDetailPages, 1);
    },
  );

  test('a page with a repeated header but a new track is stored', () async {
    final newTrack = DateTime.utc(2026, 6, 22, 14, 17);
    final strap = _ScriptedStrap([
      summary(start, at: header),
      detail(start),
      summary(nextSecond, at: header, raw: _summaryBlob(newTrack)),
      detail(nextSecond),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(job.outcome, TypeFetchOutcome.complete);
    expect(job.failed, isFalse);
    expect(job.incomplete, isNull);
    expect(job.summarySegments, hasLength(2));
    expect(strap.requests.map((r) => r.code), [0x05, 0x06, 0x05, 0x06]);
  });

  test('an empty summary page ends the job complete', () async {
    final strap = _ScriptedStrap([emptySummary(start)]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(job.outcome, TypeFetchOutcome.complete);
    expect(job.failed, isFalse);
    expect(job.incomplete, isNull);
    expect(job.summaryRaw, isEmpty);
    expect(job.detailRaw, isEmpty);
    expect(job.cursor.isAtSameMomentAs(start), isTrue);
  });

  test('a summary without a START header stops the job', () async {
    final strap = _ScriptedStrap([
      _Step(0x05, start, (
        raw: summaryBytes,
        expected: 1,
        outcome: TypeFetchOutcome.complete,
        roundStart: null,
        roundSegments: const [],
      )),
    ]);

    final job = await WorkoutPairFetcher(
      fetchExchange: strap.exchange,
      now: () => farNow,
    ).fetch(start, deadline: farDeadline);

    expect(job.failedStep, WorkoutPairStep.summary);
    expect(job.outcome, TypeFetchOutcome.malformed);
    expect(job.summaryRaw, isEmpty);
  });

  test('a passed deadline stops the job as incomplete', () async {
    var clock = start;
    final deadline = start.add(const Duration(minutes: 30));
    final strap = _ScriptedStrap([summary(start, at: header)]);
    final job = await WorkoutPairFetcher(
      fetchExchange: (code, since, {required Duration timeLeft}) {
        clock = deadline.add(const Duration(minutes: 1));
        return strap.exchange(code, since, timeLeft: timeLeft);
      },
      now: () => clock,
    ).fetch(start, deadline: deadline);

    expect(strap.requests.map((r) => r.code), [0x05]);
    expect(job.failed, isFalse);
    expect(job.incomplete, TypeFetchOutcome.timedOut);
    expect(job.summaryRaw, isEmpty);
    expect(job.detailRaw, isEmpty);
    expect(job.cursor.isAtSameMomentAs(start), isTrue);
  });

  group('exact-second STARTs', () {
    final a = DateTime.utc(2026, 6, 22, 2, 20, 16);
    final b = DateTime.utc(2026, 6, 22, 5);
    final now = DateTime.utc(2026, 6, 22, 9);

    test('a mark past a workout does not refetch it', () async {
      final strap = _CursorStrap(workouts: [_Workout(a), _Workout(b)]);

      final job = await WorkoutPairFetcher(
        fetchExchange: strap.exchange,
        now: () => now,
      ).fetch(a.add(const Duration(seconds: 1)), deadline: farDeadline);

      expect(strap.requests, [
        (code: 0x05, since: a.add(const Duration(seconds: 1))),
        (code: 0x06, since: a.add(const Duration(seconds: 1))),
        (code: 0x05, since: b.add(const Duration(seconds: 1))),
      ]);
      expect(job.summaryRaw, _summaryBlob(b));
      expect(
        job.cursor.isAtSameMomentAs(b.add(const Duration(seconds: 1))),
        isTrue,
      );
    });

    test('a start before both workouts stores each exactly once', () async {
      final strap = _CursorStrap(workouts: [_Workout(a), _Workout(b)]);

      final job = await WorkoutPairFetcher(
        fetchExchange: strap.exchange,
        now: () => now,
      ).fetch(DateTime.utc(2026, 6, 22, 2), deadline: farDeadline);

      expect(
        strap.requests.map((r) => (r.code, r.since)),
        [
          (0x05, DateTime.utc(2026, 6, 22, 2)),
          (0x06, DateTime.utc(2026, 6, 22, 2)),
          (0x05, a.add(const Duration(seconds: 1))),
          (0x06, a.add(const Duration(seconds: 1))),
          (0x05, b.add(const Duration(seconds: 1))),
        ],
        reason: 'each workout is asked for once, never the 100-page cap',
      );
      expect(job.summarySegments.map((s) => s.byteOffset), [
        0,
        _summaryBlob(a).length,
      ]);
      expect(
        job.summaryRaw.length,
        _summaryBlob(a).length + _summaryBlob(b).length,
      );
      expect(
        job.detailSegments.map((s) => s.workoutTrackId),
        [_seconds(a), _seconds(b)],
        reason: 'each page carries its own track start, never a position',
      );
    });

    test('a strap returning the same page ends after one pair', () async {
      final strap = _CursorStrap(workouts: [_Workout(a)], repeat: true);

      final job = await WorkoutPairFetcher(
        fetchExchange: strap.exchange,
        now: () => now,
      ).fetch(DateTime.utc(2026, 6, 22, 2), deadline: farDeadline);

      expect(strap.requests.where((r) => r.code == 0x05), hasLength(2));
      expect(strap.requests.where((r) => r.code == 0x06), hasLength(1));
      expect(job.summaryRaw, _summaryBlob(a));
      expect(job.summarySegments, hasLength(1));
      expect(job.detailSegments.single.workoutTrackId, _seconds(a));
      expect(job.outcome, TypeFetchOutcome.complete);
      expect(job.failed, isFalse);
    });
  });
}

Uint8List _summaryBlob(
  DateTime trackId, {
  int sport = 92,
  int duration = 1800,
}) {
  final meta = <int>[
    0x08,
    ..._varint(trackId.millisecondsSinceEpoch ~/ 1000),
    0x18,
    sport,
  ];
  final exercise = <int>[0x08, ..._varint(duration)];
  return Uint8List.fromList([
    0x00,
    0x80,
    0x0a,
    0x03,
    0x32,
    0x2e,
    0x31,
    0x12,
    meta.length,
    ...meta,
    0x3a,
    exercise.length,
    ...exercise,
  ]);
}

int _seconds(DateTime at) => at.millisecondsSinceEpoch ~/ 1000;

Uint8List _detailPage(DateTime timestamp) {
  final millis = timestamp.millisecondsSinceEpoch;
  return Uint8List.fromList([
    0x01,
    0x0c,
    0x70,
    0x73,
    0x6d,
    0x68,
    for (var index = 0; index < 6; index++) (millis >> (8 * index)) & 0xff,
    0x00,
    0x00,
    0x08,
    0x03,
  ]);
}

List<int> _varint(int value) {
  final out = <int>[];
  var remaining = value;
  while (remaining >= 0x80) {
    out.add((remaining & 0x7f) | 0x80);
    remaining >>= 7;
  }
  out.add(remaining);
  return out;
}
