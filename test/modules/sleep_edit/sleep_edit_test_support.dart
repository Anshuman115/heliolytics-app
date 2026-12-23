import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/deleted_sleep.dart';
import 'package:heliolytics/data/models/sleep_times.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/metric_series_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';
import 'package:heliolytics/modules/sleep_edit/controllers/adjust_sleep_controller.dart';
import 'package:heliolytics/modules/sleep_edit/controllers/delete_sleep_controller.dart';

import '../../support/sync_runs_mock.dart';
import '../night/night_test_support.dart';

class MockSleepService extends Mock implements SleepService {}

class MockNotesService extends Mock implements NotesService {}

class MockTrendsService extends Mock implements TrendsService {}

class MockMetricSeriesService extends Mock implements MetricSeriesService {}

/// Monday 30 November 2026, the day every fixture here sits on.
const String sleepEditDayKey = '2026-11-30';

const String sleepEditId = 'slp_01J';

/// 23:00 IST on 1 December 2026: fourteen hours after the delete fixture's
/// delete, so its seven day hold has six whole days left (OpenPencil's 6 d left).
final DateTime sleepEditNow = DateTime.utc(2026, 12, 1, 23);

/// Registers the model types mocktail matches with `any()`.
void registerSleepEditFallbacks() {
  registerFallbackValue(
    SleepTimesUpdate(
      start: DateTime.utc(2026, 11, 30, 17, 28),
      end: DateTime.utc(2026, 12, 1, 1, 14),
    ),
  );
}

/// 22:58 to 06:44 IST, 7h 46m asleep, the strap's own times.
final SleepTimes _strapNight = SleepTimes(
  id: sleepEditId,
  dayKey: sleepEditDayKey,
  start: DateTime.utc(2026, 11, 30, 17, 28),
  end: DateTime.utc(2026, 12, 1, 1, 14),
  originalStart: DateTime.utc(2026, 11, 30, 17, 28),
  originalEnd: DateTime.utc(2026, 12, 1, 1, 14),
  score: 86,
  efficiencyPct: 95,
  stageMin: const SleepStageMinutes(deep: 98, rem: 112, light: 231, wake: 25),
);

/// The night with a bed handle moved to 23:10 IST, as a saved answer reads.
final SleepTimes trimmedNight = SleepTimes(
  id: sleepEditId,
  dayKey: sleepEditDayKey,
  start: DateTime.utc(2026, 11, 30, 17, 40),
  end: DateTime.utc(2026, 12, 1, 1, 14),
  originalStart: DateTime.utc(2026, 11, 30, 17, 28),
  originalEnd: DateTime.utc(2026, 12, 1, 1, 14),
  edited: true,
  score: 85,
  efficiencyPct: 93,
  stageMin: const SleepStageMinutes(deep: 96, rem: 110, light: 226, wake: 25),
);

/// The strap's night, untouched.
SleepTimes nightTimes() => _strapNight;

/// A nap from 14:10 to 14:52 IST, 42 minutes, with no score.
final SleepTimes napTimes = SleepTimes(
  id: 'slp_02K',
  dayKey: sleepEditDayKey,
  nap: true,
  start: DateTime.utc(2026, 11, 30, 8, 40),
  end: DateTime.utc(2026, 11, 30, 9, 22),
  originalStart: DateTime.utc(2026, 11, 30, 8, 40),
  originalEnd: DateTime.utc(2026, 11, 30, 9, 22),
  efficiencyPct: null,
  stageMin: const SleepStageMinutes(deep: 0, rem: 8, light: 30, wake: 4),
);

/// The hand note the server sends for the nap slot.
DayNotes sleepEditNotes([String? note]) => DayNotes(
  dayKey: sleepEditDayKey,
  notes: note == null ? const {} : {AdjustSleepController.noteSlot: note},
);

/// The night's card as the Night page reads it: 86, 7h 46m, 95 % efficient,
/// nine score points over the prior 30 days.
SleepDaySummary sleepEditSummary() => SleepDaySummary(
  dayKey: sleepEditDayKey,
  score: 86,
  totalMins: 466,
  efficiencyPct: 95,
  inBedMins: 491,
  awakeMins: 25,
  wakeEvents: 2,
  deepMins: 98,
  remMins: 112,
  lightMins: 231,
  startedAt: DateTime.utc(2026, 11, 30, 17, 28),
  endedAt: DateTime.utc(2026, 12, 1, 1, 14),
  vsPrior30Score: 9,
);

/// The night's card with nothing restorable beside it.
DeletedSleep deletedNight() => DeletedSleep(
  id: sleepEditId,
  dayKey: sleepEditDayKey,
  start: DateTime.utc(2026, 11, 30, 17, 28),
  end: DateTime.utc(2026, 12, 1, 1, 14),
  score: 86,
  deletedAt: DateTime.utc(2026, 12, 1, 9),
  restoreUntil: DateTime.utc(2026, 12, 8, 9),
);

/// The deleted nap of Friday 27 November, three days into its hold.
DeletedSleep deletedNap() => DeletedSleep(
  id: 'slp_02K',
  dayKey: '2026-11-27',
  start: DateTime.utc(2026, 11, 27, 8, 40),
  end: DateTime.utc(2026, 11, 27, 9, 22),
  nap: true,
  deletedAt: DateTime.utc(2026, 11, 28, 9),
  restoreUntil: DateTime.utc(2026, 12, 5, 9),
);

/// Two sessions waiting to be restored.
DeletedSleepList deletedList({int? count}) =>
    DeletedSleepList(count: count ?? 2, items: [deletedNight(), deletedNap()]);

/// Nothing waiting to be restored.
const DeletedSleepList emptyDeletedList = DeletedSleepList(count: 0, items: []);

/// The list after the night was restored.
DeletedSleepList oneDeletedLeft() =>
    DeletedSleepList(count: 1, items: [deletedNap()]);

/// A night whose wake handle sits before its bed handle: OpenPencil 04.
SleepTimes invalidNight() => SleepTimes(
  id: sleepEditId,
  dayKey: sleepEditDayKey,
  start: DateTime.utc(2026, 11, 29, 22, 45),
  end: DateTime.utc(2026, 11, 29, 20, 10),
  originalStart: DateTime.utc(2026, 11, 29, 20, 10),
  originalEnd: DateTime.utc(2026, 11, 29, 22, 45),
  score: 82,
  efficiencyPct: 90,
  stageMin: const SleepStageMinutes(deep: 92, rem: 104, light: 240, wake: 30),
);

/// The night's heart rate across the trim bar's axis, oldest first: high
/// before the bed and after the wake, low with small changes asleep.
List<HeartRateSample> heartRateSamples() {
  const asleep = [56, 57, 55, 54, 56, 58, 55, 54, 53, 55, 57, 54, 56, 55, 54];
  const bpm = <int>[
    66,
    67,
    65,
    67,
    68,
    66,
    64,
    66,
    67,
    65,
    66,
    68,
    66,
    ...asleep,
    ...asleep,
    ...asleep,
    55,
    57,
    58,
    62,
    64,
    66,
    67,
    68,
    69,
    70,
    69,
    68,
    70,
    69,
    68,
    69,
    70,
    69,
    68,
  ];
  final start = DateTime.utc(2026, 11, 30, 15, 28);
  return [
    for (var index = 0; index < bpm.length; index++)
      HeartRateSample(
        dayKey:
            start
                .add(Duration(minutes: 10 * index))
                .isBefore(DateTime.utc(2026, 11, 30, 18, 30))
            ? sleepEditDayKey
            : '2026-12-01',
        sampledAt: start.add(Duration(minutes: 10 * index)),
        bpm: bpm[index],
      ),
  ];
}

/// The delete flow's steps, one per OpenPencil state.
enum DeleteSleepStep {
  confirm,
  deleteFailed,
  deletedUndo,
  restoreConfirm,
  restored,
  list,
  nothingDeleted,
}

/// One state of the Sleep times page, as its services answer.
class AdjustSleepFixture {
  AdjustSleepFixture._({
    this.times,
    this.notes,
    this.failLoad = false,
    this.pending = false,
    this.saveFails = false,
    this.saveErrorMessage,
    this.save = false,
    this.moveBed = false,
  });

  factory AdjustSleepFixture.trimBar() =>
      AdjustSleepFixture._(times: nightTimes());

  /// The strap's night with the bed handle moved to 23:10, not saved.
  factory AdjustSleepFixture.trimming() =>
      AdjustSleepFixture._(times: nightTimes(), moveBed: true);

  /// A night the server already serves trimmed, opened without a change.
  factory AdjustSleepFixture.edited() =>
      AdjustSleepFixture._(times: trimmedNight);

  factory AdjustSleepFixture.nap() => AdjustSleepFixture._(
    times: napTimes,
    notes: sleepEditNotes('heart rate barely dropped'),
  );

  factory AdjustSleepFixture.invalid() =>
      AdjustSleepFixture._(times: invalidNight());

  factory AdjustSleepFixture.saveFailed({String? message}) =>
      AdjustSleepFixture._(
        times: nightTimes(),
        saveFails: true,
        saveErrorMessage: message,
        save: true,
        moveBed: true,
      );

  factory AdjustSleepFixture.saved() =>
      AdjustSleepFixture._(times: nightTimes(), save: true, moveBed: true);

  factory AdjustSleepFixture.loading() =>
      AdjustSleepFixture._(times: nightTimes(), pending: true);

  factory AdjustSleepFixture.failed() => AdjustSleepFixture._(failLoad: true);

  final SleepTimes? times;
  final DayNotes? notes;
  final bool failLoad;
  final bool pending;
  final bool saveFails;
  final String? saveErrorMessage;
  final bool save;

  /// Moves the bed handle to 23:10 once the session has loaded.
  final bool moveBed;

  /// The times every save sent, in order.
  final List<SleepTimesUpdate> sent = [];

  final MockSleepService _sleep = MockSleepService();
  final MockNotesService _notes = MockNotesService();
  final MockMetricSeriesService _series = MockMetricSeriesService();

  /// Registers the controller and returns it.
  AdjustSleepController put() {
    if (pending) {
      when(
        () => _sleep.fetchTimes(any()),
      ).thenAnswer((_) => Completer<SleepTimes>().future);
    } else if (failLoad) {
      when(() => _sleep.fetchTimes(any())).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep',
        ),
      );
    } else {
      when(
        () => _sleep.fetchTimes(any()),
      ).thenAnswer((_) async => times ?? nightTimes());
    }
    when(() => _sleep.saveTimes(any(), any())).thenAnswer((invocation) async {
      final update = invocation.positionalArguments[1] as SleepTimesUpdate;
      sent.add(update);
      if (saveFails) {
        if (saveErrorMessage != null) {
          throw ApiException(
            type: ApiFailureType.clientError,
            path: '/api/sleep',
            statusCode: 422,
            message: saveErrorMessage,
          );
        }
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep',
        );
      }
      // The strap's own times clear the edit; any other pair is a trim.
      return update.start == nightTimes().start ? nightTimes() : trimmedNight;
    });
    when(
      () => _notes.fetchDay(any()),
    ).thenAnswer((_) async => notes ?? sleepEditNotes());
    when(
      () => _series.fetchHeartRateForDay(any()),
    ).thenAnswer((_) async => heartRateSamples());
    final controller = AdjustSleepController(
      sleepId: sleepEditId,
      sleep: _sleep,
      notes: _notes,
      series: _series,
    );
    Get.put(controller);
    if (save || moveBed) {
      unawaited(
        controller.load().then((_) async {
          if (moveBed) controller.setStart(23 * 60 + 10);
          if (save) await controller.save();
        }),
      );
    }
    return controller;
  }
}

/// One state of the Delete sleep and Deleted sleep pages, as the services
/// answer.
class DeleteSleepFixture {
  DeleteSleepFixture._({
    required this.step,
    this.night = true,
    this.deleted,
    this.deleteFails = false,
    this.deleteErrorMessage,
  });

  factory DeleteSleepFixture.confirm() =>
      DeleteSleepFixture._(step: DeleteSleepStep.confirm);

  factory DeleteSleepFixture.deleteFailed({String? message}) =>
      DeleteSleepFixture._(
        step: DeleteSleepStep.deleteFailed,
        deleteFails: true,
        deleteErrorMessage: message,
      );

  factory DeleteSleepFixture.deletedUndo() =>
      DeleteSleepFixture._(step: DeleteSleepStep.deletedUndo);

  factory DeleteSleepFixture.restoreConfirm() =>
      DeleteSleepFixture._(step: DeleteSleepStep.restoreConfirm, night: false);

  factory DeleteSleepFixture.restored() => DeleteSleepFixture._(
    step: DeleteSleepStep.restored,
    night: false,
    deleted: oneDeletedLeft(),
  );

  factory DeleteSleepFixture.list() =>
      DeleteSleepFixture._(step: DeleteSleepStep.list, night: false);

  factory DeleteSleepFixture.nothingDeleted() => DeleteSleepFixture._(
    step: DeleteSleepStep.nothingDeleted,
    night: false,
    deleted: emptyDeletedList,
  );

  final DeleteSleepStep step;
  final bool night;
  final DeletedSleepList? deleted;
  final bool deleteFails;
  final String? deleteErrorMessage;

  final MockSleepService _sleep = MockSleepService();
  final MockNotesService _notes = MockNotesService();
  final MockTrendsService _trends = MockTrendsService();

  /// The sleep service the fixture answers with, for a test that changes one
  /// reply.
  MockSleepService get sleep => _sleep;

  MockTrendsService get trends => _trends;

  /// The night page behind the sheet. Once the night is deleted it draws the
  /// deleted state, so it gets its own services rather than the sheet's.
  NightController nightPage() {
    final deletedNight = step == DeleteSleepStep.deletedUndo;
    final trends = MockTrendsService();
    when(
      () => trends.sleepDay(any()),
    ).thenAnswer((_) async => NightFixture.good().summary!);
    final notes = MockNotesService();
    when(() => notes.fetchDay(any())).thenAnswer((_) async => sleepEditNotes());
    final sleep = MockSleepService();
    when(() => sleep.changes).thenAnswer((_) => const Stream<String>.empty());
    when(
      () => sleep.fetchDeleted(),
    ).thenAnswer((_) async => deletedNight ? deletedList() : emptyDeletedList);
    return Get.put(
      NightController(
        dayKey: sleepEditDayKey,
        trends: trends,
        notes: notes,
        sleep: sleep,
        sync: SyncRunsMock(),
        now: () => sleepEditNow,
      ),
    );
  }

  /// Registers the controller and returns it.
  DeleteSleepController put() {
    // The Night page behind the sheet draws the good night's timeline.
    when(
      () => _trends.sleepDay(any()),
    ).thenAnswer((_) async => NightFixture.good().summary!);
    when(
      () => _notes.fetchDay(any()),
    ).thenAnswer((_) async => sleepEditNotes());
    when(() => _sleep.fetchDay(any())).thenAnswer(
      (_) async => SleepDay(
        dayKey: sleepEditDayKey,
        main: SleepSession(
          id: sleepEditId,
          startedAt: DateTime.utc(2026, 11, 30, 17, 28),
          endedAt: DateTime.utc(2026, 12, 1, 1, 14),
          score: 86,
          totalMins: 466,
          deepMins: 98,
          remMins: 112,
          lightMins: 231,
          wakeMins: 25,
          stagesTruncated: false,
        ),
      ),
    );
    when(
      () => _sleep.fetchDeleted(),
    ).thenAnswer((_) async => deleted ?? deletedList());
    when(() => _sleep.deleteSession(any())).thenAnswer((_) async {
      if (deleteFails) {
        if (deleteErrorMessage != null) {
          throw ApiException(
            type: ApiFailureType.clientError,
            path: '/api/sleep',
            statusCode: 409,
            message: deleteErrorMessage,
          );
        }
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep',
        );
      }
    });
    when(() => _sleep.restoreSession(any())).thenAnswer((_) async {});
    final controller = DeleteSleepController(
      dayKey: night ? sleepEditDayKey : null,
      sleepId: night ? sleepEditId : null,
      sleep: _sleep,
      trends: _trends,
      now: () => sleepEditNow,
    );
    Get.put(controller);
    switch (step) {
      case DeleteSleepStep.confirm:
      case DeleteSleepStep.list:
      case DeleteSleepStep.nothingDeleted:
        break;
      case DeleteSleepStep.deleteFailed:
      case DeleteSleepStep.deletedUndo:
        unawaited(controller.load().then((_) => controller.delete()));
      case DeleteSleepStep.restoreConfirm:
        unawaited(
          controller.load().then(
            (_) => controller.openRestore(controller.items.first),
          ),
        );
      case DeleteSleepStep.restored:
        unawaited(
          controller.load().then((_) async {
            controller.openRestore(controller.items.first);
            await controller.restore();
          }),
        );
    }
    return controller;
  }
}
