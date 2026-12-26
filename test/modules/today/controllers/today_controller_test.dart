import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/utils/stress_zones.dart';
import 'package:heliolytics/data/models/day_bundle.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/steps.dart';
import 'package:heliolytics/data/models/deleted_sleep.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/strap_readiness.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/data/models/strap_battery_status.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/models/wear_segments.dart';
import 'package:heliolytics/data/models/verdict.dart';
import 'package:heliolytics/data/models/your_normal.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';

import '../../../support/display_prefs.dart';
import '../../../support/haptics_support.dart';
import '../today_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });

  group('page states', () {
    test('loading before the first fetch', () {
      final fixture = TodayFixture();
      final controller = fixture.put();

      expect(controller.status.value, LoadStatus.loading);
      expect(controller.state, TodayPageState.loading);
    });

    test('a scored Push day is goodMorning', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.goodMorning);
      expect(controller.readiness, 84);
      expect(controller.verdict, Verdict.push);
      expect(controller.title, 'Mon 30 Nov');
      expect(controller.batteryPercent.value, 84);
    });

    test('a Rest day is offMorning', () async {
      final fixture = TodayFixture()
        ..metric = (dayKey) => dayMetric(dayKey, verdict: Verdict.rest);
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.offMorning);
    });

    test('a Train day is moderate', () async {
      final fixture = TodayFixture()
        ..metric = (dayKey) => dayMetric(dayKey, verdict: Verdict.train);
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.moderate);
    });

    test(
      'a failed request is failedToLoad and keeps the last good day',
      () async {
        final fixture = TodayFixture()
          ..failing = true
          ..newestSaved = savedKey;
        final controller = fixture.put();

        await controller.load();

        expect(controller.status.value, LoadStatus.failed);
        expect(controller.state, TodayPageState.failedToLoad);
        expect(controller.newestSavedShortDay, 'Sat 28');
        expect(controller.day.value, isNull);
      },
    );

    test('offline follows the app-wide saved-copy state', () async {
      final fixture = TodayFixture()..offline = true;
      final controller = fixture.put();

      await controller.load();

      expect(controller.offline, isTrue);

      fixture.connectivity.markNetworkReply();

      expect(controller.offline, isFalse);
    });

    test('a signed-out phone is failedToLoad, not offline', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      when(() => fixture.metrics.fetchDay(any())).thenThrow(
        const ApiException(
          type: ApiFailureType.unauthorized,
          path: '/api/daily-metrics',
        ),
      );

      await controller.load();

      expect(controller.state, TodayPageState.failedToLoad);
      expect(controller.signedOut.value, isTrue);
      expect(controller.offline, isFalse);
    });

    test('a later failure of another kind clears the signed-out state', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      when(() => fixture.metrics.fetchDay(any())).thenThrow(
        const ApiException(
          type: ApiFailureType.unauthorized,
          path: '/api/daily-metrics',
        ),
      );
      await controller.load();
      expect(controller.signedOut.value, isTrue);

      when(() => fixture.metrics.fetchDay(any())).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/daily-metrics',
        ),
      );
      await controller.load();

      expect(controller.signedOut.value, isFalse);
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.day.value, isNull);
      expect(controller.mainSleep, isNotNull);
    });

    test('nothing served for the day is noDataForDay', () async {
      final fixture = TodayFixture()
        ..sleep = null
        ..activities = []
        ..metric = (dayKey) => DayMetric(dayKey: dayKey);
      final controller = fixture.put();

      await controller.load();

      expect(controller.hasDayData, isFalse);
      expect(controller.state, TodayPageState.noDataForDay);
    });

    test('a withheld score is noReadinessScore', () async {
      final fixture = TodayFixture()
        ..metric = (dayKey) => dayMetric(
          dayKey,
          readiness: null,
          status: ReadinessStatus.noData,
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.noReadinessScore);
    });

    test('no night is noSleepSession', () async {
      final fixture = TodayFixture()..sleep = null;
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.noSleepSession);
      expect(controller.sleepScore, isNull);
      expect(controller.mainSleep, isNull);
    });

    test('no activities is noActivities', () async {
      final fixture = TodayFixture()..activities = [];
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.noActivities);
    });

    test('a missing vital is partialSignals', () async {
      final fixture = TodayFixture()
        ..metric = (dayKey) =>
            dayMetric(dayKey, hrv: null, spo2: null, spo2Samples: 0);
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.partialSignals);
      expect(controller.missingVitalCount, 2);
      expect(controller.signalsCount, 3);
    });

    test('an old sync shows the newest saved day as stale', () async {
      final fixture = TodayFixture()
        ..newestSaved = savedKey
        ..lastSyncedAt = fixedNow().subtract(const Duration(days: 2))
        ..cachedBundle = DayBundle(
          day: dayMetric(savedKey),
          sleep: defaultSleep(),
          activities: defaultActivities(),
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.stale);
      expect(controller.day.value?.dayKey, savedKey);
      expect(controller.displayedDayKey, savedKey);
      expect(controller.title, 'Mon 30 Nov');
      expect(controller.displayedShortDay, 'Sat 28');
      expect(controller.notSyncedDays, 2);
      verify(() => fixture.cache.read(savedKey)).called(1);
      verify(() => fixture.notesService.fetchDay(savedKey)).called(1);
    });

    test('stale needs a whole day since the last sync', () async {
      final fixture = TodayFixture()
        ..newestSaved = savedKey
        ..lastSyncedAt = fixedNow().subtract(const Duration(hours: 23));
      final controller = fixture.put();

      await controller.load();

      expect(controller.isStale, isFalse);
      expect(controller.notSyncedDays, 0);
      expect(controller.state, TodayPageState.goodMorning);
    });

    test('stale needs a saved day older than today', () async {
      final fixture = TodayFixture()
        ..newestSaved = todayKey
        ..lastSyncedAt = fixedNow().subtract(const Duration(days: 2));
      final controller = fixture.put();

      await controller.load();

      expect(controller.isStale, isFalse);
      expect(controller.dataDayKey, todayKey);
    });

    test('a past day selected is pastDaySelected and not stale', () async {
      final fixture = TodayFixture()
        ..newestSaved = savedKey
        ..lastSyncedAt = fixedNow().subtract(const Duration(days: 2))
        ..cachedBundle = DayBundle(
          day: dayMetric(savedKey),
          sleep: defaultSleep(),
          activities: defaultActivities(),
        );
      final controller = fixture.put();
      await controller.load();
      expect(controller.state, TodayPageState.stale);

      await controller.selectDay(yesterdayKey);

      expect(controller.isTodaySelected, isFalse);
      expect(controller.isStale, isFalse);
      expect(controller.state, TodayPageState.pastDaySelected);
      expect(controller.title, 'Sun 29 Nov');
    });

    test('the calendar sheet is calendarSheet with a movable month', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();

      controller.openCalendar();

      expect(controller.state, TodayPageState.calendarSheet);
      expect(controller.calendarMonth.value, DateTime.utc(2026, 11));
      expect(controller.canShowNextMonth, isFalse);

      controller.showPreviousMonth();
      expect(controller.calendarMonth.value, DateTime.utc(2026, 10));
      expect(controller.canShowNextMonth, isTrue);

      controller.showNextMonth();
      expect(controller.calendarMonth.value, DateTime.utc(2026, 11));
      controller.showNextMonth();
      expect(controller.calendarMonth.value, DateTime.utc(2026, 11));

      controller.closeCalendar();
      expect(controller.state, TodayPageState.goodMorning);
    });

    test('Bluetooth off opens bluetoothOff and does not sync', () async {
      final fixture = TodayFixture()..bluetooth = BandRadioState.off;
      final controller = fixture.put();
      await controller.load();

      await controller.syncNow();

      expect(controller.state, TodayPageState.bluetoothOff);
      expect(controller.bluetoothPromptOpen.value, isTrue);
      verify(() => fixture.sync.manualSync()).called(1);
      verifyNever(() => fixture.sync.connect());

      controller.dismissBluetoothPrompt();
      verify(() => fixture.sync.cancelManualResume()).called(1);
      expect(controller.state, TodayPageState.goodMorning);
    });

    test('a cold start with Bluetooth off says so once', () async {
      final fixture = TodayFixture()..bluetooth = BandRadioState.off;
      when(() => fixture.auth.hasKey()).thenAnswer((_) async => true);
      when(() => fixture.auth.hasMac()).thenAnswer((_) async => true);
      final controller = fixture.put();

      await controller.load();
      expect(controller.state, TodayPageState.bluetoothOff);
      expect(controller.bluetoothPromptOpen.value, isTrue);

      controller.dismissBluetoothPrompt();
      await controller.load();
      expect(controller.state, TodayPageState.goodMorning);
      expect(controller.bluetoothPromptOpen.value, isFalse);
    });

    test('the body card loading is bodySectionLoading', () async {
      final fixture = TodayFixture()..bodyCompleter = Completer<YourNormal>();
      final controller = fixture.put();

      final pending = controller.load();
      await pumpEventQueue();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.bodyStatus.value, TodayBodyStatus.loading);
      expect(controller.state, TodayPageState.bodySectionLoading);

      fixture.bodyCompleter!.complete(defaultNormal());
      await pending;

      expect(controller.state, TodayPageState.goodMorning);
    });

    test('retryFailed reads the lost history once', () async {
      final fixture = TodayFixture()..historyFail = true;
      final controller = fixture.put();
      await controller.load();
      expect(controller.history, isEmpty);

      fixture.historyFail = false;
      final before = controller.loadCount.value;
      await controller.retryFailed();
      expect(controller.history, isNotEmpty);
      await controller.retryFailed();
      expect(controller.loadCount.value, before + 1);
    });

    test('a failed body card is bodySectionError and retries alone', () async {
      final fixture = TodayFixture()..bodyFail = true;
      final controller = fixture.put();

      await controller.load();

      expect(controller.bodyStatus.value, TodayBodyStatus.failed);
      expect(controller.state, TodayPageState.bodySectionError);
      expect(controller.day.value?.readiness, 84);

      fixture.bodyFail = false;
      await controller.retryBody();

      expect(controller.bodyStatus.value, TodayBodyStatus.ready);
      expect(controller.state, TodayPageState.goodMorning);
    });
  });

  group('controller rules', () {
    test('signals counts the strap parts with a value', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();

      expect(controller.signalsCount, 4);

      final missingFixture = TodayFixture()
        ..metric = (dayKey) => dayMetric(
          dayKey,
          strap: const StrapReadiness(
            dayKey: todayKey,
            score: 84,
            components: StrapReadinessComponents(
              skinTemp: 99,
              restingHr: 90,
              breathing: 100,
            ),
          ),
        );
      final missing = missingFixture.put();
      await missing.load();

      expect(missing.signalsCount, 3);
    });

    test('the body caption is in range, N off, or N missing', () async {
      final normalFixture = TodayFixture();
      final normal = normalFixture.put();
      await normal.load();
      expect(normal.bodySummary, TodayBodySummary.inRange);
      expect(normal.offVitalCount, 0);
      expect(normal.missingVitalCount, 0);

      final offFixture = TodayFixture()
        ..metric = (dayKey) => dayMetric(dayKey, hrv: 31, restingHr: 62);
      final off = offFixture.put();
      await off.load();
      expect(off.offVitalCount, 2);
      expect(off.bodySummary, TodayBodySummary.off);

      final missingFixture = TodayFixture()
        ..metric = (dayKey) => dayMetric(dayKey, hrv: null, restingHr: 62);
      final missing = missingFixture.put();
      await missing.load();
      expect(missing.missingVitalCount, 1);
      expect(missing.offVitalCount, 1);
      // The known high reading is not hidden by the missing one.
      expect(missing.bodySummary, TodayBodySummary.off);

      final incomplete = (TodayFixture()
            ..metric = (dayKey) => dayMetric(dayKey, hrv: null))
          .put();
      await incomplete.load();
      expect(incomplete.bodySummary, TodayBodySummary.missing);
    });

    test('a reading without its band waits for a baseline', () async {
      Map<TodayVital, TodayVitalStatus> statuses(TodayController c) => {
        for (final read in c.vitals) read.vital: read.status,
      };

      final none = (TodayFixture()
            ..normal = const YourNormal(
              dayKey: todayKey,
              baseline: YourNormalBaseline(nights: 2, of: 30),
              signals: [],
            ))
          .put();
      await none.load();
      expect(statuses(none)[TodayVital.hrv], TodayVitalStatus.baseline);
      // SpO2 has no personal band, so it neither waits for one nor is judged.
      expect(statuses(none)[TodayVital.spo2], TodayVitalStatus.within);
      expect(none.missingVitalCount, 0);
      expect(none.bodySummary, TodayBodySummary.baseline);

      final one = (TodayFixture()
            ..normal = const YourNormal(
              dayKey: todayKey,
              baseline: YourNormalBaseline(nights: 4, of: 30),
              signals: [
                YourNormalSignal(id: 'rhr', today: 62, low: 49, high: 58),
              ],
            )
            ..metric = (dayKey) => dayMetric(dayKey, restingHr: 62))
          .put();
      await one.load();
      expect(statuses(one)[TodayVital.rhr], TodayVitalStatus.high);
      expect(statuses(one)[TodayVital.hrv], TodayVitalStatus.baseline);
      expect(one.bodySummary, TodayBodySummary.off);
    });

    test('the vitals are formatted in OpenPencil order', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();

      expect(
        controller.vitals.map((vital) => vital.vital).toList(),
        TodayVital.values,
      );
      expect(controller.vitals.map((vital) => vital.value).toList(), [
        '52',
        '54',
        '+0.1',
        '14.2',
        '97',
      ]);
      expect(
        controller.vitals.every(
          (vital) => vital.status == TodayVitalStatus.within,
        ),
        isTrue,
      );
    });

    test('29 dots end on the shown day and keep missing days null', () async {
      final fixture = TodayFixture()
        ..metric = (dayKey) => dayKey == todayKey
            ? defaultDayMetric(dayKey)
            : DayMetric(dayKey: dayKey);
      final controller = fixture.put();

      await controller.load();

      expect(controller.dots, hasLength(TodayController.dotCount));
      expect(TodayController.dotCount, 29);
      expect(controller.dots.first, isNull);
      expect(controller.dots.last, bandFor(todayKey));
    });

    test(
      'the stress strip slices 14 hours ending at the latest reading',
      () async {
        const values = <double>[
          35,
          40,
          30,
          45,
          60,
          75,
          55,
          45,
          65,
          90,
          70,
          50,
          40,
          35,
        ];
        final fixture = TodayFixture()
          ..stress = StressDaySummary(
            dayKey: todayKey,
            average: 55,
            latestAt: DateTime.utc(2026, 11, 30, 16),
            hours: [
              for (var hour = 0; hour < 24; hour++)
                StressHourPoint(
                  hour: hour,
                  value: hour >= 8 && hour < 22 ? values[hour - 8] : null,
                ),
            ],
          );
        final controller = fixture.put();

        await controller.load();

        final bars = controller.stressBars;
        expect(bars, hasLength(TodayController.stressBarCount));
        expect(bars.first.value, 35);
        expect(bars.first.zone, StressZone.low);
        expect(bars[1].zone, StressZone.medium);
        expect(bars[9].zone, StressZone.high);
        expect(bars.last.value, 35);
      },
    );

    test('an hour with no reading is an empty bar', () async {
      final fixture = TodayFixture()
        ..stress = StressDaySummary(
          dayKey: todayKey,
          average: 32,
          latestAt: fixedNow(),
          hours: const [StressHourPoint(hour: 4, value: 55)],
        );
      final controller = fixture.put();

      await controller.load();

      final bars = controller.stressBars;
      expect(bars, hasLength(TodayController.stressBarCount));
      expect(bars.where((bar) => !bar.isEmpty), hasLength(1));
      expect(bars[7].value, 55);
      expect(bars.last.isEmpty, isTrue);
    });

    test('a failed stress read empties the strip and keeps the page', () async {
      final fixture = TodayFixture()..stressFail = true;
      final controller = fixture.put();

      await controller.load();

      expect(controller.stressDay.value, isNull);
      expect(controller.stressBars, hasLength(TodayController.stressBarCount));
      expect(controller.stressBars.every((bar) => bar.isEmpty), isTrue);
      expect(controller.state, TodayPageState.goodMorning);
    });

    test('7 step bars end on the shown day', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();

      await controller.load();

      expect(controller.stepBars, hasLength(TodayController.stepDayCount));
      expect(
        controller.stepBars.last,
        controller.history
            .firstWhere((day) => day.dayKey == controller.displayedDayKey)
            .steps,
      );
    });

    test('not synced days count whole days', () async {
      final fixture = TodayFixture()
        ..lastSyncedAt = fixedNow().subtract(const Duration(days: 2, hours: 5));
      final controller = fixture.put();

      await controller.load();

      expect(controller.notSyncedDays, 2);
    });

    test('day calories never fall back to workout calories', () async {
      final fixture = TodayFixture()
        ..metric = (dayKey) =>
            dayMetric(dayKey, dayCaloriesKcal: null, workoutCalories: 900);
      final controller = fixture.put();

      await controller.load();

      expect(controller.dayCaloriesKcal, isNull);
    });

    test('stress reads its served zone', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();
      expect(controller.stressZone, StressZone.low);

      final highFixture = TodayFixture()
        ..metric = (dayKey) => dayMetric(dayKey, stressAvg: 90);
      final high = highFixture.put();
      await high.load();
      expect(high.stressZone, StressZone.high);
    });

    test('activities are oldest first', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();

      await controller.load();

      expect(controller.activities.first.sportName, 'Running');
      expect(controller.activities.last.sportName, 'Walking');
    });

    test('the hand note reads the row slot', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();

      await controller.load();

      expect(controller.note, 'you today');
      verify(() => fixture.notesService.fetchDay(todayKey)).called(1);
    });

    test(
      'a failed notes fetch leaves the note null and the page loaded',
      () async {
        final fixture = TodayFixture()..notesFail = true;
        final controller = fixture.put();

        await controller.load();

        expect(controller.note, isNull);
        expect(controller.status.value, LoadStatus.ready);
        expect(controller.state, TodayPageState.goodMorning);
      },
    );

    test('a failed history read keeps the loaded page', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      when(
        () => fixture.metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).thenAnswer((_) async {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/daily-metrics',
        );
      });

      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.history, isEmpty);
      expect(controller.state, TodayPageState.goodMorning);
    });

    test('a failed sleep request keeps the rest of the page', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      when(() => fixture.sleepService.fetchDay(any())).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep',
        ),
      );

      await controller.load();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.day.value?.hrvRmssd, 52);
      expect(controller.mainSleep, isNull);
      expect(controller.state, isNot(TodayPageState.failedToLoad));
    });

    test('a future day cannot be selected', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();
      clearInteractions(fixture.metrics);

      await controller.selectDay(shiftDayKey(todayKey, 1));

      expect(controller.selectedDayKey.value, todayKey);
      verifyNever(
        () => fixture.metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      );
    });

    test('goToToday returns from a past day', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();
      await controller.selectDay(yesterdayKey);
      expect(controller.isTodaySelected, isFalse);

      await controller.goToToday();

      expect(controller.selectedDayKey.value, todayKey);
      expect(controller.state, TodayPageState.goodMorning);
    });

    test('Bluetooth on syncs and reloads an accepted upload', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      when(
        () => fixture.sync.manualSync(),
      ).thenAnswer((_) async => const SyncAccepted(storedRows: 1));
      await controller.load();
      clearInteractions(fixture.sync);
      clearInteractions(fixture.metrics);

      await controller.syncNow();

      verify(() => fixture.sync.manualSync()).called(1);
      verify(
        () => fixture.metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).called(1);
    });

    test(
      'Turn on Bluetooth hands the whole request to the sync service',
      () async {
        final fixture = TodayFixture()
          ..radio = StreamController<BandRadioState>();
        final controller = fixture.put();
        await controller.load();
        clearInteractions(fixture.sync);

        await controller.turnBluetoothOn();
        fixture.radio!.add(BandRadioState.ready);
        await pumpEventQueue();

        expect(controller.bluetoothPromptOpen.value, isFalse);
        expect(controller.bluetoothState.value, BandRadioState.ready);
        verify(() => fixture.sync.turnBluetoothOnAndSync()).called(1);
        verifyNever(() => fixture.band.turnBluetoothOn());
        verifyNever(() => fixture.sync.manualSync());

        await fixture.radio!.close();
      },
    );
  });

  group('sleep changes', () {
    test('a sleep change drops the cached day and reloads it', () async {
      final fixture = TodayFixture()
        ..sleepChanges = StreamController<String>.broadcast();
      addTearDown(fixture.sleepChanges!.close);
      final controller = fixture.put()..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();
      clearInteractions(fixture.sleepService);
      clearInteractions(fixture.cache);

      fixture.sleepChanges!.add(todayKey);
      await pumpEventQueue();

      verify(() => fixture.cache.delete(todayKey)).called(1);
      verify(() => fixture.sleepService.fetchDay(todayKey)).called(1);
    });

    test('a sleep change for another day is ignored', () async {
      final fixture = TodayFixture()
        ..sleepChanges = StreamController<String>.broadcast();
      addTearDown(fixture.sleepChanges!.close);
      final controller = fixture.put()..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();
      clearInteractions(fixture.sleepService);
      clearInteractions(fixture.cache);

      fixture.sleepChanges!.add(shiftDayKey(todayKey, -40));
      await pumpEventQueue();

      verifyNever(() => fixture.cache.delete(any()));
      verifyNever(() => fixture.sleepService.fetchDay(any()));
    });

    test('a plan change reloads the day and its plan', () async {
      final fixture = TodayFixture()
        ..sleepChanges = StreamController<String>.broadcast();
      addTearDown(fixture.sleepChanges!.close);
      final controller = fixture.put()..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();
      clearInteractions(fixture.sleepService);

      fixture.sleepChanges!.add(todayKey);
      await pumpEventQueue();

      verify(() => fixture.sleepService.fetchPlan()).called(1);
    });

    test('closing Today cancels its sleep subscription', () async {
      final fixture = TodayFixture()
        ..sleepChanges = StreamController<String>.broadcast();
      addTearDown(fixture.sleepChanges!.close);
      final controller = fixture.put()..onInit();
      await pumpEventQueue();
      expect(fixture.sleepChanges!.hasListener, isTrue);

      controller.onClose();

      expect(fixture.sleepChanges!.hasListener, isFalse);
    });
  });

  group('confirmed edits', () {
    TodayController listening(TodayFixture fixture) {
      final controller = fixture.put()..onInit();
      addTearDown(controller.onClose);
      return controller;
    }

    test('a workout change drops the saved day and reads it once', () async {
      final fixture = TodayFixture()
        ..activityChanges = StreamController<String>.broadcast();
      addTearDown(fixture.activityChanges!.close);
      final controller = listening(fixture);
      await pumpEventQueue();
      clearInteractions(fixture.cache);
      clearInteractions(fixture.activitiesService);
      clearInteractions(fixture.metrics);

      fixture.activityChanges!.add(todayKey);
      await pumpEventQueue();

      verify(() => fixture.cache.delete(todayKey)).called(1);
      verify(() => fixture.activitiesService.fetchDay(todayKey)).called(1);
      verify(
        () => fixture.metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).called(1);
      expect(controller.status.value, LoadStatus.ready);
    });

    test('a workout change on a dotted day refreshes its range', () async {
      final fixture = TodayFixture()
        ..activityChanges = StreamController<String>.broadcast();
      addTearDown(fixture.activityChanges!.close);
      listening(fixture);
      await pumpEventQueue();
      clearInteractions(fixture.cache);
      clearInteractions(fixture.activitiesService);
      clearInteractions(fixture.metrics);

      fixture.activityChanges!.add(yesterdayKey);
      await pumpEventQueue();

      verify(() => fixture.cache.delete(yesterdayKey)).called(1);
      verify(
        () => fixture.metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).called(1);
    });

    test('a workout change outside the page is ignored', () async {
      final fixture = TodayFixture()
        ..activityChanges = StreamController<String>.broadcast();
      addTearDown(fixture.activityChanges!.close);
      listening(fixture);
      await pumpEventQueue();
      clearInteractions(fixture.cache);
      clearInteractions(fixture.activitiesService);
      clearInteractions(fixture.metrics);

      fixture.activityChanges!.add(shiftDayKey(todayKey, -40));
      await pumpEventQueue();

      verifyNever(() => fixture.cache.delete(any()));
      verifyNever(() => fixture.activitiesService.fetchDay(any()));
      verifyNever(
        () => fixture.metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      );
    });

    test('a profile edit reloads the page once for a burst', () async {
      final fixture = TodayFixture()
        ..profileChanges = StreamController<void>.broadcast();
      addTearDown(fixture.profileChanges!.close);
      listening(fixture);
      await pumpEventQueue();
      clearInteractions(fixture.metrics);

      fixture.profileChanges!
        ..add(null)
        ..add(null);
      await pumpEventQueue();

      verify(
        () => fixture.metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).called(1);
    });

    test('a check-in edit for today reloads the page once', () async {
      final fixture = TodayFixture()
        ..checkInChanges = StreamController<String>.broadcast();
      addTearDown(fixture.checkInChanges!.close);
      listening(fixture);
      await pumpEventQueue();
      clearInteractions(fixture.metrics);
      clearInteractions(fixture.cache);

      fixture.checkInChanges!.add(todayKey);
      await pumpEventQueue();

      verify(() => fixture.cache.delete(todayKey)).called(1);
      verify(
        () => fixture.metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).called(1);
    });

    test('a confirmed sleep deletion clears the saved values', () async {
      final saved = DayBundle(
        day: dayMetric(savedKey, hrv: 45),
        sleep: defaultSleep(),
        activities: defaultActivities(),
      );
      final fixture = TodayFixture()
        ..initialDayKey = savedKey
        ..cachedBundles = {savedKey: saved}
        ..sleepChanges = StreamController<String>.broadcast();
      addTearDown(fixture.sleepChanges!.close);
      final controller = listening(fixture);
      await pumpEventQueue();
      expect(controller.day.value?.hrvRmssd, 45);
      expect(controller.mainSleep, isNotNull);

      // The server confirmed the deletion: the night is gone and the saved
      // day must not answer for it again.
      fixture
        ..sleep = null
        ..cachedBundles = {};
      clearInteractions(fixture.cache);
      clearInteractions(fixture.sleepService);

      fixture.sleepChanges!.add(savedKey);
      await pumpEventQueue();

      verify(() => fixture.cache.delete(savedKey)).called(1);
      verify(() => fixture.sleepService.fetchDay(savedKey)).called(1);
      expect(controller.mainSleep, isNull);
      expect(controller.sleepDeleted, isFalse);
      expect(controller.day.value?.hrvRmssd, 52);
    });

    test(
      'a check-in edit for a day the page does not draw is ignored',
      () async {
        final fixture = TodayFixture()
          ..checkInChanges = StreamController<String>.broadcast();
        addTearDown(fixture.checkInChanges!.close);
        listening(fixture);
        await pumpEventQueue();
        clearInteractions(fixture.metrics);
        clearInteractions(fixture.cache);

        fixture.checkInChanges!.add(shiftDayKey(todayKey, -40));
        await pumpEventQueue();

        verifyNever(() => fixture.cache.delete(any()));
        verifyNever(() => fixture.metrics.fetchDay(any()));
      },
    );
  });

  group('deleted sleep', () {
    DeletedSleep deletedItem({
      String? dayKey = todayKey,
      bool nap = false,
      DateTime? restoreUntil,
    }) => DeletedSleep(
      id: 'sleep-1',
      deletedAt: istAt(9, 0),
      restoreUntil: restoreUntil ?? istAt(9, 0, month: 12, day: 7),
      dayKey: dayKey,
      nap: nap,
    );

    test('a day with no main sleep and a deleted one reads deleted', () async {
      final fixture = TodayFixture()
        ..sleep = const SleepDay(dayKey: todayKey)
        ..deleted = DeletedSleepList(count: 1, items: [deletedItem()]);
      final controller = fixture.put();

      await controller.load();

      expect(controller.mainSleep, isNull);
      expect(controller.sleepDeleted, isTrue);
    });

    test('a night that truly has no data is not deleted', () async {
      final fixture = TodayFixture()
        ..sleep = const SleepDay(dayKey: todayKey)
        ..deleted = DeletedSleepList(
          count: 3,
          items: [
            deletedItem(dayKey: yesterdayKey),
            deletedItem(nap: true),
            deletedItem(restoreUntil: istAt(9, 0, day: 29)),
          ],
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.sleepDeleted, isFalse);
    });

    test('a day with a main sleep never reads the deleted list', () async {
      final fixture = TodayFixture()
        ..deleted = DeletedSleepList(count: 1, items: [deletedItem()]);
      final controller = fixture.put();

      await controller.load();

      expect(controller.sleepDeleted, isFalse);
      verifyNever(() => fixture.sleepService.fetchDeleted());
    });
  });

  group('evening and edges', () {
    test('21:35 is 35 minutes before the wind down', () async {
      final fixture = TodayFixture()..now = istAt(21, 35);
      final controller = fixture.put();

      await controller.load();

      expect(controller.isEvening, isTrue);
      expect(controller.eveningPhase, TodayEveningPhase.windDownSoon);
      expect(controller.minutesToWindDown, 35);
      expect(controller.windDownTime, '22:10');
      expect(controller.bedtime, '22:45');
      expect(controller.windDownProgress, 0);
      expect(controller.state, TodayPageState.eveningWindDownSoon);
      verify(() => fixture.sleepService.fetchPlan()).called(1);
    });

    test('22:20 is wind down now with the bar part way', () async {
      final fixture = TodayFixture()..now = istAt(22, 20);
      final controller = fixture.put();

      await controller.load();

      expect(controller.eveningPhase, TodayEveningPhase.windDownNow);
      expect(controller.minutesToWindDown, 0);
      expect(controller.windDownProgress, closeTo(10 / 35, 1e-9));
      expect(controller.state, TodayPageState.eveningWindDownNow);
    });

    test('the evening runs to 01:45 the next day', () async {
      final fixture = TodayFixture()
        ..now = istAt(1, 30, month: 12, day: 1)
        ..initialDayKey = '2026-12-01';
      final controller = fixture.put();

      await controller.load();

      expect(controller.isTodaySelected, isTrue);
      expect(controller.eveningPhase, TodayEveningPhase.windDownNow);
      expect(controller.state, TodayPageState.eveningWindDownNow);
    });

    test('02:00 is the morning layout again', () async {
      final fixture = TodayFixture()
        ..now = istAt(2, 0, month: 12, day: 1)
        ..initialDayKey = '2026-12-01';
      final controller = fixture.put();

      await controller.load();

      expect(controller.isEvening, isFalse);
      expect(controller.eveningPhase, isNull);
      expect(controller.state, TodayPageState.goodMorning);
    });

    test('18:30 with an earlier plan is wind down soon', () async {
      final fixture = TodayFixture()
        ..plan = const SleepPlan(windDownLeadMin: 30, bedtime: '21:45')
        ..now = istAt(18, 30);
      final controller = fixture.put();

      await controller.load();

      expect(controller.eveningPhase, TodayEveningPhase.windDownSoon);
      expect(controller.minutesToWindDown, 165);
      expect(controller.windDownTime, '21:15');
    });

    test('a plan with no saved lead uses the default lead', () async {
      final fixture = TodayFixture()
        ..plan = const SleepPlan(bedtime: '23:15')
        ..now = istAt(23, 10)
        ..metric = (dayKey) => dayMetric(dayKey, sleepDebtMin: 46);
      final controller = fixture.put();

      await controller.load();

      expect(SleepPlan.defaultWindDownLeadMin, 45);
      expect(controller.windDownTime, '22:30');
      expect(controller.eveningPhase, TodayEveningPhase.windDownNow);
      expect(controller.state, TodayPageState.eveningWindDownNow);
      expect(controller.bedtime, '23:15');
      expect(controller.sleepDebtMin, 46);
    });

    test('18:00 with the same plan is the morning layout', () async {
      final fixture = TodayFixture()
        ..plan = const SleepPlan(windDownLeadMin: 30, bedtime: '21:45')
        ..now = istAt(18, 0);
      final controller = fixture.put();

      await controller.load();

      expect(controller.isEvening, isFalse);
      expect(controller.state, TodayPageState.goodMorning);
    });

    test('no plan keeps the morning layout all day', () async {
      final fixture = TodayFixture()
        ..plan = const SleepPlan(sleepNeedMin: 480)
        ..now = istAt(21, 35);
      final controller = fixture.put();

      await controller.load();

      expect(controller.sleepPlan!.isSet, isFalse);
      expect(controller.isEvening, isFalse);
      expect(controller.state, TodayPageState.goodMorning);
    });

    test('a past day selected is never evening', () async {
      final fixture = TodayFixture()
        ..now = istAt(21, 35)
        ..initialDayKey = yesterdayKey;
      final controller = fixture.put();

      await controller.load();

      expect(controller.isEvening, isFalse);
      expect(controller.state, TodayPageState.pastDaySelected);
    });

    test('a failed plan read leaves the morning layout', () async {
      final fixture = TodayFixture()
        ..planFail = true
        ..now = istAt(21, 35);
      final controller = fixture.put();

      await controller.load();

      expect(controller.sleepPlan, isNull);
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.state, TodayPageState.goodMorning);
    });

    test('the reminder chip reads the phone switch, off by default', () {
      final off = TodayFixture();
      expect(off.put().reminderOn, isFalse);

      final on = TodayFixture()..reminderOn = true;
      expect(on.put().reminderOn, isTrue);
    });

    test('battery low at 20 percent or less', () async {
      final low = TodayFixture()..battery = 20;
      await low.put().load();

      expect(low.controller.batteryLow, isTrue);
      expect(low.controller.state, TodayPageState.batteryLow);

      final ok = TodayFixture()..battery = 21;
      await ok.put().load();

      expect(ok.controller.batteryLow, isFalse);
      expect(ok.controller.state, TodayPageState.goodMorning);
    });

    test('offline draws the edges banner over the saved data', () async {
      final fixture = TodayFixture()..offline = true;
      final controller = fixture.put();

      await controller.load();

      expect(controller.offline, isTrue);
      expect(controller.state, TodayPageState.offline);
    });

    test('offline wins over low battery', () async {
      final fixture = TodayFixture()
        ..offline = true
        ..battery = 15;
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.offline);
    });

    test('the evening layout draws while the day is still loading', () async {
      final fixture = TodayFixture()
        ..now = istAt(21, 35)
        ..pending = true;
      final controller = fixture.put();

      unawaited(controller.load());
      await pumpEventQueue();

      expect(controller.status.value, LoadStatus.loading);
      expect(controller.isEvening, isTrue);
      expect(controller.state, TodayPageState.loading);
    });

    test('the evening layout stays up during a reload', () async {
      final fixture = TodayFixture()..now = istAt(21, 35);
      final controller = fixture.put();
      await controller.load();

      fixture
        ..pending = true
        ..planCompleter = Completer<SleepPlan>();
      unawaited(controller.load());
      await pumpEventQueue();

      // The same loaded day keeps its confirmed values while it refreshes, so
      // the evening layout never drops to loading.
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.isEvening, isTrue);
      expect(controller.state, isNot(TodayPageState.loading));
    });

    test('a failed day keeps the evening layout', () async {
      final fixture = TodayFixture()
        ..now = istAt(21, 35)
        ..failing = true;
      final controller = fixture.put();

      await controller.load();

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.state, TodayPageState.failedToLoad);
      expect(controller.baseState, TodayPageState.failedToLoad);
      expect(controller.isEvening, isTrue);
    });

    test('a day with no data keeps the evening layout', () async {
      final fixture = TodayFixture()
        ..now = istAt(21, 35)
        ..metric = ((key) => DayMetric(dayKey: key))
        ..sleep = null
        ..activities = [];
      final controller = fixture.put();

      await controller.load();

      expect(controller.hasDayData, isFalse);
      expect(controller.state, TodayPageState.noDataForDay);
      expect(controller.isEvening, isTrue);
    });

    test('an offline evening with no day data is offline', () async {
      final fixture = TodayFixture()
        ..now = istAt(21, 35)
        ..offline = true
        ..metric = ((key) => DayMetric(dayKey: key))
        ..sleep = null
        ..activities = [];
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.offline);
      expect(controller.baseState, TodayPageState.noDataForDay);
      expect(controller.bedtime, '22:45');
    });

    test('an offline morning with no day data is noDataForDay', () async {
      final fixture = TodayFixture()
        ..offline = true
        ..metric = ((key) => DayMetric(dayKey: key))
        ..sleep = null
        ..activities = [];
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.noDataForDay);
    });

    test('low battery wins over the evening layout', () async {
      final fixture = TodayFixture()
        ..now = istAt(21, 35)
        ..battery = 15;
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.batteryLow);
    });

    test('the base state leaves the phone banners out', () async {
      final low = TodayFixture()..battery = 15;
      final lowController = low.put();

      await lowController.load();

      expect(lowController.state, TodayPageState.batteryLow);
      expect(lowController.baseState, TodayPageState.goodMorning);

      final offlineFixture = TodayFixture()..offline = true;
      final savedController = offlineFixture.put();

      await savedController.load();

      expect(savedController.state, TodayPageState.offline);
      expect(savedController.baseState, TodayPageState.goodMorning);
    });

    test('the evening reads the served sleep debt', () async {
      final fixture = TodayFixture()
        ..metric = (dayKey) => dayMetric(dayKey, sleepDebtMin: 115);
      final controller = fixture.put();

      await controller.load();

      expect(controller.sleepDebtMin, 115);
    });

    test('the wake count comes from the stage timeline', () async {
      SleepStagePoint stage(int type) => SleepStagePoint(
        start: DateTime.utc(2026, 11, 29, 17),
        end: DateTime.utc(2026, 11, 29, 17, 10),
        type: type,
      );
      final fixture = TodayFixture()
        ..sleep = SleepDay(
          dayKey: todayKey,
          main: SleepSession(
            startedAt: DateTime.utc(2026, 11, 29, 17),
            endedAt: DateTime.utc(2026, 11, 30, 1, 14),
            score: 86,
            totalMins: 466,
            deepMins: 90,
            remMins: 110,
            lightMins: 258,
            wakeMins: 8,
            stagesTruncated: false,
            stages: [stage(4), stage(7), stage(4), stage(7), stage(4)],
          ),
          naps: const [],
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.wakeCount, 2);
    });

    test('a truncated stage timeline has no wake count', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();

      await controller.load();

      expect(controller.mainSleep!.stages, isEmpty);
      expect(controller.wakeCount, isNull);
    });
  });

  group('gestures', () {
    test('the previous day loads and the next day returns to today', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();

      await controller.showPreviousDay();
      expect(controller.selectedDayKey.value, yesterdayKey);
      expect(controller.isTodaySelected, isFalse);

      await controller.showNextDay();
      expect(controller.selectedDayKey.value, todayKey);
      expect(controller.isTodaySelected, isTrue);
    });

    test('the next day stops at today', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();

      await controller.showNextDay();

      expect(controller.selectedDayKey.value, todayKey);
      verify(() => fixture.metrics.fetchDay(todayKey)).called(1);
    });

    test('a pull starts the strip sync and reloads the day', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      when(
        () => fixture.sync.manualSync(),
      ).thenAnswer((_) async => const SyncAccepted(storedRows: 1));
      await controller.load();

      await controller.pullToSync();

      expect(controller.bluetoothState.value, BandRadioState.ready);
      verify(() => fixture.sync.manualSync()).called(1);
      verify(() => fixture.metrics.fetchDay(todayKey)).called(2);
    });

    test('the run snapshot names the kind and its confirmed pages', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();
      when(() => fixture.sync.run).thenReturn(
        Rx(
          const SyncRunSnapshot(
            phase: SyncPhase.fetching,
            progressPct: 14,
            kind: SyncKind.workouts,
            kindPosition: 3,
            kindTotal: 16,
            pages: 12,
            bytes: 1153433,
          ),
        ),
      );

      expect(controller.syncRun.kind, SyncKind.workouts);
      expect(controller.syncRun.kindPosition, 3);
      expect(controller.syncRun.kindTotal, 16);
      expect(controller.syncRun.pages, 12);
      expect(controller.syncRun.bytes, 1153433);
    });

    test('dots are the kind position of the total, leading and rounded down',
        () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();

      void at(int position) => when(() => fixture.sync.run).thenReturn(
        Rx(SyncRunSnapshot(kindPosition: position, kindTotal: 16)),
      );

      at(2);
      expect(controller.syncDots, 1);
      at(4);
      expect(controller.syncDots, 2);
      at(16);
      expect(controller.syncDots, 10);
      when(
        () => fixture.sync.run,
      ).thenReturn(Rx(const SyncRunSnapshot(progressPct: 61)));
      expect(controller.syncDots, 0);
    });

    test('an unreachable or lost strap is out of range', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();
      when(
        () => fixture.sync.run,
      ).thenReturn(Rx(const SyncRunSnapshot(outcome: SyncFailed('stopped'))));

      when(() => fixture.band.snapshot).thenReturn(
        Rx(const BandSessionSnapshot(failure: BandFailure.unreachable)),
      );
      expect(controller.syncFailed, TodaySyncFailure.outOfRange);

      when(() => fixture.band.snapshot).thenReturn(
        Rx(const BandSessionSnapshot(failure: BandFailure.linkLost)),
      );
      expect(controller.syncFailed, TodaySyncFailure.outOfRange);
    });

    test('every other failure is other', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();
      when(
        () => fixture.sync.run,
      ).thenReturn(Rx(const SyncRunSnapshot(outcome: SyncFailed('stopped'))));

      when(() => fixture.band.snapshot).thenReturn(
        Rx(const BandSessionSnapshot(failure: BandFailure.bluetoothOff)),
      );
      expect(controller.syncFailed, TodaySyncFailure.other);

      when(
        () => fixture.band.snapshot,
      ).thenReturn(Rx(const BandSessionSnapshot()));
      expect(controller.syncFailed, TodaySyncFailure.other);
    });

    test('a run that did not fail has no reason', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();
      expect(controller.syncFailed, isNull);

      when(
        () => fixture.sync.run,
      ).thenReturn(Rx(const SyncRunSnapshot(outcome: SyncAccepted())));
      expect(controller.syncFailed, isNull);
    });

    test('retry runs the same sync entry again', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();

      await controller.pullToSync();
      verify(() => fixture.sync.manualSync()).called(1);

      await controller.retrySync();
      verify(() => fixture.sync.manualSync()).called(1);
    });
  });

  group('check-in and week rules', () {
    bool checkInAt(int hour, int minute, {String? initialDayKey}) {
      final fixture = TodayFixture()..now = istAt(hour, minute);
      if (initialDayKey != null) fixture.initialDayKey = initialDayKey;
      final controller = fixture.put();
      return controller.showsCheckIn;
    }

    test('showsCheckIn covers 05:00 to 11:59 on today only', () {
      expect(checkInAt(4, 59), isFalse);
      expect(checkInAt(5, 0), isTrue);
      expect(checkInAt(11, 59), isTrue);
      expect(checkInAt(12, 0), isFalse);
      expect(checkInAt(6, 52, initialDayKey: yesterdayKey), isFalse);
    });

    Future<bool> yourWeekAt(
      int hour,
      int minute, {
      required String dayKey,
      bool weekFails = false,
    }) async {
      final fixture = TodayFixture()
        ..now = istAt(hour, minute, day: int.parse(dayKey.substring(8)))
        ..initialDayKey = dayKey;
      final controller = fixture.put();
      if (weekFails) {
        when(
          () => fixture.weekService.fetchWeek(any()),
        ).thenThrow(StateError('week failed'));
      }
      await controller.load();
      return controller.showsYourWeek;
    }

    test(
      'the week request sends the chosen week start',
      () async {
        addTearDown(Get.reset);
        for (final (preference, daysBack) in [
          ('monday', 0),
          ('sunday', 1),
          ('saturday', 2),
        ]) {
          await chooseDisplayPrefs(weekStart: preference);
          final fixture = TodayFixture();
          clearInteractions(fixture.weekService);
          final controller = fixture.put();
          await controller.load();

          verify(
            () => fixture.weekService.fetchWeek(
              shiftDayKey(todayKey, -daysBack),
            ),
          ).called(1);
        }
      },
    );

    test('showsYourWeek follows the chosen week start', () async {
      addTearDown(Get.reset);
      await chooseDisplayPrefs(weekStart: 'sunday');
      expect(await yourWeekAt(21, 35, dayKey: '2026-11-28'), isTrue);
      expect(await yourWeekAt(21, 35, dayKey: '2026-11-29'), isFalse);
    });

    test('showsYourWeek needs the Sunday evening and a loaded week', () async {
      // 21:35 is the Evening on the selected day.
      expect(await yourWeekAt(21, 35, dayKey: '2026-11-29'), isTrue);
      expect(await yourWeekAt(21, 35, dayKey: '2026-11-30'), isFalse);
      expect(await yourWeekAt(21, 35, dayKey: '2026-11-28'), isFalse);
      expect(await yourWeekAt(9, 0, dayKey: '2026-11-29'), isFalse);
      expect(
        await yourWeekAt(21, 35, dayKey: '2026-11-29', weekFails: true),
        isFalse,
      );
    });
  });

  group('partial day', () {
    WearSegmentsDay servedWear({
      int? wornMin = 540,
      bool partial = true,
      int? thresholdMin = 600,
    }) => WearSegmentsDay(
      dayKey: todayKey,
      wornMin: wornMin,
      partial: partial,
      thresholdMin: thresholdMin,
      segments: const [
        WearSegment(start: '06:40', end: '11:50', state: 'worn'),
        WearSegment(start: '11:50', end: '13:10', state: 'charging'),
        WearSegment(start: '13:10', end: '15:20', state: 'worn'),
        WearSegment(start: '15:20', end: '18:00', state: 'off'),
        WearSegment(start: '18:00', end: '19:40', state: 'worn'),
      ],
    );

    test('worn below the served threshold shows the partial card', () async {
      final fixture = TodayFixture()
        ..now = istAt(19, 40)
        ..wear = servedWear();
      final controller = fixture.put();

      await controller.load();

      expect(controller.showPartialDay, isTrue);
      expect(controller.partialWornMin, 540);
      expect(controller.partialThresholdMin, 600);
      expect(controller.partialSpanMin, 780);
      expect(controller.partialSegments, hasLength(5));
      verify(() => fixture.wearService.fetch(date: todayKey)).called(1);
    });

    test('worn at or above the threshold hides the partial card', () async {
      final fixture = TodayFixture()
        ..now = istAt(19, 40)
        ..wear = servedWear(wornMin: 600, partial: false, thresholdMin: 600);
      final controller = fixture.put();

      await controller.load();

      expect(controller.showPartialDay, isFalse);
    });

    test('the served threshold decides, not a hardcoded 600', () async {
      final fixture = TodayFixture()
        ..now = istAt(19, 40)
        ..wear = servedWear(wornMin: 540, partial: true, thresholdMin: 300);
      final controller = fixture.put();

      await controller.load();

      expect(controller.showPartialDay, isFalse);
    });

    test('time after the last sync does not count as not worn', () async {
      final fixture = TodayFixture()
        ..now = istAt(1, 41)
        ..wear = const WearSegmentsDay(
          dayKey: todayKey,
          wornMin: 20,
          partial: true,
          thresholdMin: 600,
          segments: [WearSegment(start: '00:00', end: '00:20', state: 'worn')],
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.partialSpanMin, 20);
      expect(controller.showPartialDay, isFalse);
    });

    test('an empty wear day shows no partial card', () async {
      final fixture = TodayFixture()
        ..now = istAt(19, 40)
        ..wear = servedWear(wornMin: null, partial: true);
      final controller = fixture.put();

      await controller.load();

      expect(controller.showPartialDay, isFalse);
    });
  });

  group('stuck sync', () {
    test('waitingForSync before last night has synced', () async {
      final fixture = TodayFixture()
        ..now = istAt(7, 50)
        ..metric = ((key) => DayMetric(dayKey: key))
        ..activities = []
        ..sleep = null
        ..lastSyncedAt = istAt(7, 42, day: 29);
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.waitingForSync);
      expect(controller.syncFailed, isNull);
    });

    test(
      'a sync the page did not start reloads the day when it ends',
      () async {
        final run = Rx(const SyncRunSnapshot());
        final fixture = TodayFixture()
          ..now = istAt(7, 50)
          ..metric = ((key) => DayMetric(dayKey: key))
          ..activities = []
          ..sleep = null
          ..lastSyncedAt = istAt(7, 42, day: 29)
          ..syncRun = run;
        final controller = fixture.put()..onInit();
        addTearDown(controller.onClose);
        await pumpEventQueue();
        expect(controller.state, TodayPageState.waitingForSync);

        fixture
          ..lastSyncedAt = istAt(7, 49)
          ..sleep = defaultSleep();
        run.value = SyncRunSnapshot(
          phase: SyncPhase.uploading,
          progressPct: 90,
          startedAt: istAt(7, 48),
        );
        await pumpEventQueue();
        run.value = const SyncRunSnapshot(outcome: SyncAccepted(storedRows: 1));
        await pumpEventQueue();

        expect(controller.lastSyncedAt.value, istAt(7, 49));
        expect(controller.mainSleep, isNotNull);
        expect(controller.state, isNot(TodayPageState.waitingForSync));
      },
    );

    test('an unchanged run moves the clock but reads no route', () async {
      final run = Rx(const SyncRunSnapshot());
      final fixture = TodayFixture()
        ..now = istAt(7, 50)
        ..metric = ((key) => DayMetric(dayKey: key))
        ..activities = []
        ..sleep = null
        ..lastSyncedAt = istAt(7, 42, day: 29)
        ..syncRun = run;
      final controller = fixture.put()..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();
      clearInteractions(fixture.metrics);
      clearInteractions(fixture.sleepService);
      clearInteractions(fixture.activitiesService);

      fixture.lastSyncedAt = istAt(7, 49);
      run.value = SyncRunSnapshot(
        phase: SyncPhase.uploading,
        progressPct: 90,
        startedAt: istAt(7, 48),
      );
      await pumpEventQueue();
      run.value = const SyncRunSnapshot(outcome: SyncNothingNew());
      await pumpEventQueue();

      expect(controller.lastSyncedAt.value, istAt(7, 49));
      verifyNever(() => fixture.metrics.fetchDay(any()));
      verifyNever(
        () => fixture.metrics.fetchRange(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      );
      verifyNever(() => fixture.sleepService.fetchDay(any()));
      verifyNever(() => fixture.activitiesService.fetchDay(any()));
    });

    test('retrying while a pull sync is running', () async {
      final fixture = TodayFixture()
        ..now = istAt(7, 51)
        ..metric = ((key) => DayMetric(dayKey: key))
        ..activities = []
        ..sleep = null
        ..lastSyncedAt = istAt(7, 42, day: 29)
        ..syncRun = Rx(
          const SyncRunSnapshot(phase: SyncPhase.fetching, progressPct: 42),
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.retrying);
      expect(controller.syncProgressPct, 42);
    });

    test('a failed sync with data on strap is syncFailed', () async {
      final fixture = TodayFixture()
        ..now = istAt(13, 20)
        ..lastSyncedAt = istAt(9, 40)
        ..syncRun = Rx(
          const SyncRunSnapshot(
            outcome: SyncFailed('stopped'),
            startedAt: null,
          ),
        )
        ..bandState = Rx(
          const BandSessionSnapshot(failure: BandFailure.bluetoothOff),
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.syncFailed);
      expect(controller.syncFailed, TodaySyncFailure.other);
      expect(controller.missingVitalCount, 0);
    });

    test('a Bluetooth off refusal is not a failed sync', () async {
      final fixture = TodayFixture()
        ..now = istAt(13, 20)
        ..lastSyncedAt = istAt(9, 40)
        ..syncRun = Rx(
          const SyncRunSnapshot(
            outcome: SyncFailed(
              'Bluetooth is off',
              cause: SyncFailureCause.bluetoothOff,
            ),
          ),
        )
        ..bandState = Rx(
          const BandSessionSnapshot(failure: BandFailure.bluetoothOff),
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.syncFailed, isNull);
      expect(controller.state, isNot(TodayPageState.syncFailed));
    });

    test('a link drop still shows the failed sync', () async {
      final fixture = TodayFixture()
        ..now = istAt(13, 20)
        ..lastSyncedAt = istAt(9, 40)
        ..syncRun = Rx(
          const SyncRunSnapshot(
            outcome: SyncFailed(
              'Link dropped',
              cause: SyncFailureCause.linkDropped,
            ),
          ),
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.syncFailed, TodaySyncFailure.other);
      expect(controller.state, TodayPageState.syncFailed);
    });

    test('an unreachable strap keeps the day as syncFailed', () async {
      final fixture = TodayFixture()
        ..now = istAt(13, 21)
        ..lastSyncedAt = istAt(9, 40)
        ..syncRun = Rx(const SyncRunSnapshot(outcome: SyncFailed('stopped')))
        ..bandState = Rx(
          const BandSessionSnapshot(failure: BandFailure.unreachable),
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.syncFailed);
      expect(controller.syncFailed, TodaySyncFailure.outOfRange);
      expect(controller.missingVitalCount, 0);
    });

    test('a refresh in flight keeps the populated day', () async {
      final fixture = TodayFixture()
        ..now = istAt(4, 50)
        ..lastSyncedAt = istAt(4, 0)
        ..syncRun = Rx(
          const SyncRunSnapshot(phase: SyncPhase.fetching, progressPct: 42),
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.goodMorning);
      expect(controller.day.value?.hrvRmssd, 52);
    });

    test('strap chip: connected and low battery', () async {
      final connected = TodayFixture()
        ..battery = 84
        ..bandState = Rx(
          const BandSessionSnapshot(linkState: BandLinkState.connected),
        );
      await connected.put().load();
      expect(
        connected.controller.strapChipState,
        TodayStrapChipState.connected,
      );

      final low = TodayFixture()
        ..battery = 12
        ..bandState = Rx(
          const BandSessionSnapshot(linkState: BandLinkState.connected),
        );
      await low.put().load();
      expect(low.controller.strapChipState, TodayStrapChipState.lowBattery);
    });

    test('the battery and its low banner follow the strap', () async {
      final live = Rxn<StrapBatteryStatus>();
      final fixture = TodayFixture()..battery = 84;
      final controller = fixture.put();
      when(() => fixture.band.batteryStatus).thenReturn(live);
      controller.onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();
      expect(controller.batteryPercent.value, 84);

      live.value = const StrapBatteryStatus(flags: 0, level: 9);

      expect(controller.batteryPercent.value, 9);
      expect(controller.batteryLow, isTrue);
    });

    for (final (name, outcome) in const [
      (
        'held by the upload choices',
        SyncFailed('held', hasPendingUpload: true, held: true),
      ),
      (
        'the server needs more time for',
        SyncFailed('time', hasPendingUpload: true, serverNeedsTime: true),
      ),
    ]) {
      test('an upload $name is not a failed sync', () async {
        final fixture = TodayFixture()
          ..syncRun = Rx(SyncRunSnapshot(outcome: outcome));
        final controller = fixture.put();

        await controller.load();

        expect(controller.syncFailed, isNull);
      });
    }

    test('a returned connection reloads a page of saved data once, and the '
        'saved replies are not written back', () async {
      final changes = StreamController<List<ConnectivityResult>>.broadcast();
      addTearDown(changes.close);
      var reads = 0;
      var online = false;
      final fixture = TodayFixture()
        ..connectivity = ConnectivityState(changes: changes.stream);
      fixture.metric = (key) {
        reads++;
        if (online) {
          fixture.connectivity.markNetworkReply();
        } else {
          fixture.connectivity.markSavedCopy(DateTime.utc(2026, 12, 9, reads));
        }
        return defaultDayMetric(key);
      };
      final controller = fixture.put();
      controller.onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();
      expect(controller.offline, isTrue);
      verifyNever(
        () => fixture.cache.write(any(), any(), savedAt: any(named: 'savedAt')),
      );
      clearInteractions(fixture.metrics);

      online = true;
      changes.add([ConnectivityResult.wifi]);
      await pumpEventQueue();
      changes.add([ConnectivityResult.mobile]);
      await pumpEventQueue();

      verify(() => fixture.metrics.fetchDay(todayKey)).called(1);
      expect(controller.offline, isFalse);
    });

    test('strap chip: charging and battery unknown', () async {
      final charging = TodayFixture()
        ..battery = 80
        ..batteryStatus = const StrapBatteryStatus(
          flags: 1,
          level: 80,
          chargeState: StrapChargeState.charging,
        )
        ..bandState = Rx(
          const BandSessionSnapshot(linkState: BandLinkState.connected),
        );
      await charging.put().load();
      expect(charging.controller.strapChipState, TodayStrapChipState.charging);

      final unknown = TodayFixture()
        ..battery = null
        ..bandState = Rx(
          const BandSessionSnapshot(linkState: BandLinkState.connected),
        );
      await unknown.put().load();
      expect(
        unknown.controller.strapChipState,
        TodayStrapChipState.batteryUnknown,
      );
    });

    test('strap chip: sync failing and syncing', () async {
      final failing = TodayFixture()
        ..syncRun = Rx(const SyncRunSnapshot(outcome: SyncFailed('stopped')))
        ..bandState = Rx(
          const BandSessionSnapshot(failure: BandFailure.bluetoothOff),
        );
      await failing.put().load();
      expect(
        failing.controller.strapChipState,
        TodayStrapChipState.syncFailing,
      );

      final syncing = TodayFixture()
        ..syncRun = Rx(
          const SyncRunSnapshot(phase: SyncPhase.fetching, progressPct: 40),
        );
      await syncing.put().load();
      expect(syncing.controller.strapChipState, TodayStrapChipState.syncing);
    });

    test('strap chip: Bluetooth off wins over away, clears when on', () async {
      final fixture = TodayFixture()
        ..lastSyncedAt = fixedNow().subtract(const Duration(minutes: 5))
        ..bluetooth = BandRadioState.off
        ..radio = StreamController<BandRadioState>.broadcast();
      addTearDown(fixture.radio!.close);
      await fixture.put().load();
      expect(
        fixture.controller.strapChipState,
        TodayStrapChipState.bluetoothOff,
      );

      fixture.radio!.add(BandRadioState.ready);
      await pumpEventQueue();
      expect(fixture.controller.strapChipState, TodayStrapChipState.awaySeen);
    });

    test('strap chip: Bluetooth off yields to syncing and no strap', () async {
      final syncing = TodayFixture()
        ..bluetooth = BandRadioState.off
        ..syncRun = Rx(
          const SyncRunSnapshot(phase: SyncPhase.fetching, progressPct: 40),
        );
      await syncing.put().load();
      expect(syncing.controller.strapChipState, TodayStrapChipState.syncing);

      final unpaired = TodayFixture()
        ..bluetooth = BandRadioState.off
        ..bandState = Rx(
          const BandSessionSnapshot(failure: BandFailure.notPaired),
        );
      await unpaired.put().load();
      expect(
        unpaired.controller.strapChipState,
        TodayStrapChipState.noStrapPaired,
      );
    });

    test('strap chip: Bluetooth off wins over connecting', () async {
      final connecting = TodayFixture()
        ..bluetooth = BandRadioState.off
        ..bandState = Rx(
          const BandSessionSnapshot(linkState: BandLinkState.connecting),
        );
      await connecting.put().load();
      expect(
        connecting.controller.strapChipState,
        TodayStrapChipState.bluetoothOff,
      );

      final retrying = TodayFixture()..bluetooth = BandRadioState.off;
      await retrying.put().load();
      when(
        () => retrying.band.connectPhase,
      ).thenReturn(Rxn<BandConnectPhase?>(BandConnectPhase.retrying));
      expect(
        retrying.controller.strapChipState,
        TodayStrapChipState.bluetoothOff,
      );
    });

    test('strap chip: away seen and away never seen', () async {
      final seen = TodayFixture()
        ..lastSyncedAt = fixedNow().subtract(const Duration(minutes: 5));
      await seen.put().load();
      expect(seen.controller.strapChipState, TodayStrapChipState.awaySeen);
      expect(seen.controller.sinceLastSync, const Duration(minutes: 5));

      final never = TodayFixture()..noLastFetch = true;
      await never.put().load();
      expect(
        never.controller.strapChipState,
        TodayStrapChipState.awayNeverSeen,
      );
    });

    test('strap chip: connecting and no strap paired', () async {
      final connecting = TodayFixture()
        ..bandState = Rx(
          const BandSessionSnapshot(linkState: BandLinkState.connecting),
        );
      await connecting.put().load();
      expect(
        connecting.controller.strapChipState,
        TodayStrapChipState.connecting,
      );

      final unpaired = TodayFixture()
        ..bandState = Rx(
          const BandSessionSnapshot(failure: BandFailure.notPaired),
        );
      await unpaired.put().load();
      expect(
        unpaired.controller.strapChipState,
        TodayStrapChipState.noStrapPaired,
      );
    });
  });

  group('kept day on failure', () {
    TodayFixture failedSyncFixture({
      BandFailure failure = BandFailure.bluetoothOff,
    }) => TodayFixture()
      ..now = istAt(13, 20)
      ..lastSyncedAt = istAt(9, 40)
      ..syncRun = Rx(const SyncRunSnapshot(outcome: SyncFailed('stopped')))
      ..bandState = Rx(BandSessionSnapshot(failure: failure));

    test('a failed pull keeps every body reading', () async {
      final fixture = failedSyncFixture();
      final controller = fixture.put();
      await controller.load();
      when(() => fixture.sync.manualSync()).thenAnswer(
        (_) async => const SyncFailed('Stopped', cause: SyncFailureCause.other),
      );

      await controller.pullToSync();

      verify(() => fixture.sync.manualSync()).called(1);
      expect(controller.state, TodayPageState.syncFailed);
      expect(controller.syncFailed, TodaySyncFailure.other);
      expect(controller.day.value?.hrvRmssd, 52);
      expect(controller.day.value?.restingHr, 54);
      expect(controller.day.value?.respRate, 14.2);
      expect(controller.day.value?.spo2Avg, 97);
      expect(controller.missingVitalCount, 0);
      expect(controller.mainSleep, isNotNull);
      expect(controller.activities, isNotEmpty);
    });

    test('each manual entry that fails is felt once', () async {
      final felt = recordHaptics();
      final fixture = failedSyncFixture();
      final controller = fixture.put();
      await controller.load();
      expect(felt, isEmpty, reason: 'a failure already on screen is silent');
      const failed = SyncFailed('Stopped');
      when(() => fixture.sync.manualSync()).thenAnswer((_) async => failed);
      when(
        () => fixture.sync.turnBluetoothOnAndSync(),
      ).thenAnswer((_) async => failed);

      await controller.pullToSync();
      expect(felt, [failureTick]);
      await controller.retrySync();
      expect(felt, [failureTick, failureTick]);
      await controller.turnBluetoothOn();
      expect(felt, [failureTick, failureTick, failureTick]);
    });

    test('a pull that only opens the Bluetooth dialog is silent', () async {
      final felt = recordHaptics();
      final fixture = failedSyncFixture();
      final controller = fixture.put();
      await controller.load();
      when(() => fixture.sync.manualSync()).thenAnswer(
        (_) async => const SyncFailed(
          'Bluetooth is off',
          cause: SyncFailureCause.bluetoothOff,
        ),
      );

      await controller.pullToSync();

      expect(controller.bluetoothPromptOpen.value, isTrue);
      expect(felt, isEmpty);
    });

    test('a successful retry clears the failed state', () async {
      final fixture = failedSyncFixture();
      final controller = fixture.put();
      await controller.load();
      when(
        () => fixture.sync.manualSync(),
      ).thenAnswer((_) async => const SyncNothingNew());
      when(
        () => fixture.sync.run,
      ).thenReturn(Rx(const SyncRunSnapshot(outcome: SyncAccepted())));

      await controller.retrySync();

      expect(controller.syncFailed, isNull);
      expect(controller.state, TodayPageState.goodMorning);
      expect(controller.missingVitalCount, 0);
    });

    test('a failed strap sync keeps every body reading', () async {
      final fixture = failedSyncFixture(failure: BandFailure.unreachable);
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.syncFailed);
      expect(controller.syncFailed, TodaySyncFailure.outOfRange);
      expect(controller.day.value?.hrvRmssd, 52);
      expect(controller.missingVitalCount, 0);
    });

    test('a cold offline restart serves the saved day', () async {
      final fixture = TodayFixture();
      final first = fixture.put();
      await first.load();
      verify(
        () => fixture.cache.write(
          todayKey,
          any(),
          savedAt: any(named: 'savedAt'),
        ),
      ).called(1);

      final saved = DayBundle(
        day: dayMetric(todayKey),
        sleep: defaultSleep(),
        activities: defaultActivities(),
      );
      fixture
        ..offline = true
        ..failing = true
        ..newestSaved = todayKey
        ..cachedBundles = {todayKey: saved};
      final restarted = fixture.put();

      await restarted.load();

      expect(restarted.offline, isTrue);
      expect(restarted.state, TodayPageState.offline);
      expect(restarted.day.value?.dayKey, todayKey);
      expect(restarted.mainSleep, isNotNull);
      expect(restarted.activities, isNotEmpty);
      expect(restarted.missingVitalCount, 0);
    });

    test('a never-synced account borrows nothing', () async {
      final fixture = TodayFixture()
        ..noLastFetch = true
        ..metric = ((key) => DayMetric(dayKey: key))
        ..sleep = null
        ..activities = []
        ..notes = const DayNotes(dayKey: todayKey, notes: {});
      final controller = fixture.put();

      await controller.load();

      expect(controller.state, TodayPageState.waitingForSync);
      expect(controller.vitals.every((v) => v.value == null), isTrue);
      expect(controller.day.value?.steps, isNull);
      expect(controller.mainSleep, isNull);
      expect(controller.activities, isEmpty);
    });

    test('a genuine missing measurement stays missing', () async {
      final fixture = TodayFixture()
        ..metric = (key) => dayMetric(key, hrv: null);
      final controller = fixture.put();

      await controller.load();

      expect(controller.missingVitalCount, 1);
      expect(
        controller.vitals.firstWhere((v) => v.vital == TodayVital.hrv).status,
        TodayVitalStatus.missing,
      );
      expect(controller.day.value?.restingHr, 54);
      expect(controller.day.value?.spo2Avg, 97);
    });

    test('a partial day keeps its served cells only', () async {
      final fixture = TodayFixture()
        ..metric = (key) => dayMetric(
          key,
          hrv: 45,
          restingHr: null,
          temp: null,
          breath: null,
          spo2: 96,
        );
      final controller = fixture.put();

      await controller.load();

      expect(controller.missingVitalCount, 3);
      expect(
        controller.vitals.firstWhere((v) => v.vital == TodayVital.hrv).value,
        '45',
      );
      expect(
        controller.vitals.firstWhere((v) => v.vital == TodayVital.spo2).value,
        '96',
      );
    });

    test('a past date loads only its own day', () async {
      final fixture = TodayFixture()
        ..metric = (key) => dayMetric(
          key,
          hrv: key == yesterdayKey ? 45 : 52,
          steps: key == yesterdayKey ? 5000 : 11240,
        );
      final controller = fixture.put();
      await controller.load();

      await controller.selectDay(yesterdayKey);

      expect(controller.state, TodayPageState.pastDaySelected);
      expect(controller.day.value?.dayKey, yesterdayKey);
      expect(controller.day.value?.hrvRmssd, 45);
      expect(controller.day.value?.steps, 5000);
    });

    test('midnight rollover loads the new day only', () async {
      final fixture = TodayFixture()
        ..metric = (key) =>
            dayMetric(key, steps: key == '2026-12-01' ? 1200 : 11240);
      final controller = fixture.put()..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();
      expect(controller.day.value?.steps, 11240);

      fixture.now = istAt(0, 5, month: 12, day: 1);
      fixture.dayKeyService.refresh();
      await pumpEventQueue();

      expect(controller.selectedDayKey.value, '2026-12-01');
      expect(controller.loadedDayKey.value, '2026-12-01');
      expect(controller.day.value?.dayKey, '2026-12-01');
      expect(controller.day.value?.steps, 1200);
    });

    test('retry replaces saved readings with confirmed fresher ones', () async {
      final fixture = failedSyncFixture();
      final controller = fixture.put();
      await controller.load();
      expect(controller.day.value?.hrvRmssd, 52);
      clearInteractions(fixture.cache);
      fixture.metric = (key) => dayMetric(key, hrv: 61, steps: 12000);
      when(
        () => fixture.sync.manualSync(),
      ).thenAnswer((_) async => const SyncAccepted(storedRows: 1));

      await controller.retrySync();

      expect(controller.day.value?.hrvRmssd, 61);
      expect(controller.day.value?.steps, 12000);
      expect(controller.missingVitalCount, 0);
      final written = verify(
        () => fixture.cache.write(
          todayKey,
          captureAny(),
          savedAt: any(named: 'savedAt'),
        ),
      ).captured;
      expect(written, hasLength(1));
      expect((written.single as DayBundle).day?.hrvRmssd, 61);
    });

    test('a late older response cannot overwrite a newer day', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      final first = Completer<DayMetric?>();
      final second = Completer<DayMetric?>();
      var calls = 0;
      when(() => fixture.metrics.fetchDay(todayKey)).thenAnswer((_) {
        calls++;
        return calls == 1 ? first.future : second.future;
      });

      final firstLoad = controller.load();
      await pumpEventQueue();
      expect(calls, 1);
      final secondLoad = controller.load();
      await pumpEventQueue();
      expect(calls, 2);

      second.complete(dayMetric(todayKey, hrv: 61, steps: 12000));
      await secondLoad;
      expect(controller.day.value?.hrvRmssd, 61);

      first.complete(dayMetric(todayKey, hrv: 45, steps: 5000));
      await firstLoad;

      expect(controller.day.value?.hrvRmssd, 61);
      expect(controller.day.value?.steps, 12000);
      final written = verify(
        () => fixture.cache.write(
          todayKey,
          captureAny(),
          savedAt: any(named: 'savedAt'),
        ),
      ).captured;
      expect(written, hasLength(1));
      expect((written.single as DayBundle).day?.hrvRmssd, 61);
    });

    test('a failed subrequest keeps the saved part', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();
      clearInteractions(fixture.cache);
      fixture
        ..metric = ((key) => dayMetric(key, hrv: 61))
        ..cachedBundles = {
          todayKey: DayBundle(
            day: dayMetric(todayKey),
            sleep: defaultSleep(),
            activities: defaultActivities(),
          ),
        };
      when(() => fixture.sleepService.fetchDay(any())).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/sleep',
        ),
      );

      await controller.load();

      expect(controller.state, isNot(TodayPageState.failedToLoad));
      expect(controller.day.value?.hrvRmssd, 61);
      expect(controller.mainSleep, isNotNull);
      expect(controller.mainSleep?.totalMins, 466);
      expect(controller.missingVitalCount, 0);
      verifyNever(
        () => fixture.cache.write(any(), any(), savedAt: any(named: 'savedAt')),
      );
    });
  });

  group('day rollover', () {
    test('a page on today moves to the new day at midnight', () async {
      final fixture = TodayFixture();
      final controller = fixture.put()..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();
      expect(controller.selectedDayKey.value, todayKey);

      fixture.now = istAt(0, 5, month: 12, day: 1);
      fixture.dayKeyService.refresh();
      await pumpEventQueue();

      expect(controller.selectedDayKey.value, '2026-12-01');
      expect(controller.isTodaySelected, isTrue);
      expect(controller.loadedDayKey.value, '2026-12-01');
    });

    test('a page on a past day stays on it', () async {
      final fixture = TodayFixture()..initialDayKey = yesterdayKey;
      final controller = fixture.put()..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();

      fixture.now = istAt(0, 5, month: 12, day: 1);
      fixture.dayKeyService.refresh();
      await pumpEventQueue();

      expect(controller.selectedDayKey.value, yesterdayKey);
      expect(controller.isTodaySelected, isFalse);
    });

    test('a refresh on the same day loads nothing again', () async {
      final fixture = TodayFixture();
      final controller = fixture.put()..onInit();
      addTearDown(controller.onClose);
      await pumpEventQueue();
      clearInteractions(fixture.metrics);

      fixture.dayKeyService.refresh();
      await pumpEventQueue();

      verifyZeroInteractions(fixture.metrics);
      expect(controller.selectedDayKey.value, todayKey);
    });
  });

  group('M1 review fixes', () {
    TodayController listening(TodayFixture fixture) {
      final controller = fixture.put()..onInit();
      addTearDown(controller.onClose);
      return controller;
    }

    test('a fetch whose upload failed is not the last good sync', () async {
      final fixture = TodayFixture()
        ..now = istAt(13, 20)
        ..lastSyncedAt = istAt(9, 40)
        ..syncRun = Rx(const SyncRunSnapshot(outcome: SyncFailed('stopped')));
      // The strap fetch finished at 13:15 and saved its time; the server
      // confirmed nothing since 09:40.
      when(
        () => fixture.auth.readLastFetchAt(),
      ).thenAnswer((_) async => istAt(13, 15));
      final controller = fixture.put();

      await controller.load();

      expect(controller.lastSyncedAt.value, istAt(9, 40));
    });

    test('a check-in burst never draws the loading page again', () async {
      final fixture = TodayFixture()
        ..checkInChanges = StreamController<String>.broadcast();
      addTearDown(fixture.checkInChanges!.close);
      final controller = listening(fixture);
      await pumpEventQueue();
      expect(controller.status.value, LoadStatus.ready);

      final states = <TodayPageState>[];
      final subscription = controller.status.listen(
        (_) => states.add(controller.state),
      );
      addTearDown(subscription.cancel);
      final gate = Completer<DayMetric?>();
      when(
        () => fixture.metrics.fetchDay(todayKey),
      ).thenAnswer((_) => gate.future);

      for (final _ in [4, 3, 2]) {
        fixture.checkInChanges!.add(todayKey);
        await pumpEventQueue();
        // Mid-refresh the confirmed day is still on screen.
        expect(controller.status.value, LoadStatus.ready);
        expect(controller.state, isNot(TodayPageState.loading));
        expect(controller.day.value?.hrvRmssd, 52);
        expect(controller.activities, isNotEmpty);
        expect(controller.history, isNotEmpty);
        expect(controller.bodyStatus.value, TodayBodyStatus.ready);
      }
      gate.complete(dayMetric(todayKey, hrv: 61));
      await pumpEventQueue();

      expect(controller.day.value?.hrvRmssd, 61);
      expect(states, isNot(contains(TodayPageState.loading)));
    });

    test('a refresh swaps in only the confirmed values', () async {
      final fixture = TodayFixture()
        ..sleepChanges = StreamController<String>.broadcast();
      addTearDown(fixture.sleepChanges!.close);
      final controller = listening(fixture);
      await pumpEventQueue();
      expect(controller.mainSleep, isNotNull);

      fixture
        ..sleep = const SleepDay(dayKey: todayKey)
        ..activities = [];
      fixture.sleepChanges!.add(todayKey);
      await pumpEventQueue();

      expect(controller.mainSleep, isNull);
      expect(controller.activities, isEmpty);
      expect(controller.status.value, LoadStatus.ready);
    });

    test('a different day still blanks while it loads', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();
      final gate = Completer<DayMetric?>();
      when(
        () => fixture.metrics.fetchDay(yesterdayKey),
      ).thenAnswer((_) => gate.future);

      final next = controller.selectDay(yesterdayKey);
      await pumpEventQueue();

      expect(controller.state, TodayPageState.loading);
      expect(controller.day.value, isNull);
      expect(controller.history, isEmpty);
      gate.complete(dayMetric(yesterdayKey));
      await next;
      expect(controller.day.value?.dayKey, yesterdayKey);
    });

    test('a superseded load does not blank the page after its bind', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      final gate = Completer<void>();
      var binds = 0;
      when(() => fixture.cache.bindAccount(any())).thenAnswer((_) {
        binds++;
        return binds == 1 ? gate.future : Future<void>.value();
      });

      final first = controller.load();
      await controller.load();
      expect(controller.status.value, LoadStatus.ready);
      gate.complete();
      await first;
      await pumpEventQueue();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.day.value, isNotNull);
    });

    group('saved closed days', () {
      final midDaySnapshot = DayBundle(
        day: dayMetric(todayKey, hrv: 40),
        sleep: defaultSleep(),
        activities: defaultActivities(),
      );

      TodayFixture afterMidnight() => TodayFixture()
        ..now = istAt(0, 10, month: 12, day: 1)
        ..initialDayKey = todayKey
        ..cachedBundles = {todayKey: midDaySnapshot};

      test('a copy saved before the day closed is read again', () async {
        final fixture = afterMidnight()..cachedSavedAt = istAt(22, 0);
        final controller = fixture.put();

        await controller.load();

        verify(() => fixture.metrics.fetchDay(todayKey)).called(1);
        expect(controller.day.value?.hrvRmssd, 52);
        verify(
          () => fixture.cache.write(
            todayKey,
            any(),
            savedAt: istAt(0, 10, month: 12, day: 1),
          ),
        ).called(1);
      });

      test('a copy saved after the day closed answers alone', () async {
        final fixture = afterMidnight()
          ..cachedSavedAt = istAt(0, 5, month: 12, day: 1);
        final controller = fixture.put();

        await controller.load();

        verifyNever(() => fixture.metrics.fetchDay(any()));
        expect(controller.day.value?.hrvRmssd, 40);
      });

      test(
        'a stale copy is read again and still the offline fallback',
        () async {
          final fixture = afterMidnight()
            ..cachedSavedAt = istAt(0, 5, month: 12, day: 1)
            ..cachedStale = true;
          final controller = fixture.put();

          await controller.load();
          verify(() => fixture.metrics.fetchDay(todayKey)).called(1);
          expect(controller.day.value?.hrvRmssd, 52);

          fixture
            ..offline = true
            ..failing = true;
          final restarted = fixture.put();
          await restarted.load();

          expect(restarted.status.value, LoadStatus.ready);
          expect(restarted.day.value?.hrvRmssd, 40);
        },
      );
    });

    test('an accepted upload with no stored rows reloads the day', () async {
      final run = Rx(const SyncRunSnapshot());
      final fixture = TodayFixture()..syncRun = run;
      listening(fixture);
      await pumpEventQueue();
      clearInteractions(fixture.metrics);

      run.value = const SyncRunSnapshot(outcome: SyncAccepted());
      await pumpEventQueue();

      verify(() => fixture.metrics.fetchDay(todayKey)).called(1);
    });

    test('a manual run accepted with no stored rows reloads the day', () async {
      final fixture = TodayFixture();
      final controller = fixture.put();
      await controller.load();
      when(
        () => fixture.sync.manualSync(),
      ).thenAnswer((_) async => const SyncAccepted());
      clearInteractions(fixture.metrics);

      await controller.pullToSync();

      verify(() => fixture.metrics.fetchDay(todayKey)).called(1);
    });

    test(
      'a profile change marks every saved day stale and reads once',
      () async {
        final fixture = TodayFixture()
          ..profileChanges = StreamController<void>.broadcast();
        addTearDown(fixture.profileChanges!.close);
        listening(fixture);
        await pumpEventQueue();
        clearInteractions(fixture.metrics);
        clearInteractions(fixture.cache);

        fixture.profileChanges!
          ..add(null)
          ..add(null);
        await pumpEventQueue();

        verify(() => fixture.cache.markAllStale()).called(1);
        verify(() => fixture.metrics.fetchDay(todayKey)).called(1);
      },
    );

    group('Bluetooth off', () {
      TodayFixture paired() {
        final fixture = TodayFixture()
          ..radio = StreamController<BandRadioState>.broadcast();
        addTearDown(fixture.radio!.close);
        when(() => fixture.auth.hasKey()).thenAnswer((_) async => true);
        when(() => fixture.auth.hasMac()).thenAnswer((_) async => true);
        return fixture;
      }

      test(
        'the radio going off while open draws the approved dialog',
        () async {
          final fixture = paired();
          final controller = listening(fixture);
          await pumpEventQueue();
          expect(controller.state, TodayPageState.goodMorning);

          fixture.radio!.add(BandRadioState.off);
          await pumpEventQueue();

          expect(controller.state, TodayPageState.bluetoothOff);
          expect(controller.bluetoothPromptOpen.value, isTrue);
        },
      );

      test('Later ends cleanly and a new off asks again', () async {
        final fixture = paired();
        final controller = listening(fixture);
        await pumpEventQueue();
        fixture.radio!.add(BandRadioState.off);
        await pumpEventQueue();

        controller.dismissBluetoothPrompt();
        expect(controller.state, TodayPageState.goodMorning);
        fixture.radio!.add(BandRadioState.off);
        await pumpEventQueue();
        expect(controller.bluetoothPromptOpen.value, isFalse);

        fixture.radio!.add(BandRadioState.ready);
        await pumpEventQueue();
        fixture.radio!.add(BandRadioState.off);
        await pumpEventQueue();

        expect(controller.bluetoothPromptOpen.value, isTrue);
      });

      /// Pull to refresh with the strap connected; the link then drops during
      /// the fetch and the run fails with `link_dropped`. The facts read that
      /// the failed run starts asked the adapter before it reported the radio
      /// change, so it still holds the old `ready` when the radio goes off.
      Future<
        ({
          TodayFixture fixture,
          TodayController controller,
          Completer<BandRadioState> staleRead,
          Future<void> pull,
        })
      >
      linkDropsMidSync() async {
        final run = Rx(const SyncRunSnapshot());
        final band = Rx(
          const BandSessionSnapshot(linkState: BandLinkState.connected),
        );
        final fixture = paired()
          ..now = istAt(13, 24)
          ..lastSyncedAt = istAt(13, 18)
          ..syncRun = run
          ..bandState = band;
        final controller = listening(fixture);
        await pumpEventQueue();
        expect(controller.strapChipState, TodayStrapChipState.connected);

        final outcome = Completer<SyncRunOutcome>();
        when(() => fixture.sync.manualSync()).thenAnswer((_) => outcome.future);
        final pull = controller.pullToSync();
        run.value = SyncRunSnapshot(
          phase: SyncPhase.fetching,
          progressPct: 30,
          startedAt: istAt(13, 23),
        );
        await pumpEventQueue();
        expect(controller.strapChipState, TodayStrapChipState.syncing);

        final staleRead = Completer<BandRadioState>();
        when(
          () => fixture.band.bluetoothState(),
        ).thenAnswer((_) => staleRead.future);
        const dropped = SyncFailed(
          'Strap disconnected during sync',
          cause: SyncFailureCause.linkDropped,
        );
        band.value = const BandSessionSnapshot(failure: BandFailure.linkLost);
        run.value = const SyncRunSnapshot(outcome: dropped);
        outcome.complete(dropped);
        await pumpEventQueue();
        return (
          fixture: fixture,
          controller: controller,
          staleRead: staleRead,
          pull: pull,
        );
      }

      test(
        'a link drop with the radio going off draws the Bluetooth off chip',
        () async {
          final drop = await linkDropsMidSync();

          drop.fixture.radio!.add(BandRadioState.off);
          await pumpEventQueue();
          expect(drop.controller.bluetoothPromptOpen.value, isTrue);
          drop.staleRead.complete(BandRadioState.ready);
          await drop.pull;
          drop.controller.dismissBluetoothPrompt();

          expect(drop.controller.bluetoothState.value, BandRadioState.off);
          expect(
            drop.controller.strapChipState,
            TodayStrapChipState.bluetoothOff,
          );
          // The run still failed, so the kept-day banner stays.
          expect(drop.controller.state, TodayPageState.syncFailed);
          expect(drop.controller.syncFailed, TodaySyncFailure.outOfRange);
        },
      );

      test('turning the radio back on returns the chip to normal', () async {
        final drop = await linkDropsMidSync();
        drop.fixture.radio!.add(BandRadioState.off);
        await pumpEventQueue();
        drop.staleRead.complete(BandRadioState.ready);
        await drop.pull;
        expect(
          drop.controller.strapChipState,
          TodayStrapChipState.bluetoothOff,
        );

        drop.fixture.radio!.add(BandRadioState.ready);
        await pumpEventQueue();

        expect(drop.controller.bluetoothState.value, BandRadioState.ready);
        expect(drop.controller.strapChipState, TodayStrapChipState.awaySeen);
      });

      test('a facts read that began before a radio event never wins', () async {
        final fixture = paired();
        final controller = listening(fixture);
        await pumpEventQueue();

        final staleReady = Completer<BandRadioState>();
        when(
          () => fixture.band.bluetoothState(),
        ).thenAnswer((_) => staleReady.future);
        final reload = controller.load();
        await pumpEventQueue();
        fixture.radio!.add(BandRadioState.off);
        await pumpEventQueue();
        staleReady.complete(BandRadioState.ready);
        await reload;
        expect(controller.bluetoothState.value, BandRadioState.off);

        final staleOff = Completer<BandRadioState>();
        when(
          () => fixture.band.bluetoothState(),
        ).thenAnswer((_) => staleOff.future);
        final again = controller.load();
        await pumpEventQueue();
        fixture.radio!.add(BandRadioState.ready);
        await pumpEventQueue();
        staleOff.complete(BandRadioState.off);
        await again;
        expect(controller.bluetoothState.value, BandRadioState.ready);
      });

      test('a failed radio read keeps the radio state already known', () async {
        final fixture = paired();
        final controller = listening(fixture);
        await pumpEventQueue();
        fixture.radio!.add(BandRadioState.off);
        await pumpEventQueue();

        when(() => fixture.band.bluetoothState()).thenThrow(Exception('read'));
        await controller.load();

        expect(controller.bluetoothState.value, BandRadioState.off);
      });

      test('an unpaired phone is not asked about Bluetooth', () async {
        final fixture = TodayFixture()
          ..radio = StreamController<BandRadioState>.broadcast();
        addTearDown(fixture.radio!.close);
        when(() => fixture.auth.hasKey()).thenAnswer((_) async => false);
        when(() => fixture.auth.hasMac()).thenAnswer((_) async => false);
        final controller = listening(fixture);
        await pumpEventQueue();

        fixture.radio!.add(BandRadioState.off);
        await pumpEventQueue();

        expect(controller.bluetoothPromptOpen.value, isFalse);
      });
    });
  });

  test('a saved goal reads the step goal again', () async {
    final fixture = TodayFixture()
      ..goalChanges = StreamController<void>.broadcast();
    addTearDown(fixture.goalChanges!.close);
    final controller = fixture.put()..onInit();
    addTearDown(controller.onClose);
    await pumpEventQueue();
    expect(controller.stepsGoal, 8000);

    fixture.stepsDay = const StepsDay(dayKey: todayKey, goal: 12000);
    fixture.goalChanges!.add(null);
    await pumpEventQueue();

    expect(controller.stepsGoal, 12000);
  });

  test('a late body retry does not replace the next day', () async {
    final fixture = TodayFixture()..bodyFail = true;
    final controller = fixture.put()..onInit();
    addTearDown(controller.onClose);
    await pumpEventQueue();
    final late_ = Completer<YourNormal>();
    fixture.bodyCompleter = late_;
    final retry = controller.retryBody();
    fixture
      ..bodyCompleter = null
      ..bodyFail = false;
    await controller.selectDay(shiftDayKey(todayKey, -1));

    late_.completeError(StateError('old day failed'));
    await retry;

    expect(controller.bodyStatus.value, TodayBodyStatus.ready);
  });
}
