import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/sleep_score.dart';
import 'package:heliolytics/app/data/models/sleep_times.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/sleep_score/controllers/sleep_score_controller.dart';

import '../sleep_plan/sleep_plan_test_support.dart';

/// The night the rated and no-score frames draw.
const String scoreDay = '2026-11-30';

/// The night the detail frame draws.
const String detailDay = '2026-12-03';

const SleepScoreAwakeThresholds _awake = SleepScoreAwakeThresholds(
  helpingMaxMin: 20,
  onTrackMaxMin: 30,
  holdingBackMaxMin: 45,
);

const SleepScoreThresholds _thresholds = SleepScoreThresholds(
  onTrackPct: 90,
  holdingBackPct: 75,
  awake: _awake,
);

/// One What shaped the score frame's served data.
class SleepScoreFixture {
  SleepScoreFixture._({
    required this.dayKey,
    this.score,
    this.day,
    this.note,
    this.pending = false,
    this.fail = false,
    this.detail = false,
    this.times,
  });

  /// OpenPencil's rated frame: Good, helping asleep, on-track staying asleep.
  factory SleepScoreFixture.rated() => SleepScoreFixture._(
    dayKey: scoreDay,
    score: const SleepScore(
      dayKey: scoreDay,
      score: 86,
      band: ReadinessBand.good,
      factors: [
        SleepScoreFactor(
          key: 'asleep',
          label: 'Time asleep',
          value: 466,
          unit: 'min',
          need: 450,
          rating: SleepFactorRating.helping,
        ),
        SleepScoreFactor(
          key: 'awakeAfterOnset',
          label: 'Staying asleep',
          value: 25,
          unit: 'min',
          rating: SleepFactorRating.onTrack,
        ),
      ],
      thresholds: _thresholds,
    ),
    note: 'all night, all right',
  );

  /// OpenPencil's detail frame: staying asleep opened, forty awake minutes.
  factory SleepScoreFixture.detail() => SleepScoreFixture._(
    dayKey: detailDay,
    score: const SleepScore(
      dayKey: detailDay,
      score: 74,
      band: ReadinessBand.fair,
      factors: [
        SleepScoreFactor(
          key: 'asleep',
          label: 'Time asleep',
          value: 420,
          unit: 'min',
          need: 450,
          rating: SleepFactorRating.holdingBackALittle,
        ),
        SleepScoreFactor(
          key: 'awakeAfterOnset',
          label: 'Staying asleep',
          value: 40,
          unit: 'min',
          rating: SleepFactorRating.holdingBackALittle,
        ),
      ],
      thresholds: _thresholds,
    ),
    day: detailNight(),
    detail: true,
    note: 'fewer wakes, higher score',
  );

  factory SleepScoreFixture.loading() =>
      SleepScoreFixture._(dayKey: scoreDay, pending: true);

  factory SleepScoreFixture.failed() =>
      SleepScoreFixture._(dayKey: scoreDay, fail: true);

  factory SleepScoreFixture.noScore() => SleepScoreFixture._(
    dayKey: scoreDay,
    score: const SleepScore(
      dayKey: scoreDay,
      score: null,
      factors: [
        SleepScoreFactor(key: 'asleep', label: 'Time asleep'),
        SleepScoreFactor(key: 'awakeAfterOnset', label: 'Staying asleep'),
      ],
    ),
    note: 'wear it tonight',
  );

  /// A trimmed night: the score is null but both factors carry their served
  /// value and rating.
  factory SleepScoreFixture.trimmed() => SleepScoreFixture._(
    dayKey: scoreDay,
    score: const SleepScore(
      dayKey: scoreDay,
      score: null,
      factors: [
        SleepScoreFactor(
          key: 'asleep',
          label: 'Time asleep',
          value: 466,
          unit: 'min',
          need: 450,
          rating: SleepFactorRating.helping,
        ),
        SleepScoreFactor(
          key: 'awakeAfterOnset',
          label: 'Staying asleep',
          value: 40,
          unit: 'min',
          rating: SleepFactorRating.holdingBackALittle,
        ),
      ],
    ),
    note: 'wear it tonight',
  );

  /// A night whose trimmed times the server serves unscored.
  factory SleepScoreFixture.editedNight() => SleepScoreFixture._(
    dayKey: scoreDay,
    score: const SleepScore(
      dayKey: scoreDay,
      score: null,
      factors: [
        SleepScoreFactor(
          key: 'asleep',
          label: 'Time asleep',
          value: 466,
          unit: 'min',
          need: 450,
          rating: SleepFactorRating.helping,
        ),
        SleepScoreFactor(
          key: 'awakeAfterOnset',
          label: 'Staying asleep',
          value: 40,
          unit: 'min',
          rating: SleepFactorRating.holdingBackALittle,
        ),
      ],
    ),
    day: detailNight(),
    times: SleepTimes(
      id: 'slp_057',
      dayKey: scoreDay,
      start: DateTime.utc(2026, 12, 2, 18, 40),
      end: DateTime.utc(2026, 12, 3, 1, 50),
      originalStart: DateTime.utc(2026, 12, 2, 18, 30),
      originalEnd: DateTime.utc(2026, 12, 3, 1, 50),
      edited: true,
    ),
    note: 'wear it tonight',
  );

  final String dayKey;
  final SleepScore? score;
  final SleepDay? day;
  final String? note;
  final bool pending;
  final bool fail;
  final bool detail;

  /// What `GET /api/sleep/{id}` answers for the night's main session.
  final SleepTimes? times;

  final MockSleepService sleep = MockSleepService();
  final MockNotesService notes = MockNotesService();

  SleepScoreController put() {
    if (pending) {
      when(
        () => sleep.fetchScore(any()),
      ).thenAnswer((_) => Completer<SleepScore>().future);
    } else if (fail) {
      when(() => sleep.fetchScore(any())).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep/2026-11-30/score',
          statusCode: 500,
          code: 'server_error',
          message: 'Nope',
        ),
      );
    } else {
      when(() => sleep.fetchScore(any())).thenAnswer((_) async => score!);
    }
    final night = day;
    when(
      () => sleep.fetchDay(any()),
    ).thenAnswer((_) async => night ?? (throw StateError('no day')));
    final session = times;
    if (session != null) {
      when(() => sleep.fetchTimes(any())).thenAnswer((_) async => session);
    }
    when(() => notes.fetchDay(any())).thenAnswer((_) async => _notes());
    when(() => sleep.changes).thenAnswer((_) => const Stream<String>.empty());
    final controller = SleepScoreController(
      dayKey: dayKey,
      sleep: sleep,
      notes: notes,
    );
    Get.put(controller);
    if (detail) {
      ever<LoadStatus>(controller.status, (status) {
        if (status == LoadStatus.ready) {
          controller.openDetail('awakeAfterOnset');
        }
      });
    }
    return controller;
  }

  DayNotes _notes() => DayNotes(
    dayKey: dayKey,
    notes: note == null
        ? const {}
        : {
            SleepScoreController.ratedNoteSlot: note!,
            SleepScoreController.detailNoteSlot: note!,
            SleepScoreController.noScoreNoteSlot: note!,
          },
  );
}

/// OpenPencil's detail night: four wakes at 00:48, 02:48, 04:49 and 06:50, and the
/// stage widths its strip draws. The non-awake starts are filler; only the
/// awake starts feed the axis.
SleepDay detailNight() {
  SleepStagePoint stage(DateTime start, int minutes, SleepStageKind kind) =>
      SleepStagePoint(
        start: start,
        end: start.add(Duration(minutes: minutes)),
        type: switch (kind) {
          SleepStageKind.light => 4,
          SleepStageKind.deep => 5,
          SleepStageKind.awake => 7,
          SleepStageKind.rem => 8,
          SleepStageKind.unknown => 0,
        },
      );

  var cursor = DateTime.utc(2026, 12, 2, 18, 30);
  final stages = <SleepStagePoint>[];
  void add(int minutes, SleepStageKind kind) {
    stages.add(stage(cursor, minutes, kind));
    cursor = cursor.add(Duration(minutes: minutes));
  }

  DateTime wake(int hour, int minute, int day) =>
      DateTime.utc(2026, 12, day, hour, minute);

  add(60, SleepStageKind.light);
  add(48, SleepStageKind.deep);
  stages.add(stage(wake(19, 18, 2), 7, SleepStageKind.awake));
  add(37, SleepStageKind.rem);
  add(73, SleepStageKind.light);
  stages.add(stage(wake(21, 18, 2), 10, SleepStageKind.awake));
  add(25, SleepStageKind.deep);
  add(48, SleepStageKind.rem);
  stages.add(stage(wake(23, 19, 2), 15, SleepStageKind.awake));
  add(60, SleepStageKind.light);
  stages.add(stage(wake(1, 20, 3), 12, SleepStageKind.awake));
  add(37, SleepStageKind.rem);

  return SleepDay(
    dayKey: detailDay,
    main: SleepSession(
      id: 'slp_057',
      startedAt: DateTime.utc(2026, 12, 2, 18, 30),
      endedAt: DateTime.utc(2026, 12, 3, 1, 50),
      score: 74,
      totalMins: 450,
      deepMins: 90,
      remMins: 100,
      lightMins: 260,
      wakeMins: 44,
      stagesTruncated: false,
      wakes: 4,
      stages: stages,
    ),
  );
}
