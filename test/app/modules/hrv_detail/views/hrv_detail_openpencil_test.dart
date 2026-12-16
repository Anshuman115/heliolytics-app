// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/day_metric.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/trend_metric_summaries.dart';
import 'package:heliolytics/app/data/models/trend_summaries.dart';
import 'package:heliolytics/app/modules/hrv_detail/controllers/hrv_detail_controller.dart';
import 'package:heliolytics/app/modules/hrv_detail/views/hrv_detail_view.dart';

import '../../../core/support/screen_harness.dart';
import '../hrv_detail_test_support.dart';

/// Loads the fixture's day before the page is built, so the capture draws the
/// finished state. Awaiting inside the test body before `pumpWidget` is safe
/// because every read resolves on a completed future.
Widget _loaded(
  Fixture fixture, {
  String? dayKey,
  double? scrubAt,
  bool end = false,
}) {
  final controller = fixture.put(dayKey: dayKey ?? todayKey);
  Get.put<HrvDetailController>(controller);
  unawaited(
    controller.load().then((_) {
      if (scrubAt != null) {
        controller.startScrub(scrubAt);
        controller.moveScrub(end ? 1 : scrubAt);
      }
    }),
  );
  return const HrvDetailView();
}

Widget _screen(Fixture fixture, {String? dayKey}) {
  final controller = fixture.put(dayKey: dayKey ?? todayKey);
  Get.put<HrvDetailController>(controller);
  return const HrvDetailView();
}

/// The night's shape, read from OpenPencil's own line: 22:58 to 06:44, 24 buckets.
const _shape = [
  45.3, 49.2, 50.7, 51.5, 56.1, 56.5, 52.6, 48.7, 46.6, 49.4, 54.0, 58.0,
  60.5, 58.2, 54.6, 51.5, 49.9, 53.2, 56.5, 59.5, 57.6, 54.1, 51.4, 51.6,
];

/// OpenPencil's night: 22:58 to 06:44, drawn as a 5 minute line that ends at 06:44.
/// `bump` lifts the 02:58 reading, which is the value the scrub frames show.
List<HealthSample> _nightReadings({double? bump}) {
  final from = istAt(22, 58, day: 29);
  const nightMins = 466;
  const stepMins = 5;
  HealthSample at(int minutes, double value) => HealthSample(
    metric: HealthSeries.hrv,
    dayKey: todayKey,
    sampledAt: from.add(const Duration(minutes: 1) * minutes),
    value: value,
  );
  final span = nightMins / (_shape.length - 1);
  double shapeAt(int minutes) {
    final pos = (minutes / span).clamp(0.0, _shape.length - 1.0);
    final index = pos.floor().clamp(0, _shape.length - 2);
    final t = pos - index;
    return _shape[index] + (_shape[index + 1] - _shape[index]) * t;
  }

  final readings = <HealthSample>[];
  for (var minutes = 0; minutes < nightMins; minutes += stepMins) {
    final value = minutes == 240 && bump != null ? bump : shapeAt(minutes);
    readings.add(at(minutes, value));
  }
  readings.add(at(nightMins, _shape.last));
  return readings;
}

/// The strip OpenPencil draws: good, fair, good, fair, good, good, good.
List<DayMetric> _strip() => [
  for (final (index, band) in const [
    ReadinessBand.good,
    ReadinessBand.fair,
    ReadinessBand.good,
    ReadinessBand.fair,
    ReadinessBand.good,
    ReadinessBand.good,
    ReadinessBand.good,
  ].indexed)
    dayMetric(
      dayKey: '2026-11-${24 + index}',
      band: band,
    ),
];

/// Frame 00: today, 52 ms inside the usual range.
Fixture _today() {
  final fixture = Fixture()
    ..useNight(
      startedAt: istAt(22, 58, day: 29),
      endedAt: istAt(6, 44),
    )
    ..normal = usual(low: 46, high: 60)
    ..series = _nightReadings()
    ..stripDays = _strip();
  return fixture;
}

/// Frame 01: a past day, 43 ms below the range, plus the past-day note.
Fixture _past() {
  final fixture = _today();
  fixture.metric = (dayKey) => dayMetric(
    hrv: 43,
    restingHr: 58,
    readiness: 66,
    sleepScore: 74,
    band: ReadinessBand.fair,
  );
  fixture.trend = const MetricTrendSummary(
    fromDayKey: '2026-11-21',
    toDayKey: '2026-11-27',
    average: 49,
  );
  fixture.recovery = const RecoveryDaySummary(
    dayKey: '2026-11-27',
    contributors: {'hrv': RecoveryContributor(value: 43, delta: -3)},
  );
  fixture.notes = const DayNotes(
    dayKey: '2026-11-27',
    notes: {HrvDetailController.noteSlot: 'Fri 27 on every screen'},
  );
  return fixture;
}

void main() {
  screenCaptureTests('today/related-rows', {
    '00-related-metrics': () => _screen(_today()),
    '01-strip-changes-day': () => _screen(_past(), dayKey: '2026-11-27'),
    '02-loading-day': () {
      final fixture = _today();
      fixture.dayCompleter = Completer<DayMetric?>();
      return _screen(fixture, dayKey: '2026-11-28');
    },
    '03-no-reading': () {
      final fixture = _today();
      fixture.metric = (dayKey) => dayMetric(
        hrv: null,
        restingHr: null,
        readiness: null,
        sleepScore: null,
      );
      // OpenPencil's no-reading frame carries no delta and no related values.
      fixture.recovery = const RecoveryDaySummary(dayKey: '2026-11-26');
      fixture.series = const [];
      fixture.stripDays = [
        for (final day in _strip())
          day.dayKey == '2026-11-26'
              ? dayMetric(dayKey: day.dayKey, band: null)
              : day,
      ];
      fixture.notes = const DayNotes(
        dayKey: '2026-11-26',
        notes: {HrvDetailController.noteSlot: 'strap off that night'},
      );
      return _screen(fixture, dayKey: '2026-11-26');
    },
    '04-failed-to-load': () {
      final fixture = _today()..dayFails = true;
      return _screen(fixture, dayKey: '2026-11-28');
    },
    '05-offline-saved': () {
      final fixture = _today()
        ..offline = true
        ..lastSavedAt = DateTime.utc(2026, 11, 30, 2, 30);
      return _screen(fixture);
    },
  });

  screenCaptureTests('today/gestures', {
    '02-scrub-a-chart': () => _loaded(
      _today()..series = _nightReadings(bump: 61),
      scrubAt: 0.51,
    ),
    '03-scrubbed-past-end': () => _loaded(_today(), scrubAt: 1, end: true),
  });
}
