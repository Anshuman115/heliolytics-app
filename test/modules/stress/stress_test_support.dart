import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/trends_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/stress/controllers/stress_controller.dart';

const String stressDayKey = '2026-11-30';

/// The note the server sends for the stress slot on the fixture day.
DayNotes stressNotes([String? note]) => DayNotes(
  dayKey: stressDayKey,
  notes: note == null ? const {} : {StressController.noteSlot: note},
);

class _MockTrends extends Mock implements TrendsService {}

class _MockNotes extends Mock implements NotesService {}

class _MockAuth extends Mock implements AuthKeyStorage {}

class _MockSync extends Mock implements SyncOrchestratorService {}

/// 22:40 on Monday 30 November 2026, IST.
DateTime _latestAt() => DateTime.utc(2026, 11, 30, 17, 10);

/// Wall clock time on 30 November, IST.
DateTime _ist(int day, int hour, int minute) => DateTime.utc(
  2026,
  11,
  day,
  hour,
  minute,
).subtract(const Duration(hours: 5, minutes: 30));

SleepSession _sleep() => SleepSession(
  startedAt: _ist(30, 0, 0),
  endedAt: _ist(30, 6, 45),
  score: 78,
  totalMins: 405,
  deepMins: 80,
  remMins: 100,
  lightMins: 225,
  wakeMins: 0,
  stagesTruncated: false,
);

/// Bar heights read off the OpenPencil calm frame, top to bottom.
const List<int> _calmHeights = [
  21,
  19,
  18,
  16,
  17,
  18,
  18,
  16,
  15,
  18,
  21,
  26,
  30,
  33,
  29,
  29,
  32,
  35,
  40,
  36,
  33,
  30,
  35,
  41,
  38,
  34,
  32,
  29,
  29,
  30,
  35,
  33,
  29,
  27,
  26,
  24,
  23,
  21,
  20,
  18,
  18,
  17,
  19,
  21,
  24,
  26,
  27,
];

/// Bar heights read off the OpenPencil high frame, top to bottom.
const List<int> _highHeights = [
  32,
  35,
  40,
  44,
  49,
  46,
  52,
  57,
  60,
  59,
  55,
  54,
  60,
  66,
  71,
  67,
  64,
  60,
  57,
  54,
  50,
  47,
  44,
  49,
  54,
  60,
  67,
  72,
  76,
  71,
  66,
  60,
  57,
  54,
  50,
  47,
  44,
  40,
  37,
  34,
  30,
  27,
  47,
  54,
  60,
  64,
  60,
];

/// Bar heights read off the OpenPencil medium frame, top to bottom.
const List<int> _mediumHeights = [
  34,
  30,
  29,
  26,
  27,
  29,
  29,
  26,
  24,
  29,
  34,
  42,
  48,
  53,
  46,
  46,
  51,
  56,
  64,
  58,
  53,
  48,
  56,
  66,
  61,
  54,
  51,
  46,
  46,
  48,
  56,
  53,
  46,
  43,
  42,
  38,
  37,
  34,
  32,
  29,
  29,
  27,
  30,
  34,
  38,
  42,
  43,
];

List<StressHourPoint> _halfHours(List<int> heights) => [
  for (var index = 0; index < 48; index++)
    StressHourPoint(
      hour: index,
      value: index < heights.length ? heights[index] * 100 / 85 : null,
    ),
];

StressZoneBreakdown _breakdown(
  int low,
  int medium,
  int high, {
  Map<StressZone, int>? percent,
}) {
  final total = low + medium + high;
  return StressZoneBreakdown(
    minutes: {
      StressZone.low: low,
      StressZone.medium: medium,
      StressZone.high: high,
    },
    percent:
        percent ??
        {
          for (final (zone, value) in [
            (StressZone.low, low),
            (StressZone.medium, medium),
            (StressZone.high, high),
          ])
            zone: total == 0 ? 0 : (value * 100 / total).round(),
        },
  );
}

/// Builds the Stress data for one OpenPencil state over mock services.
class StressFixture {
  StressFixture._({
    this.summary,
    this.note,
    this.infoOpen = false,
    this.failing = false,
    this.pending = false,
  });

  /// 32 Low, 92/8/0 during sleep, 214/96/12 across the day.
  factory StressFixture.calm({
    bool infoOpen = false,
    String? note = 'calm day',
  }) => StressFixture._(
    note: note,
    summary: StressDaySummary(
      dayKey: stressDayKey,
      average: 32,
      latestAt: _latestAt(),
      latestValue: 32,
      halfHours: _halfHours(_calmHeights),
      wholeDay: _breakdown(214, 96, 12),
      duringSleep: _breakdown(92, 8, 0),
      sleep: _sleep(),
    ),
    infoOpen: infoOpen,
  );

  /// 85 High, 58/34/8 during sleep, 82/188/96 across the day.
  factory StressFixture.high() => StressFixture._(
    note: 'ease off',
    summary: StressDaySummary(
      dayKey: stressDayKey,
      average: 85,
      latestAt: _latestAt(),
      latestValue: 85,
      halfHours: _halfHours(_highHeights),
      wholeDay: _breakdown(82, 188, 96),
      duringSleep: _breakdown(58, 34, 8),
      sleep: _sleep(),
    ),
  );

  /// 55 Medium, 70/26/4 during sleep, 150/160/30 across the day.
  factory StressFixture.medium() => StressFixture._(
    summary: StressDaySummary(
      dayKey: stressDayKey,
      average: 55,
      latestAt: _latestAt(),
      latestValue: 55,
      halfHours: _halfHours(_mediumHeights),
      wholeDay: _breakdown(150, 160, 30),
      duringSleep: _breakdown(70, 26, 4),
      sleep: _sleep(),
    ),
  );

  /// The calm day with the latest reading set to [value].
  factory StressFixture.latest(int value) => StressFixture._(
    summary: StressDaySummary(
      dayKey: stressDayKey,
      average: value.toDouble(),
      latestAt: _latestAt(),
      latestValue: value.toDouble(),
      halfHours: _halfHours(_calmHeights),
      wholeDay: _breakdown(214, 96, 12),
      duringSleep: _breakdown(92, 8, 0),
      sleep: _sleep(),
    ),
  );

  /// A full day without stress samples in the night.
  factory StressFixture.noSleepStress() => StressFixture._(
    note: 'calm day',
    summary: StressDaySummary(
      dayKey: stressDayKey,
      average: 32,
      latestAt: _latestAt(),
      latestValue: 32,
      halfHours: _halfHours(_calmHeights),
      wholeDay: _breakdown(214, 96, 12),
      duringSleep: _breakdown(0, 0, 0),
      sleep: _sleep(),
    ),
  );

  /// One reading in the whole day.
  factory StressFixture.oneSample() => StressFixture._(
    summary: StressDaySummary(
      dayKey: stressDayKey,
      average: 32,
      latestAt: _latestAt(),
      latestValue: 32,
      halfHours: _halfHours(const [27]),
      wholeDay: _breakdown(1, 0, 0),
      duringSleep: _breakdown(0, 0, 0),
    ),
  );

  /// The failed load.
  factory StressFixture.failed() => StressFixture._(failing: true);

  /// The load that never arrives.
  factory StressFixture.loading() => StressFixture._(pending: true);

  /// A day with nothing recorded.
  factory StressFixture.noData() =>
      StressFixture._(summary: const StressDaySummary(dayKey: stressDayKey));

  final StressDaySummary? summary;
  final String? note;
  final bool infoOpen;
  final bool failing;
  final bool pending;

  final _MockTrends _trends = _MockTrends();
  final _MockNotes _notes = _MockNotes();
  final _MockAuth _auth = _MockAuth();
  final _MockSync _sync = _MockSync();

  TrendsService get trends => _trends;

  SyncOrchestratorService get sync => _sync;

  StressController put({DateTime Function()? now}) {
    when(() => _notes.fetchDay(stressDayKey)).thenAnswer(
      (_) async => stressNotes(note),
    );
    when(() => _auth.readBattery()).thenAnswer((_) async => 84);
    when(() => _sync.manualSync()).thenAnswer((_) async => const SyncNothingNew());
    if (pending) {
      when(
        () => _trends.stressDay(stressDayKey),
      ).thenAnswer((_) => Completer<StressDaySummary>().future);
    } else if (failing) {
      when(() => _trends.stressDay(stressDayKey)).thenAnswer(
        (_) async => throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/stress',
        ),
      );
    } else {
      when(
        () => _trends.stressDay(stressDayKey),
      ).thenAnswer((_) async => summary!);
    }
    final controller = StressController(
      dayKey: stressDayKey,
      trends: _trends,
      notes: _notes,
      auth: _auth,
      sync: _sync,
      now: now ?? () => DateTime.utc(2026, 11, 30, 12),
    );
    Get.put(controller);
    if (infoOpen) controller.openInfo();
    return controller;
  }
}
