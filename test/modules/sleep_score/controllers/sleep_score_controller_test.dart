import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/sleep_score.dart';
import 'package:heliolytics/data/models/sleep_times.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/modules/sleep_score/controllers/sleep_score_controller.dart';

const String _dayKey = '2026-11-30';

class _MockSleepService extends Mock implements SleepService {}

class _MockNotesService extends Mock implements NotesService {}

SleepScore _score({int? score = 86}) => SleepScore(
  dayKey: _dayKey,
  score: score,
  band: score == null ? null : ReadinessBand.good,
  factors: score == null
      ? const []
      : const [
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
  thresholds: const SleepScoreThresholds(
    onTrackPct: 90,
    holdingBackPct: 75,
    awake: SleepScoreAwakeThresholds(
      helpingMaxMin: 20,
      onTrackMaxMin: 30,
      holdingBackMaxMin: 45,
    ),
  ),
);

SleepDay _day({int? wakes = 4}) => SleepDay(
  dayKey: _dayKey,
  main: SleepSession(
    id: 'slp_01J',
    startedAt: DateTime.utc(2026, 11, 30, 18),
    endedAt: DateTime.utc(2026, 12, 1, 2),
    score: 86,
    totalMins: 470,
    deepMins: 90,
    remMins: 100,
    lightMins: 240,
    wakeMins: 40,
    stagesTruncated: false,
    wakes: wakes,
    stages: [
      SleepStagePoint(
        start: DateTime.utc(2026, 11, 30, 19, 18),
        end: DateTime.utc(2026, 11, 30, 19, 20),
        type: 7,
      ),
      SleepStagePoint(
        start: DateTime.utc(2026, 11, 30, 21, 18),
        end: DateTime.utc(2026, 11, 30, 21, 20),
        type: 7,
      ),
      SleepStagePoint(
        start: DateTime.utc(2026, 11, 30, 23, 19),
        end: DateTime.utc(2026, 11, 30, 23, 20),
        type: 7,
      ),
      SleepStagePoint(
        start: DateTime.utc(2026, 12, 1, 1, 20),
        end: DateTime.utc(2026, 12, 1, 1, 22),
        type: 7,
      ),
    ],
  ),
);

DayNotes _notes() => const DayNotes(
  dayKey: _dayKey,
  notes: {SleepScoreController.noteSlot: 'all night, all right'},
);

void main() {
  late _MockSleepService sleep;
  late _MockNotesService notes;

  setUp(() {
    sleep = _MockSleepService();
    notes = _MockNotesService();
    when(() => sleep.fetchDay(_dayKey)).thenAnswer((_) async => _day());
    when(() => notes.fetchDay(_dayKey)).thenAnswer((_) async => _notes());
    when(() => sleep.changes).thenAnswer((_) => const Stream<String>.empty());
  });

  tearDown(Get.reset);

  SleepScoreController newController() =>
      SleepScoreController(dayKey: _dayKey, sleep: sleep, notes: notes);

  Future<SleepScoreController> loaded({int? score = 86}) async {
    when(
      () => sleep.fetchScore(_dayKey),
    ).thenAnswer((_) async => _score(score: score));
    final controller = newController();
    await controller.load();
    return controller;
  }

  test('starts loading', () {
    expect(newController().pageState, SleepScorePageState.loading);
  });

  test('a night with a score reads as rated', () async {
    final controller = await loaded();

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.pageState, SleepScorePageState.rated);
    expect(controller.band, ReadinessBand.good);
    expect(controller.factors, hasLength(2));
    expect(controller.factor('asleep')!.value, 466);
    expect(controller.factor('asleep')!.need, 450);
    expect(controller.awakeThresholds!.holdingBackMaxMin, 45);
    expect(controller.note, 'all night, all right');
    expect(controller.wakeTimes, hasLength(4));
    expect(controller.wakeTimes.first, DateTime.utc(2026, 11, 30, 19, 18));
    expect(controller.wakeCount, 4);
  });

  test('a night the device did not score reads as noScore', () async {
    final controller = await loaded(score: null);

    expect(controller.pageState, SleepScorePageState.noScore);
    expect(controller.band, isNull);
  });

  test('a trimmed night without a score reads as editedNoScore', () async {
    when(
      () => sleep.fetchTimes('slp_01J'),
    ).thenAnswer((_) async => const SleepTimes(id: 'slp_01J', edited: true));
    final controller = await loaded(score: null);

    expect(controller.pageState, SleepScorePageState.editedNoScore);
  });

  test('an unedited scoreless night stays noScore', () async {
    when(
      () => sleep.fetchTimes('slp_01J'),
    ).thenAnswer((_) async => const SleepTimes(id: 'slp_01J'));
    final controller = await loaded(score: null);

    expect(controller.pageState, SleepScorePageState.noScore);
  });

  test('a factor opens the detail state', () async {
    final controller = await loaded();

    expect(controller.openDetail('awakeAfterOnset'), isTrue);

    expect(controller.pageState, SleepScorePageState.detail);
    expect(controller.detailFactor!.value, 40);

    controller.closeDetail();
    expect(controller.pageState, SleepScorePageState.rated);
  });

  test('a factor the night does not have opens nothing', () async {
    final controller = await loaded();

    expect(controller.openDetail('unknown'), isFalse);
    expect(controller.pageState, SleepScorePageState.rated);
  });

  test('the load waits for the score and then reads the day', () async {
    final read = Completer<SleepScore>();
    when(() => sleep.fetchScore(_dayKey)).thenAnswer((_) => read.future);
    final controller = newController();

    final loading = controller.load();
    expect(controller.pageState, SleepScorePageState.loading);

    read.complete(_score());
    await loading;

    expect(controller.pageState, SleepScorePageState.rated);
  });

  test('a failed score read is the failed state', () async {
    when(() => sleep.fetchScore(_dayKey)).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/sleep'),
    );
    final controller = newController();

    await controller.load();

    expect(controller.pageState, SleepScorePageState.failed);
    expect(controller.status.value, LoadStatus.failed);
  });

  test('a failed day read leaves the wake times out', () async {
    when(() => sleep.fetchScore(_dayKey)).thenAnswer((_) async => _score());
    when(() => sleep.fetchDay(_dayKey)).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/sleep'),
    );
    final controller = newController();

    await controller.load();

    expect(controller.pageState, SleepScorePageState.rated);
    expect(controller.wakeTimes, isEmpty);
    expect(controller.wakeCount, isNull);
  });

  test(
    'a scoreless night is told apart from no night and a failed look-up',
    () async {
      when(
        () => sleep.fetchTimes('slp_01J'),
      ).thenAnswer((_) async => const SleepTimes(id: 'slp_01J'));
      final known = await loaded(score: null);
      expect((known.nightKnown, known.nightAbsent), (true, false));

      for (final answer in [null, const SleepDay(dayKey: _dayKey)]) {
        when(() => sleep.fetchDay(_dayKey)).thenAnswer((_) async => answer);
        final absent = await loaded(score: null);
        expect((absent.nightKnown, absent.nightAbsent), (false, true));
      }

      when(() => sleep.fetchDay(_dayKey)).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep',
        ),
      );
      final failed = await loaded(score: null);
      expect(failed.pageState, SleepScorePageState.noScore);
      expect((failed.nightKnown, failed.nightAbsent), (false, false));
      expect(failed.dayStatus.value, LoadStatus.failed);
    },
  );

  test('the wake count is the served one, never the drawn stages', () async {
    when(
      () => sleep.fetchDay(_dayKey),
    ).thenAnswer((_) async => _day(wakes: null));
    final controller = await loaded();

    expect(controller.wakeTimes, hasLength(4));
    expect(controller.wakeCount, isNull);
  });

  test('a failed notes read leaves the note out', () async {
    when(() => sleep.fetchScore(_dayKey)).thenAnswer((_) async => _score());
    when(() => notes.fetchDay(_dayKey)).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/notes'),
    );
    final controller = newController();

    await controller.load();

    expect(controller.pageState, SleepScorePageState.rated);
    expect(controller.note, isNull);
  });

  group('the change stream', () {
    test('reloads the score for its own day', () async {
      final feed = StreamController<String>.broadcast();
      addTearDown(feed.close);
      when(() => sleep.changes).thenAnswer((_) => feed.stream);
      var scores = 0;
      when(
        () => sleep.fetchScore(_dayKey),
      ).thenAnswer((_) async => _score(score: scores++ == 0 ? 86 : 74));
      final controller = newController();
      Get.put(controller);
      await pumpEventQueue();
      expect(controller.score.value?.score, 86);

      feed.add(_dayKey);
      await pumpEventQueue();

      expect(controller.score.value?.score, 74);
      expect(controller.pageState, SleepScorePageState.rated);
    });

    test('leaves the score alone for another day', () async {
      final feed = StreamController<String>.broadcast();
      addTearDown(feed.close);
      when(() => sleep.changes).thenAnswer((_) => feed.stream);
      var reads = 0;
      when(() => sleep.fetchScore(_dayKey)).thenAnswer((_) async {
        reads++;
        return _score();
      });
      final controller = newController();
      Get.put(controller);
      await pumpEventQueue();
      expect(reads, 1);

      feed.add('2026-12-02');
      await pumpEventQueue();

      expect(reads, 1);
      expect(controller.score.value?.score, 86);
    });

    test(
      'reloads to the no-score state when the night loses its score',
      () async {
        final feed = StreamController<String>.broadcast();
        addTearDown(feed.close);
        when(() => sleep.changes).thenAnswer((_) => feed.stream);
        var scores = 0;
        when(
          () => sleep.fetchScore(_dayKey),
        ).thenAnswer((_) async => _score(score: scores++ == 0 ? 86 : null));
        final controller = newController();
        Get.put(controller);
        await pumpEventQueue();
        expect(controller.pageState, SleepScorePageState.rated);

        feed.add(_dayKey);
        await pumpEventQueue();

        expect(controller.pageState, SleepScorePageState.noScore);
        expect(controller.score.value?.score, isNull);
      },
    );
  });

  test('an older note reply cannot replace the newer note', () async {
    when(() => sleep.fetchScore(_dayKey)).thenAnswer((_) async => _score());
    final older = Completer<DayNotes>();
    final newer = Completer<DayNotes>();
    var reads = 0;
    when(() => notes.fetchDay(_dayKey)).thenAnswer((_) {
      reads++;
      return reads == 1 ? older.future : newer.future;
    });
    final controller = newController();

    final first = controller.load();
    final second = controller.load();
    newer.complete(
      const DayNotes(
        dayKey: _dayKey,
        notes: {SleepScoreController.noteSlot: 'newer'},
      ),
    );
    await second;
    older.complete(
      const DayNotes(
        dayKey: _dayKey,
        notes: {SleepScoreController.noteSlot: 'older'},
      ),
    );
    await first;

    expect(controller.note, 'newer');
  });

  test('a slower day read cannot replace a newer one', () async {
    when(() => sleep.fetchScore(_dayKey)).thenAnswer((_) async => _score());
    var dayReads = 0;
    final stale = Completer<SleepDay>();
    when(() => sleep.fetchDay(_dayKey)).thenAnswer((_) {
      dayReads += 1;
      return dayReads == 1 ? stale.future : Future.value(_day(wakes: 4));
    });
    final controller = newController();

    final first = controller.load();
    final second = controller.load();
    await second;

    expect(controller.wakeCount, 4);

    stale.complete(_day(wakes: 2));
    await first;

    expect(controller.wakeCount, 4);
    expect(controller.pageState, SleepScorePageState.rated);
  });
}
