// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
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

/// A loaded page whose strap block is still reading, the second OpenPencil row's
/// loading frame. The controller itself only reports loading on a first load.
class _StrapLoadingController extends RecoveryController {
  _StrapLoadingController(
    super.metrics, {
    required super.notes,
    required super.sync,
    super.dayKey,
  });

  @override
  StrapReadState get strapState => StrapReadState.loading;
}

const RecoveryBaseline _baseline = RecoveryBaseline(
  average: 71,
  nightsScored: 26,
);

StrapReadiness _strap(String dayKey) => StrapReadiness(
  dayKey: dayKey,
  score: 91,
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
  int baselineNights = 26,
  List<ReadinessContributor> contributors = const [],
  RecoveryBaseline? baseline = _baseline,
  bool strap = true,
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
          baselineNights: baselineNights,
          contributors: contributors,
        ),
  recoveryBaseline: baseline,
  strapReadiness: strap ? _strap(dayKey) : null,
  hrvRmssd: hrv,
  restingHr: restingHr,
  respRate: respRate,
  sleepMins: sleepMins,
  sleepScore: sleepScore,
);

DayMetric _high({bool strap = true}) => _day(
  strap: strap,
  contributors: const [
    ReadinessContributor(name: 'hrv', value: 52, delta: 6),
    ReadinessContributor(name: 'sleeping_hr', value: 54, delta: -3),
    ReadinessContributor(name: 'resp_rate', value: 14.2, delta: 0.1),
    ReadinessContributor(name: 'sleep', value: 86, delta: 9),
  ],
);

DayMetric _low() => _day(
  dayKey: '2026-12-03',
  readiness: 38,
  band: ReadinessBand.low,
  verdict: Verdict.rest,
  contributors: const [
    ReadinessContributor(name: 'hrv', value: 31, delta: -21),
    ReadinessContributor(name: 'sleeping_hr', value: 62, delta: 8),
    ReadinessContributor(name: 'resp_rate', value: 16.1, delta: 1.4),
    ReadinessContributor(name: 'skin_temp', value: 0.4, delta: 0.6),
    ReadinessContributor(name: 'sleep', value: 58, delta: -18),
  ],
  hrv: 31,
  restingHr: 62,
  respRate: 16.1,
  sleepMins: 359,
);

DayMetric _calibrating() => _day(
  readiness: null,
  band: null,
  verdict: null,
  readinessStatus: ReadinessStatus.calibrating,
  baselineNights: 6,
  baseline: null,
  hrv: 48,
  restingHr: 56,
  respRate: 14.8,
);

DayMetric _noBaseline() => _day(
  readiness: null,
  band: null,
  verdict: null,
  readinessStatus: ReadinessStatus.noBaseline,
  baselineNights: 0,
  baseline: null,
  hrv: 44,
  restingHr: 58,
  respRate: 15,
  sleepMins: 424,
);

DayMetric _noHrv() => _day(
  readiness: null,
  band: null,
  verdict: null,
  readinessStatus: ReadinessStatus.noData,
  baseline: const RecoveryBaseline(average: 71, nightsScored: 30),
  strap: false,
  hrv: null,
  sleepMins: null,
);

/// Builds the page for one OpenPencil frame. The services never answer, so the
/// controller's own first load cannot overwrite the forced state.
Widget _page(
  DayMetric? day, {
  String dayKey = '2026-11-30',
  LoadStatus status = LoadStatus.ready,
  bool showStrap = false,
  bool strapLoading = false,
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
  final controller = strapLoading
      ? _StrapLoadingController(
          service,
          notes: notes,
          sync: SyncRunsMock(),
          dayKey: dayKey,
        )
      : RecoveryController(
          service,
          notes: notes,
          sync: SyncRunsMock(),
          dayKey: dayKey,
        );
  Get.put<RecoveryController>(controller);
  controller.status.value = status;
  controller.day.value = day;
  if (note != null) {
    controller.dayNotes.value = recoveryNotes(note, dayKey: dayKey);
  }
  return RecoveryView(showStrap: showStrap);
}

void main() {
  screenCaptureTests('day-details/t3-recovery', {
    'high-78': () => _page(_high(), note: recoveryHighNote),
    'low-38': () => _page(_low(), dayKey: '2026-12-03', note: recoveryLowNote),
    'calibrating': () => _page(_calibrating()),
    'no-baseline': () => _page(_noBaseline()),
    'no-hrv': () => _page(_noHrv()),
    'no-metrics': () => _page(_day(readinessStatus: null, strap: false)),
    'error': () => _page(null, status: LoadStatus.failed),
    'loading': () => _page(null, status: LoadStatus.loading),
  });

  screenCaptureTests('day-details/recovery-strap-s-read', {
    'both': () => _page(_high(), showStrap: true, note: recoveryHighNote),
    'estimate-only': () => _page(_calibrating(), showStrap: true),
    'none-today': () =>
        _page(_high(strap: false), showStrap: true, note: recoveryHighNote),
    'loading': () => _page(_high(), showStrap: true, strapLoading: true),
  });
}
