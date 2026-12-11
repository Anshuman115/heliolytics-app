import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/deleted_sleep.dart';
import 'package:heliolytics/app/data/models/sleep_times.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/data/services/health/metric_series_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/health/trends_service.dart';
import 'package:heliolytics/app/modules/sleep_edit/controllers/adjust_sleep_controller.dart';

class MockSleepService extends Mock implements SleepService {}

class MockNotesService extends Mock implements NotesService {}

class MockTrendsService extends Mock implements TrendsService {}

class MockMetricSeriesService extends Mock implements MetricSeriesService {}

/// Monday 30 November 2026, the day every fixture here sits on.
const String sleepEditDayKey = '2026-11-30';

const String sleepEditId = 'slp_01J';

/// 23:00 IST on 1 December 2026: fourteen hours after the delete fixture's
/// delete, so its seven day hold has six whole days left (Pen's 6 d left).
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
