import 'dart:typed_data';

import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/strap/fetch/record_types.dart';
import 'package:heliolytics/app/data/services/strap/fetch/sync_page_anchor.dart';
import 'package:heliolytics/app/data/services/strap/fetch/workout_parser.dart';

/// Which exchange of a workout pair stopped. A summary failure ends the job
/// before any pair is buffered; a detail failure drops the pairs buffered in
/// this run.
enum WorkoutPairStep { summary, detail }

/// What one run of the workout job fetched, and where its cursor stands.
///
/// Both 0x05 (summary) and 0x06 (detail) share [cursor]: they are requested in
/// lockstep, so a single cursor covers both.
class WorkoutPairFetchResult {
  const WorkoutPairFetchResult({
    required this.summaryRaw,
    required this.detailRaw,
    required this.summarySegments,
    required this.detailSegments,
    required this.summaryRoundStart,
    required this.detailRoundStart,
    required this.outcome,
    required this.cursor,
    this.failedStep,
    this.incomplete,
    this.unmatchedDetailPages = 0,
  });

  /// Accepted summary pages, in fetch order.
  final Uint8List summaryRaw;

  /// Accepted detail pages, in fetch order. A pair whose detail page was
  /// empty contributes no bytes.
  final Uint8List detailRaw;

  final List<SyncPageAnchor> summarySegments;
  final List<SyncPageAnchor> detailSegments;
  final DateTime? summaryRoundStart;
  final DateTime? detailRoundStart;

  /// [TypeFetchOutcome.complete] unless an exchange stopped the job.
  final TypeFetchOutcome outcome;

  /// The step that stopped the job, or null when it finished.
  final WorkoutPairStep? failedStep;

  /// Why a finished job is not complete: an unreadable summary page was
  /// skipped, or the sync deadline passed. Null when every page was stored.
  final TypeFetchOutcome? incomplete;

  /// Detail pages kept raw because no single summary matched their track
  /// start. They are stored without a track id, so the sync trace reports
  /// the count.
  final int unmatchedDetailPages;

  /// Cursor for both types after the job: the largest track id plus one
  /// second, capped at now. The start cursor when nothing readable arrived.
  final DateTime cursor;

  bool get failed => failedStep != null;

  /// Both exchanges of every page finished and no page was skipped. Only a
  /// complete pair may carry the shared transfer mark.
  bool get pairComplete => !failed && incomplete == null;
}

/// Fetches workouts as one summary (0x05) then one detail (0x06) at the same
/// cursor. The next cursor is the summary page's START header time plus one
/// second; the job's final cursor is the largest track id plus one second.
///
/// A failed summary exchange stops the job. A summary page that cannot be read
/// is skipped and the job is incomplete. A failed detail exchange stops the
/// job before anything buffered in this run is handed back. An empty detail
/// page keeps its summary. A page whose workouts were already requested or
/// accepted is not stored again.
///
/// This path retries no page and is not checked for cycling: both rules belong
/// to a single workout exchange, not to a paged stream.
class WorkoutPairFetcher {
  /// The anchor of a one-page exchange at [offset]: the engine's START facts
  /// when the exchange carries them, else the header alone.
  static SyncPageAnchor _anchor(
    TypeFetchResult page,
    int offset,
    DateTime header, {
    int? workoutTrackId,
  }) {
    final base = page.roundSegments.isEmpty
        ? SyncPageAnchor(byteOffset: offset, roundStart: header)
        : page.roundSegments.first.withByteOffset(offset);
    return workoutTrackId == null
        ? base
        : base.withWorkoutTrackId(workoutTrackId);
  }

  /// The id to attach to a detail page: the epoch second of the one summary
  /// whose start equals the page's START header time. The strap stamps the
  /// header with the workout's start; the bytes inside the page are not read,
  /// because a short stub page can embed a time that owns no workout. No
  /// match, or more than one, leaves the page without an id. Never guessed by
  /// position.
  static int? _trackIdFor(
    DateTime? detailRoundStart,
    List<WorkoutSummary> summaries,
  ) {
    if (detailRoundStart == null) return null;
    final start = detailRoundStart.millisecondsSinceEpoch ~/ 1000;
    final matches = summaries.where(
      (workout) => workout.start.millisecondsSinceEpoch ~/ 1000 == start,
    );
    return matches.length == 1 ? start : null;
  }

  WorkoutPairFetcher({
    required Future<TypeFetchResult> Function(
      int code,
      DateTime since, {
      required Duration timeLeft,
    })
    fetchExchange,
    this.log,
    DateTime Function()? now,
  }) : _fetchExchange = fetchExchange,
       _now = now ?? DateTime.now;

  static const int summaryCode = 0x05;
  static const int detailCode = 0x06;

  /// Workout pages advance one second (ticket 123 table for 0x05).
  static final Duration _nextStep = nextStartAdvance(summaryCode);

  final Future<TypeFetchResult> Function(
    int code,
    DateTime since, {
    required Duration timeLeft,
  })
  _fetchExchange;
  final void Function(String)? log;
  final DateTime Function() _now;

  /// [onCursor] receives the cursor of each pair as it is requested.
  /// [markFloor] is the higher stored mark, repaired for the future: the
  /// result never goes below it and never past now, so a forward-only server
  /// mark converges after a mismatch.
  Future<WorkoutPairFetchResult> fetch(
    DateTime since, {
    required DateTime deadline,
    void Function(DateTime cursor)? onCursor,
    DateTime? markFloor,
  }) async {
    final now = _now();
    final summaryRaw = BytesBuilder();
    final detailRaw = BytesBuilder();
    final summarySegments = <SyncPageAnchor>[];
    final detailSegments = <SyncPageAnchor>[];
    DateTime? summaryRoundStart;
    DateTime? detailRoundStart;
    DateTime? latestStart;
    TypeFetchOutcome? incomplete;
    var unmatched = 0;
    var cursor = since;

    while (true) {
      if (!_now().isBefore(deadline)) {
        log?.call('  workout job stopped at the sync time limit');
        incomplete ??= TypeFetchOutcome.timedOut;
        break;
      }
      final request = cursor;
      onCursor?.call(request);
      final summary = await _fetchExchange(
        summaryCode,
        request,
        timeLeft: deadline.difference(_now()),
      );
      if (summary.outcome == TypeFetchOutcome.disconnected) {
        return _failed(WorkoutPairStep.summary, summary.outcome, since);
      }
      if (summary.outcome != TypeFetchOutcome.complete) {
        log?.call(
          '  workout summary failed: ${summary.outcome.name}, '
          '${summaryRaw.length} stored bytes dropped',
        );
        return _failed(WorkoutPairStep.summary, summary.outcome, since);
      }
      if (summary.raw.isEmpty) {
        break;
      }
      final header = summary.roundStart;
      if (header == null) {
        log?.call('  workout summary has no START header');
        return _failed(
          WorkoutPairStep.summary,
          TypeFetchOutcome.malformed,
          since,
        );
      }

      final parsed = WorkoutParser.parseStream(summary.raw);
      if (parsed.isEmpty) {
        // The page cannot be paired with a track id, so it is skipped. The
        // START header still moves the cursor and the job is incomplete.
        log?.call(
          '  workout summary at ${header.toIso8601String()} unreadable, '
          'skipped',
        );
        incomplete ??= TypeFetchOutcome.badPage;
        if (!_advance(header, request, now)) {
          break;
        }
        cursor = header.add(_nextStep);
        continue;
      }
      if (_isRepeat(parsed, since, latestStart)) {
        // The strap answered with a workout already requested or accepted.
        // Nothing is fetched or stored and the cursor still moves on.
        log?.call(
          '  workout summary at ${header.toIso8601String()} repeated, '
          'skipped',
        );
        if (!_advance(header, request, now)) {
          break;
        }
        cursor = header.add(_nextStep);
        continue;
      }

      if (!_now().isBefore(deadline)) {
        log?.call('  workout job stopped at the sync time limit');
        incomplete ??= TypeFetchOutcome.timedOut;
        break;
      }
      final detail = await _fetchExchange(
        detailCode,
        request,
        timeLeft: deadline.difference(_now()),
      );
      if (detail.outcome == TypeFetchOutcome.disconnected) {
        return _failed(WorkoutPairStep.detail, detail.outcome, since);
      }
      if (detail.outcome != TypeFetchOutcome.complete) {
        log?.call(
          '  workout detail failed: ${detail.outcome.name}, '
          '${summaryRaw.length} stored bytes dropped',
        );
        return _failed(WorkoutPairStep.detail, detail.outcome, since);
      }

      // The pair is complete: only now are both pages buffered.
      summaryRoundStart ??= header;
      summarySegments.add(_anchor(summary, summaryRaw.length, header));
      summaryRaw.add(summary.raw);
      if (detail.raw.isNotEmpty) {
        final detailHeader = detail.roundStart ?? header;
        detailRoundStart ??= detailHeader;
        // The id is the summary whose start equals the detail page's START
        // header; an unmatched page stays raw and without an id.
        final trackId = _trackIdFor(detail.roundStart, parsed);
        if (trackId == null) {
          unmatched++;
          log?.call(
            '  workout detail at ${detailHeader.toIso8601String()} matches '
            'no single summary, kept without a track id',
          );
        }
        detailSegments.add(
          _anchor(
            detail,
            detailRaw.length,
            detailHeader,
            workoutTrackId: trackId,
          ),
        );
        detailRaw.add(detail.raw);
      }
      for (final workout in parsed) {
        if (latestStart == null || workout.start.isAfter(latestStart)) {
          latestStart = workout.start;
        }
      }

      if (!_advance(header, request, now)) {
        break;
      }
      cursor = header.add(_nextStep);
    }

    final next = _cursorAfter(since, latestStart, now, markFloor);
    log?.call(
      '  workout job: ${summarySegments.length} pairs, '
      '$unmatched unmatched detail pages, cursor ${next.toIso8601String()}',
    );
    return WorkoutPairFetchResult(
      summaryRaw: summaryRaw.toBytes(),
      detailRaw: detailRaw.toBytes(),
      summarySegments: List.unmodifiable(summarySegments),
      detailSegments: List.unmodifiable(detailSegments),
      summaryRoundStart: summaryRoundStart,
      detailRoundStart: detailRoundStart,
      outcome: TypeFetchOutcome.complete,
      incomplete: incomplete,
      unmatchedDetailPages: unmatched,
      cursor: next,
    );
  }

  /// Whether the next page is still worth requesting: before now, and past
  /// the page just served. A strap that keeps returning a stale page ends the
  /// job instead of spending the page cap on it.
  static bool _advance(DateTime header, DateTime request, DateTime now) {
    final next = header.add(_nextStep);
    return next.isBefore(now) && next.isAfter(request);
  }

  /// True when every workout on the page is at or before the later of the
  /// job's start and the latest track id accepted in this run. Such a page was
  /// already handled, so it must not be stored twice.
  static bool _isRepeat(
    List<WorkoutSummary> parsed,
    DateTime since,
    DateTime? latestStart,
  ) {
    final floor = latestStart != null && latestStart.isAfter(since)
        ? latestStart
        : since;
    return parsed.every((workout) => !workout.start.isAfter(floor));
  }

  /// Nothing buffered in this run is handed back after a failed exchange.
  WorkoutPairFetchResult _failed(
    WorkoutPairStep step,
    TypeFetchOutcome outcome,
    DateTime since,
  ) => WorkoutPairFetchResult(
    summaryRaw: Uint8List(0),
    detailRaw: Uint8List(0),
    summarySegments: const [],
    detailSegments: const [],
    summaryRoundStart: null,
    detailRoundStart: null,
    outcome: outcome,
    failedStep: step,
    cursor: since,
  );

  static DateTime _cursorAfter(
    DateTime since,
    DateTime? latestStart,
    DateTime now,
    DateTime? markFloor,
  ) {
    var next = since;
    if (latestStart != null) {
      final computed = latestStart.add(_nextStep);
      if (computed.isAfter(next)) next = computed;
    }
    if (markFloor != null && markFloor.isAfter(next)) next = markFloor;
    return next.isAfter(now) ? now : next;
  }
}
