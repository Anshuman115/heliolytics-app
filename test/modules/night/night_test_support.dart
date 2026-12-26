import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/deleted_sleep.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';

import '../../support/sync_runs_mock.dart';

/// The night the fixtures read: Monday 30 November 2026.
const String nightDayKey = '2026-11-30';

/// The night with no session: Tuesday 1 December 2026.
const String notWornDayKey = '2026-12-01';

/// The broken night: Thursday 3 December 2026.
const String brokenDayKey = '2026-12-03';

/// The note the server sends for the night slot on the broken night.
DayNotes nightNotes(String? note) => DayNotes(
  dayKey: brokenDayKey,
  notes: note == null ? const {} : {NightController.noteSlot: note},
);

class _MockSleep extends Mock implements SleepService {}

class _MockTrends extends Mock implements TrendsService {}

class _MockNotes extends Mock implements NotesService {}

/// The OpenPencil good night's stage spans, as fractions of the drawn night.
const List<(SleepStageKind, double, double)> _goodSpans = [
  (SleepStageKind.awake, 0, 0.0104),
  (SleepStageKind.light, 0.0104, 0.0486),
  (SleepStageKind.deep, 0.0486, 0.1424),
  (SleepStageKind.light, 0.1441, 0.1771),
  (SleepStageKind.rem, 0.1788, 0.2031),
  (SleepStageKind.light, 0.2031, 0.25),
  (SleepStageKind.deep, 0.2517, 0.316),
  (SleepStageKind.light, 0.316, 0.3455),
  (SleepStageKind.rem, 0.3455, 0.3837),
  (SleepStageKind.light, 0.3837, 0.4253),
  (SleepStageKind.deep, 0.4271, 0.4774),
  (SleepStageKind.light, 0.4792, 0.5347),
  (SleepStageKind.rem, 0.5347, 0.5851),
  (SleepStageKind.light, 0.5851, 0.625),
  (SleepStageKind.light, 0.6267, 0.7135),
  (SleepStageKind.rem, 0.7153, 0.7743),
  (SleepStageKind.light, 0.7743, 0.8351),
  (SleepStageKind.rem, 0.8368, 0.901),
  (SleepStageKind.light, 0.901, 0.9566),
  (SleepStageKind.awake, 0.9566, 0.9983),
];

/// The OpenPencil cut timeline's stage spans, as fractions of the drawn night.
const List<(SleepStageKind, double, double)> _cutSpans = [
  (SleepStageKind.awake, 0, 0.0156),
  (SleepStageKind.light, 0.0174, 0.0781),
  (SleepStageKind.deep, 0.0781, 0.2274),
  (SleepStageKind.light, 0.2292, 0.283),
  (SleepStageKind.rem, 0.2847, 0.3247),
  (SleepStageKind.light, 0.3247, 0.3993),
  (SleepStageKind.deep, 0.401, 0.5035),
  (SleepStageKind.light, 0.5035, 0.5503),
  (SleepStageKind.rem, 0.5521, 0.6128),
  (SleepStageKind.light, 0.6128, 0.6806),
  (SleepStageKind.deep, 0.6823, 0.7639),
  (SleepStageKind.light, 0.7639, 0.8524),
  (SleepStageKind.rem, 0.8524, 0.934),
  (SleepStageKind.light, 0.9358, 1),
];

/// The OpenPencil broken night's stage spans, as fractions of the drawn night.
const List<(SleepStageKind, double, double)> _brokenSpans = [
  (SleepStageKind.awake, 0, 0.0104),
  (SleepStageKind.light, 0.0104, 0.0712),
  (SleepStageKind.deep, 0.0712, 0.1198),
  (SleepStageKind.light, 0.1215, 0.1649),
  (SleepStageKind.rem, 0.1649, 0.1927),
  (SleepStageKind.awake, 0.1927, 0.2135),
  (SleepStageKind.light, 0.2153, 0.2865),
  (SleepStageKind.deep, 0.2865, 0.3299),
  (SleepStageKind.light, 0.3316, 0.3802),
  (SleepStageKind.awake, 0.3819, 0.4149),
  (SleepStageKind.light, 0.4149, 0.4965),
  (SleepStageKind.rem, 0.4965, 0.5347),
  (SleepStageKind.light, 0.5365, 0.5903),
  (SleepStageKind.deep, 0.592, 0.625),
  (SleepStageKind.light, 0.625, 0.691),
  (SleepStageKind.rem, 0.691, 0.7344),
  (SleepStageKind.awake, 0.7344, 0.7778),
  (SleepStageKind.light, 0.7795, 0.8403),
  (SleepStageKind.rem, 0.8403, 0.8889),
  (SleepStageKind.deep, 0.8889, 0.9045),
  (SleepStageKind.light, 0.9063, 0.967),
  (SleepStageKind.rem, 0.967, 1),
];

/// The main session the sleep day carries, with only its id set.
SleepSession _session(String id) => SleepSession(
  id: id,
  startedAt: _nov(22, 58),
  endedAt: _nov(22, 58).add(const Duration(minutes: 466)),
  score: 86,
  totalMins: 466,
  deepMins: 98,
  remMins: 112,
  lightMins: 231,
  wakeMins: 25,
  stagesTruncated: false,
);

/// The OpenPencil stage type codes.
int _typeOf(SleepStageKind kind) => switch (kind) {
  SleepStageKind.light => 4,
  SleepStageKind.deep => 5,
  SleepStageKind.awake => 7,
  SleepStageKind.rem => 8,
  SleepStageKind.unknown => 0,
};

/// Spans as stage points over a night that starts at [start] and lasts
/// [mins] minutes.
List<SleepStagePoint> _stagePoints(
  List<(SleepStageKind, double, double)> spans,
  DateTime start,
  int mins,
) {
  final total = Duration(minutes: mins);
  return [
    for (final (kind, from, to) in spans)
      SleepStagePoint(
        start: start.add(total * from),
        end: start.add(total * to),
        type: _typeOf(kind),
      ),
  ];
}

/// Wall clock time on [day] December, IST.
DateTime _ist(int day, int hour, int minute) => DateTime.utc(
  2026,
  12,
  day,
  hour,
  minute,
).subtract(const Duration(hours: 5, minutes: 30));

/// Wall clock time on 30 November, IST.
DateTime _nov(int hour, int minute) => DateTime.utc(
  2026,
  11,
  30,
  hour,
  minute,
).subtract(const Duration(hours: 5, minutes: 30));

StressZoneBreakdown _stress(int low, int medium, int high) {
  final total = low + medium + high;
  return StressZoneBreakdown(
    minutes: {
      StressZone.low: low,
      StressZone.medium: medium,
      StressZone.high: high,
    },
    percent: {
      for (final (zone, value) in [
        (StressZone.low, low),
        (StressZone.medium, medium),
        (StressZone.high, high),
      ])
        zone: total == 0 ? 0 : (value * 100 / total).round(),
    },
  );
}

/// The two naps of the OpenPencil naps frame: 14:05 for 42 minutes, 16:20 for 35.
List<SleepSession> _napSessions() => [
  SleepSession(
    startedAt: _nov(14, 5),
    endedAt: _nov(14, 47),
    score: null,
    totalMins: 42,
    deepMins: 8,
    remMins: 12,
    lightMins: 18,
    wakeMins: 4,
    stagesTruncated: false,
  ),
  SleepSession(
    startedAt: _nov(16, 20),
    endedAt: _nov(16, 55),
    score: null,
    totalMins: 35,
    deepMins: 6,
    remMins: 6,
    lightMins: 20,
    wakeMins: 3,
    stagesTruncated: false,
  ),
];

/// Builds the Night data for one OpenPencil state over mock services.
class NightFixture {
  NightFixture._({
    this.dayKey = nightDayKey,
    this.summary,
    this.note,
    this.failing = false,
    this.pending = false,
    this.notesFail = false,
    this.timeout,
    this.deleted = false,
    this.changeFeed,
  });

  /// 86, 7h 46m, 95%, +9, two wakes, no naps, 400/66/0 sleep stress.
  factory NightFixture.good({
    StreamController<String>? changeFeed,
    Duration? timeout,
  }) => NightFixture._(
    summary: _goodSummary(),
    changeFeed: changeFeed,
    timeout: timeout,
  );

  /// A night the test spells out itself.
  factory NightFixture.of(SleepDaySummary summary) =>
      NightFixture._(dayKey: summary.dayKey, summary: summary);

  /// The good night, with the id its sleep routes are opened with.
  factory NightFixture.goodWithSession(String sessionId) =>
      NightFixture._(summary: _goodSummary(mainSession: _session(sessionId)));

  static SleepDaySummary _goodSummary({SleepSession? mainSession}) =>
      SleepDaySummary(
        mainSession: mainSession,
        dayKey: nightDayKey,
        score: 86,
        totalMins: 466,
        efficiencyPct: 95,
        inBedMins: 491,
        awakeMins: 25,
        wakeEvents: 2,
        deepMins: 98,
        remMins: 112,
        lightMins: 231,
        startedAt: _nov(22, 58),
        endedAt: _nov(22, 58).add(const Duration(minutes: 466)),
        stages: _stagePoints(_goodSpans, _nov(22, 58), 466),
        sleepStress: _stress(400, 66, 0),
        vsPrior30Score: 9,
      );

  /// 58, 6h 02m, 90%, minus 21, four wakes and the server's note.
  factory NightFixture.broken({String? note = 'woke 4 times'}) =>
      NightFixture._(
        dayKey: brokenDayKey,
        note: note,
        summary: SleepDaySummary(
          dayKey: brokenDayKey,
          score: 58,
          totalMins: 362,
          efficiencyPct: 90,
          inBedMins: 402,
          awakeMins: 40,
          wakeEvents: 4,
          deepMins: 52,
          remMins: 70,
          lightMins: 200,
          startedAt: _ist(3, 0, 48),
          endedAt: _ist(3, 6, 50),
          stages: _stagePoints(_brokenSpans, _ist(3, 0, 48), 362),
          sleepStress: _stress(292, 64, 6),
          vsPrior30Score: -21,
        ),
      );

  /// The good night plus the two naps, or [sessions].
  factory NightFixture.withNaps([List<SleepSession>? sessions]) {
    final good = NightFixture.good().summary!;
    final naps = sessions ?? _napSessions();
    return NightFixture._(
      summary: SleepDaySummary(
        dayKey: nightDayKey,
        score: good.score,
        totalMins: good.totalMins,
        efficiencyPct: good.efficiencyPct,
        inBedMins: good.inBedMins,
        awakeMins: good.awakeMins,
        wakeEvents: good.wakeEvents,
        naps: naps.length,
        napSessions: naps,
        deepMins: good.deepMins,
        remMins: good.remMins,
        lightMins: good.lightMins,
        startedAt: good.startedAt,
        endedAt: good.endedAt,
        stages: good.stages,
        sleepStress: good.sleepStress,
        vsPrior30Score: good.vsPrior30Score,
      ),
    );
  }

  /// A timeline the server cut short at 04:50.
  factory NightFixture.cutTimeline() => NightFixture._(
    summary: SleepDaySummary(
      dayKey: nightDayKey,
      score: 86,
      totalMins: 466,
      efficiencyPct: 95,
      inBedMins: 491,
      awakeMins: 25,
      wakeEvents: 2,
      deepMins: 98,
      remMins: 112,
      lightMins: 231,
      startedAt: _nov(22, 58),
      endedAt: _nov(22, 58).add(const Duration(minutes: 466)),
      stagesTruncated: true,
      stages: _stagePoints(_cutSpans, _nov(22, 58), 352),
      sleepStress: _stress(400, 66, 0),
      vsPrior30Score: 9,
    ),
  );

  /// A night with stage minutes but no stage list.
  factory NightFixture.noTimeline() => NightFixture._(
    summary: SleepDaySummary(
      dayKey: nightDayKey,
      score: 86,
      totalMins: 466,
      efficiencyPct: 95,
      inBedMins: 491,
      wakeEvents: 2,
      startedAt: _nov(22, 58),
      endedAt: _nov(22, 58).add(const Duration(minutes: 466)),
      sleepStress: _stress(400, 66, 0),
      vsPrior30Score: 9,
    ),
  );

  /// The cut night, with one nap on the day.
  factory NightFixture.cutWithNap() {
    final cut = NightFixture.cutTimeline().summary!;
    return NightFixture.of(
      SleepDaySummary(
        dayKey: cut.dayKey,
        score: cut.score,
        totalMins: cut.totalMins,
        efficiencyPct: cut.efficiencyPct,
        inBedMins: cut.inBedMins,
        wakeEvents: cut.wakeEvents,
        naps: 1,
        napSessions: [_napSessions().first],
        deepMins: cut.deepMins,
        remMins: cut.remMins,
        lightMins: cut.lightMins,
        startedAt: cut.startedAt,
        endedAt: cut.endedAt,
        stagesTruncated: true,
        stages: cut.stages,
        sleepStress: cut.sleepStress,
        vsPrior30Score: cut.vsPrior30Score,
      ),
    );
  }

  /// Tuesday 1 December, with no session for the night.
  factory NightFixture.notWorn() => NightFixture._(
    dayKey: notWornDayKey,
    summary: const SleepDaySummary(dayKey: notWornDayKey),
  );

  /// The failed load.
  factory NightFixture.failed() => NightFixture._(failing: true);

  /// The load that never arrives.
  factory NightFixture.loading() => NightFixture._(pending: true);

  /// A load that stays pending past the controller's timeout.
  factory NightFixture.timedOut() =>
      NightFixture._(pending: true, timeout: const Duration(milliseconds: 1));

  /// The night after a delete: no data, and the day is in the deleted list.
  factory NightFixture.deleted() => NightFixture._(
    summary: const SleepDaySummary(dayKey: nightDayKey),
    deleted: true,
  );

  /// A good night whose notes request fails.
  factory NightFixture.notesFail() {
    final good = NightFixture.good();
    return NightFixture._(summary: good.summary, notesFail: true);
  }

  final String dayKey;
  final SleepDaySummary? summary;
  final String? note;
  final bool failing;
  final bool pending;
  final bool notesFail;

  /// Overrides the controller's request timeout.
  final Duration? timeout;

  /// True when the day waits in the deleted list for its restore.
  final bool deleted;

  /// The change feed a test drives, when it needs one.
  final StreamController<String>? changeFeed;

  /// How many times the night's summary has been read.
  int loadCount = 0;

  final _MockTrends _trends = _MockTrends();
  final _MockNotes _notes = _MockNotes();
  final _MockSleep _sleep = _MockSleep();

  TrendsService get trends => _trends;

  NotesService get notes => _notes;

  SleepService get sleep => _sleep;

  /// The sync runs a test ends.
  final SyncRunsMock sync = SyncRunsMock();

  /// Registers the controller and returns it.
  NightController put({DateTime? now}) {
    if (notesFail) {
      when(() => _notes.fetchDay(dayKey)).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/notes',
        ),
      );
    } else {
      when(
        () => _notes.fetchDay(dayKey),
      ).thenAnswer((_) async => nightNotes(note));
    }
    when(
      () => _sleep.changes,
    ).thenAnswer((_) => changeFeed?.stream ?? const Stream<String>.empty());
    when(() => _sleep.fetchDeleted()).thenAnswer(
      (_) async => deleted
          ? DeletedSleepList(
              count: 1,
              items: [
                DeletedSleep(
                  id: 'slp_01J',
                  dayKey: dayKey,
                  deletedAt: _nov(23, 0),
                  restoreUntil: _nov(23, 0).add(const Duration(days: 7)),
                ),
              ],
            )
          : const DeletedSleepList(count: 0),
    );
    if (pending) {
      when(
        () => _trends.sleepDay(dayKey),
      ).thenAnswer((_) => Completer<SleepDaySummary>().future);
    } else if (failing) {
      when(() => _trends.sleepDay(dayKey)).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/sleep-day',
        ),
      );
    } else {
      when(() => _trends.sleepDay(dayKey)).thenAnswer((_) async {
        loadCount++;
        return summary!;
      });
    }
    final controller = NightController(
      dayKey: dayKey,
      trends: _trends,
      notes: _notes,
      sleep: _sleep,
      sync: sync,
      now: () => now ?? _nov(30, 12),
      timeout: timeout ?? const Duration(seconds: 15),
    );
    Get.put(controller);
    return controller;
  }
}
