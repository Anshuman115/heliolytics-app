// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/recovery_baseline.dart';
import 'package:heliolytics/data/models/strap_readiness.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/modules/recovery/controllers/recovery_controller.dart';
import 'package:heliolytics/modules/recovery/views/recovery_view.dart';

import '../../../core/support/screen_harness.dart';
import '../../../support/sync_runs_mock.dart';
import '../recovery_test_support.dart';

class _MockDailyMetricsService extends Mock implements DailyMetricsService {}

class _MockNotesService extends Mock implements NotesService {}

const RecoveryBaseline _baseline = RecoveryBaseline(
  average: 71,
  nightsScored: 26,
);

StrapReadiness _strap(String dayKey, int score) => StrapReadiness(
  dayKey: dayKey,
  score: score,
  sleepHrvMs: 62,
  sleepRhrBpm: 66,
  components: const StrapReadinessComponents(
    hrv: 89,
    skinTemp: 100,
    restingHr: 86,
    breathing: 100,
  ),
);

DayMetric _day({
  String dayKey = '2026-11-30',
  int? readiness = 78,
  ReadinessBand? band = ReadinessBand.good,
  Verdict? verdict = Verdict.push,
  ReadinessStatus? readinessStatus = ReadinessStatus.scored,
  RecoveryBaseline? baseline = _baseline,
  double? hrv = 52,
  double? restingHr = 54,
  double? respRate = 14.2,
  int? sleepMins = 432,
  int? sleepScore = 86,
}) => DayMetric(
  dayKey: dayKey,
  readiness: readiness,
  readinessBand: band,
  verdict: verdict,
  readinessComponents: readinessStatus == null
      ? null
      : ReadinessComponents(
          status: readinessStatus,
          baselineNights: 26,
        ),
  recoveryBaseline: baseline,
  strapReadiness: readiness == null ? null : _strap(dayKey, readiness),
  hrvRmssd: hrv,
  restingHr: restingHr,
  respRate: respRate,
  sleepMins: sleepMins,
  sleepScore: sleepScore,
);

DayMetric _low() => _day(
  dayKey: '2026-12-03',
  readiness: 38,
  band: ReadinessBand.low,
  verdict: Verdict.rest,
  hrv: 31,
  restingHr: 62,
  respRate: 16.1,
  sleepMins: 359,
);

DayMetric _noScore() => _day(
  readiness: null,
  band: null,
  verdict: null,
  readinessStatus: ReadinessStatus.noData,
  baseline: const RecoveryBaseline(average: 71, nightsScored: 30),
  hrv: null,
  sleepMins: null,
);

/// Builds the page for one OpenPencil frame. The services never answer, so the
/// controller's own first load cannot overwrite the forced state.
Widget _page(
  DayMetric? day, {
  String dayKey = '2026-11-30',
  LoadStatus status = LoadStatus.ready,
  String? note,
}) {
  final service = _MockDailyMetricsService();
  when(
    () => service.fetchDay(any()),
  ).thenAnswer((_) => Completer<DayMetric?>().future);
  final notes = _MockNotesService();
  when(
    () => notes.fetchDay(any()),
  ).thenAnswer((_) => Completer<DayNotes>().future);
  final controller = RecoveryController(
    service,
    notes: notes,
    sync: SyncRunsMock(),
    dayKey: dayKey,
    now: () => dayKeyToDate(dayKey),
  );
  Get.put<RecoveryController>(controller);
  controller.status.value = status;
  controller.day.value = day;
  if (note != null) {
    controller.dayNotes.value = recoveryNotes(note, dayKey: dayKey);
  }
  return const RecoveryView();
}

void main() {
  screenCaptureTests('day-details/t3-recovery', {
    'high-78': () => _page(_day(), note: recoveryHighNote),
    'low-38': () => _page(_low(), dayKey: '2026-12-03', note: recoveryLowNote),
    'no-score': () => _page(_noScore()),
    'no-metrics': () => _page(_day(readinessStatus: null)),
    'error': () => _page(null, status: LoadStatus.failed),
    'loading': () => _page(null, status: LoadStatus.loading),
  });
}
