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
  /// skipped, or the round cap was reached. Null when every page was stored.
  final TypeFetchOutcome? incomplete;

  /// Cursor for both types after the job: the largest track id plus one
  /// second, capped at now. The start cursor when nothing readable arrived.
  final DateTime cursor;

  bool get failed => failedStep != null;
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
  WorkoutPairFetcher({
    required Future<TypeFetchResult> Function(int code, DateTime since)
    fetchExchange,
    this.log,
    DateTime Function()? now,
  }) : _fetchExchange = fetchExchange,
       _now = now ?? DateTime.now;

  static const int summaryCode = 0x05;
  static const int detailCode = 0x06;

  /// Workout pages advance one second, the same paging rule the fetch engine
  /// applies to a workout layout.
  static final Duration _nextStep = cursorAdvanceFor(
    RecordLayout.workoutSummary,
  );

  final Future<TypeFetchResult> Function(int code, DateTime since)
  _fetchExchange;
  final void Function(String)? log;
  final DateTime Function() _now;

  Future<WorkoutPairFetchResult> fetch(DateTime since) async {
    final now = _now();
    final maxPages = strapRecordType(summaryCode)?.maxRounds ?? 100;
    final summaryRaw = BytesBuilder();
    final detailRaw = BytesBuilder();
    final summarySegments = <SyncPageAnchor>[];
    final detailSegments = <SyncPageAnchor>[];
    DateTime? summaryRoundStart;
    DateTime? detailRoundStart;
    DateTime? latestStart;
    TypeFetchOutcome? incomplete;
    var cursor = since;
    var pages = 0;
    var finished = false;

    while (pages < maxPages) {
      pages++;
      final request = _wireCursor(cursor);
      final summary = await _fetchExchange(summaryCode, request);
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
        finished = true;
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
          finished = true;
          break;
        }
        cursor = _wireCursor(header.add(_nextStep));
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
          finished = true;
          break;
        }
        cursor = _wireCursor(header.add(_nextStep));
        continue;
      }

      final detail = await _fetchExchange(detailCode, request);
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
      summarySegments.add(
        SyncPageAnchor(byteOffset: summaryRaw.length, roundStart: header),
      );
      summaryRaw.add(summary.raw);
      if (detail.raw.isNotEmpty) {
        final detailHeader = detail.roundStart ?? header;
        detailRoundStart ??= detailHeader;
        detailSegments.add(
          SyncPageAnchor(
            byteOffset: detailRaw.length,
            roundStart: detailHeader,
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
        finished = true;
        break;
      }
      cursor = _wireCursor(header.add(_nextStep));
    }

    if (!finished) {
      log?.call('  workout job reached $maxPages summary pages');
      incomplete ??= TypeFetchOutcome.pageBudget;
    }
    final next = _cursorAfter(since, latestStart, now);
    log?.call(
      '  workout job: ${summarySegments.length} pairs, '
      'cursor ${next.toIso8601String()}',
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
      cursor: next,
    );
  }

  /// Whether the next page is still worth requesting: before now, and past
  /// the page just served. A strap that keeps returning a stale page ends the
  /// job instead of spending the page cap on it.
  static bool _advance(DateTime header, DateTime request, DateTime now) {
    final next = _wireCursor(header.add(_nextStep));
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

  /// The START wire format has no seconds until ticket 123, so a cursor with
  /// seconds would go out at second 0 of the same minute and the strap would
  /// answer with the page before it. Round such a cursor up to the next whole
  /// minute; workouts last minutes, so none can start in the skipped seconds.
  /// Ticket 123 removes this.
  static DateTime _wireCursor(DateTime at) {
    final utc = at.toUtc();
    if (utc.second == 0 && utc.millisecond == 0 && utc.microsecond == 0) {
      return utc;
    }
    // Zone offsets are whole minutes, so a UTC minute is a wire minute.
    return DateTime.utc(
      utc.year,
      utc.month,
      utc.day,
      utc.hour,
      utc.minute,
    ).add(const Duration(minutes: 1));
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
  ) {
    if (latestStart == null) return since;
    final next = latestStart.add(_nextStep);
    return next.isAfter(now) ? now : next;
  }
}
