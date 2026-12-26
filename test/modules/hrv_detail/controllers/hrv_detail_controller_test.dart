import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/health_sample.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/hrv_detail/controllers/hrv_detail_controller.dart';

import '../../../support/haptics_support.dart';
import '../hrv_detail_test_support.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(TrendPeriod.week);
  });

  group('page states', () {
    test('loading before the first read finishes', () async {
      final fixture = Fixture()..dayCompleter = Completer<DayMetric?>();
      final controller = fixture.put();
      final load = controller.load();
      expect(controller.pageState, HrvDetailPageState.loading);
      fixture.dayCompleter!.complete(dayMetric());
      await load;
      expect(controller.pageState, HrvDetailPageState.loaded);
    });

    test('loaded when the day has a reading', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.loaded);
      expect(controller.hrvMs, 52);
    });

    test('failed when the day read fails', () async {
      final fixture = Fixture()..dayFails = true;
      final controller = fixture.put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.failed);
    });

    test('offline when the phone cannot reach the server', () async {
      final fixture = Fixture()..offline = true;
      final controller = fixture.put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.offline);
      expect(controller.hrvMs, 52);
    });

    test('noReading when the day has no HRV reading', () async {
      final fixture = Fixture()..series = const [];
      fixture.metric = (_) => dayMetric(hrv: null);
      final controller = fixture.put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.noReading);
    });

    test('a failed strip read keeps the loaded page', () async {
      final fixture = Fixture()..stripFail = true;
      final controller = fixture.put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.loaded);
    });

    test('an unserved your-normal route still loads the page', () async {
      final fixture = Fixture()..normalUnserved = true;
      final controller = fixture.put();
      await controller.load();
      expect(controller.pageState, HrvDetailPageState.loaded);
      expect(controller.normal.value, isNull);
      expect(controller.normalLow, isNull);
      expect(controller.normalHigh, isNull);
      expect(controller.hrvMs, 52);
      expect(controller.sevenNightAvg, 51);
    });
  });

  group('night ranges', () {
    test(
      'the hero, normal range, 7-night average and delta are served',
      () async {
        final controller = Fixture().put();
        await controller.load();
        expect(controller.hrvMs, 52);
        expect(controller.normalLow, 44);
        expect(controller.normalHigh, 60);
        expect(controller.sevenNightAvg, 51);
        expect(controller.vsNormal, 2);
      },
    );

    test('related rows read the same day and stay null when absent', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.restingHr, 54);
      expect(controller.recoveryScore, 78);
      expect(controller.sleepScore, 86);

      final empty = Fixture()
        ..metric = (_) =>
            dayMetric(restingHr: null, readiness: null, sleepScore: null);
      final second = empty.put();
      await second.load();
      expect(second.restingHr, isNull);
      expect(second.recoveryScore, isNull);
      expect(second.sleepScore, isNull);
    });

    test('the note reads the Related rows slot', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.note, 'steady all night');
    });

    test(
      'a failed note read keeps the page and leaves the note null',
      () async {
        final fixture = Fixture()..notesFail = true;
        final controller = fixture.put();
        await controller.load();
        expect(controller.note, isNull);
        expect(controller.pageState, HrvDetailPageState.loaded);
      },
    );

    test('savedHoursAgo counts whole hours since the saved stamp', () async {
      final fixture = Fixture()
        ..lastSavedAt = fixedNow().subtract(
          const Duration(hours: 2, minutes: 10),
        );
      final controller = fixture.put();
      await controller.load();
      expect(controller.savedHoursAgo, 2);

      final noStamp = Fixture().put();
      await noStamp.load();
      expect(noStamp.savedHoursAgo, isNull);
    });

    test('the chart keeps the night\'s HRV readings only', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.chart.map((point) => point.value), [40, 50, 60]);
      expect(controller.chartFrom, istAt(23, 0, day: 29));
      expect(controller.chartTo, istAt(23, 10, day: 29));
    });
  });

  group('band rule', () {
    test('a value exactly on a range edge is normal', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.bandFor(44), HrvBand.normal);
      expect(controller.bandFor(60), HrvBand.normal);
    });

    test('below the range is low and above it is high', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.bandFor(43.9), HrvBand.low);
      expect(controller.bandFor(60.1), HrvBand.above);
    });

    test('no value or no usual range has no band', () async {
      final fixture = Fixture()..normal = usual(low: null, high: null);
      final controller = fixture.put();
      await controller.load();
      expect(controller.bandFor(52), isNull);
      expect(controller.bandFor(null), isNull);
    });
  });

  group('strip', () {
    test('seven days end on local today with their served bands', () async {
      final controller = Fixture().put();
      await controller.load();
      expect(controller.stripDayKeys, [
        '2026-11-24',
        '2026-11-25',
        '2026-11-26',
        '2026-11-27',
        '2026-11-28',
        '2026-11-29',
        '2026-11-30',
      ]);
    });

    test('selecting a strip day reloads it and keeps the strip', () async {
      final fixture = Fixture();
      final controller = fixture.put();
      await controller.load();
      await controller.selectDay('2026-11-27');
      expect(controller.selectedDayKey.value, '2026-11-27');
      verify(() => fixture.metrics.fetchDay('2026-11-27')).called(1);
      expect(controller.stripDayKeys.last, todayKey);
    });

    test('a future or invalid day is ignored', () async {
      final fixture = Fixture();
      final controller = fixture.put();
      await controller.load();
      await controller.selectDay('2026-12-01');
      await controller.selectDay('nope');
      expect(controller.selectedDayKey.value, todayKey);
      verify(() => fixture.metrics.fetchDay(todayKey)).called(1);
    });
  });

  group('scrub', () {
    test('startScrub reads the bucket under the instant', () async {
      final controller = Fixture().put();
      await controller.load();
      controller.startScrub(0.55);
      expect(controller.scrubbing, isTrue);
      expect(controller.scrubValue, 55);
      expect(controller.scrubAt, istAt(23, 6, day: 29));
    });

    test('moveScrub follows the finger to another bucket', () async {
      final controller = Fixture().put();
      await controller.load();
      controller.moveScrub(0.1);
      expect(controller.scrubValue, 40);
      controller.moveScrub(0.55);
      expect(controller.scrubValue, 55);
    });

    test('past the last reading clamps to it', () async {
      final controller = Fixture().put();
      await controller.load();
      controller.startScrub(1);
      expect(controller.scrubAtEnd.value, isTrue);
      expect(controller.scrubValue, 60);
      expect(controller.scrubAt, istAt(23, 6, day: 29));
      expect(controller.scrubBucket, isNull);
    });

    test('endScrub returns the hero to the day reading', () async {
      final controller = Fixture().put();
      await controller.load();
      controller.startScrub(0.55);
      expect(controller.readingValue, 55);
      controller.endScrub();
      expect(controller.scrubbing, isFalse);
      expect(controller.readingValue, 52);
    });

    group('across a gap', () {
      // 23:01 and 23:41 on an hour-long night, nothing between.
      Future<HrvDetailController> gappy() async {
        final fixture = Fixture()
          ..useNight(
            startedAt: istAt(23, 0, day: 29),
            endedAt: istAt(23, 59, day: 29),
          )
          ..series = [
            for (final (minute, value) in const [(1, 40.0), (41, 60.0)])
              HealthSample(
                metric: HealthSeries.hrv,
                dayKey: todayKey,
                sampledAt: istAt(23, minute, day: 29),
                value: value,
              ),
          ];
        final controller = fixture.put();
        await controller.load();
        return controller;
      }

      test('a touch reads the nearest measured reading', () async {
        final controller = await gappy();
        controller.startScrub(18 / 59);
        expect(controller.scrubValue, 40);
        expect(controller.scrubAt, istAt(23, 1, day: 29));
        controller.moveScrub(25 / 59);
        expect(controller.scrubValue, 60);
        expect(controller.scrubAt, istAt(23, 41, day: 29));
      });

      test('a touch halfway reads the earlier one', () async {
        final controller = await gappy();
        controller.startScrub(21 / 59);
        expect(controller.scrubAt, istAt(23, 1, day: 29));
      });

      test('a step lands on readings only and stops at the ends', () async {
        final controller = await gappy();
        controller.stepScrub(0);
        expect(controller.scrubValue, 60);
        controller.stepScrub(-1);
        expect(controller.scrubValue, 40);
        controller.stepScrub(-1);
        expect(controller.scrubValue, 40);
      });
    });

    test('a night without samples has nothing to scrub', () async {
      final fixture = Fixture()..series = const [];
      final controller = fixture.put();
      await controller.load();
      controller.startScrub(0.5);
      expect(controller.scrubbing, isFalse);
      expect(controller.scrubValue, isNull);
    });
  });

  group('scrub ticks', () {
    // The first bucket ends halfway through the night.
    const first = 0.1;
    const second = 0.55;

    Future<(Fixture, HrvDetailController, List<String>)> scrubbing() async {
      final felt = recordHaptics();
      final fixture = Fixture();
      final controller = fixture.put();
      await controller.load();
      return (fixture, controller, felt);
    }

    test('each new bucket ticks; start, stay and release do not', () async {
      final (fixture, controller, felt) = await scrubbing();

      controller.startScrub(first);
      controller.moveScrub(0.12);
      expect(felt, isEmpty);

      controller.moveScrub(second);
      controller.moveScrub(0.58);
      expect(felt, [selectionTick]);

      fixture.elapsed = const Duration(seconds: 1);
      controller.moveScrub(1);
      expect(felt, [selectionTick], reason: 'the end is in the last bucket');

      controller.endScrub();
      expect(felt, [selectionTick]);
    });

    test('ticks of one gesture are at least 50 ms apart', () async {
      final (fixture, controller, felt) = await scrubbing();
      controller.startScrub(first);
      controller.moveScrub(second);
      expect(felt, hasLength(1));

      fixture.elapsed = const Duration(milliseconds: 49);
      controller.moveScrub(first);
      expect(felt, hasLength(1));
      controller.moveScrub(second);
      expect(felt, hasLength(1));

      fixture.elapsed = const Duration(milliseconds: 50);
      controller.moveScrub(first);
      expect(felt, [selectionTick, selectionTick]);
    });

    test('the next gesture does not wait for the last one', () async {
      final (_, controller, felt) = await scrubbing();
      controller.startScrub(first);
      controller.moveScrub(second);
      controller.endScrub();

      controller.startScrub(first);
      expect(felt, hasLength(1));
      controller.moveScrub(second);
      expect(felt, hasLength(2));
    });

    test('a night without samples never ticks', () async {
      final felt = recordHaptics();
      final controller = (Fixture()..series = const []).put();
      await controller.load();

      controller.startScrub(first);
      controller.moveScrub(second);

      expect(felt, isEmpty);
    });
  });
}
