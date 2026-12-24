import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/deleted_sleep.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/night/controllers/night_controller.dart';

import '../night_test_support.dart';

void main() {
  setUp(Get.reset);

  test('a missing night is ahead only today and before the waking hours', () {
    bool aheadAt(DateTime now) {
      final controller = NightFixture.notWorn().put(now: now);
      Get.delete<NightController>();
      return controller.nightAhead;
    }

    // 04:20, 05:00 and the next day, in IST.
    expect(aheadAt(DateTime.utc(2026, 11, 30, 22, 50)), isTrue);
    expect(aheadAt(DateTime.utc(2026, 11, 30, 23, 30)), isFalse);
    expect(aheadAt(DateTime.utc(2026, 12, 1, 22, 50)), isFalse);
  });

  group('the change stream', () {
    test('reloads only for its own day', () async {
      final feed = StreamController<String>.broadcast();
      addTearDown(feed.close);
      final fixture = NightFixture.good(changeFeed: feed);
      fixture.put();
      await pumpEventQueue();
      final base = fixture.loadCount;

      feed.add('2026-12-02');
      await pumpEventQueue();
      expect(fixture.loadCount, base);

      feed.add(nightDayKey);
      await pumpEventQueue();
      expect(fixture.loadCount, base + 1);
    });

    test(
      'an older reload that answers last does not replace the newer night',
      () async {
        final fixture = NightFixture.good();
        final controller = fixture.put();
        await pumpEventQueue();
        final older = Completer<SleepDaySummary>();
        final newer = Completer<SleepDaySummary>();
        final answers = [older.future, newer.future];
        when(
          () => fixture.trends.sleepDay(nightDayKey),
        ).thenAnswer((_) => answers.removeAt(0));
        const newerNight = SleepDaySummary(dayKey: nightDayKey);

        final first = controller.load();
        final second = controller.load();
        newer.complete(newerNight);
        await second;
        older.complete(NightFixture.good().summary!);
        await first;

        expect(controller.summary.value, same(newerNight));
        expect(controller.status.value, LoadStatus.ready);
      },
    );

    test('an older reply cannot cancel the newer load timeout', () {
      fakeAsync((async) {
        final fixture = NightFixture.good();
        final controller = fixture.put();
        async.flushMicrotasks();
        expect(controller.status.value, LoadStatus.ready);

        final older = Completer<SleepDaySummary>();
        final newer = Completer<SleepDaySummary>();
        final answers = <Future<SleepDaySummary>>[older.future, newer.future];
        when(
          () => fixture.trends.sleepDay(nightDayKey),
        ).thenAnswer((_) => answers.removeAt(0));

        unawaited(controller.load());
        unawaited(controller.load());
        expect(controller.status.value, LoadStatus.loading);

        // The older reply lands first. It must not cancel the newer load's
        // timeout, so the newer load still gives up on time.
        older.complete(NightFixture.good().summary!);
        async.flushMicrotasks();
        expect(controller.status.value, LoadStatus.loading);

        async.elapse(const Duration(seconds: 15));
        async.flushMicrotasks();
        expect(controller.status.value, LoadStatus.failed);
        expect(controller.pageState, NightPageState.error);

        newer.complete(NightFixture.good().summary!);
        async.flushMicrotasks();
        expect(controller.status.value, LoadStatus.failed);
      });
    });

    test('an older note reply cannot replace the newer note', () async {
      final fixture = NightFixture.good();
      final controller = fixture.put();
      await pumpEventQueue();
      final older = Completer<DayNotes>();
      final newer = Completer<DayNotes>();
      final answers = <Future<DayNotes>>[older.future, newer.future];
      when(
        () => fixture.notes.fetchDay(nightDayKey),
      ).thenAnswer((_) => answers.removeAt(0));

      final first = controller.load();
      final second = controller.load();
      newer.complete(
        const DayNotes(
          dayKey: nightDayKey,
          notes: {NightController.noteSlot: 'newer'},
        ),
      );
      await second;
      older.complete(
        const DayNotes(
          dayKey: nightDayKey,
          notes: {NightController.noteSlot: 'older'},
        ),
      );
      await first;

      expect(controller.note, 'newer');
    });

    test('a deleted read that lands after a newer load is ignored', () async {
      final fixture = NightFixture.notWorn();
      final controller = fixture.put();
      await pumpEventQueue();
      final older = Completer<DeletedSleepList>();
      final newer = Completer<DeletedSleepList>();
      var reads = 0;
      when(() => fixture.sleep.fetchDeleted()).thenAnswer((_) {
        reads++;
        return reads == 1 ? older.future : newer.future;
      });

      // The older load holds its deleted read open while the newer one starts.
      final first = controller.load();
      while (reads < 1) {
        await Future<void>.delayed(Duration.zero);
      }
      final second = controller.load();
      while (reads < 2) {
        await Future<void>.delayed(Duration.zero);
      }
      newer.complete(
        DeletedSleepList(
          count: 1,
          items: [
            DeletedSleep(
              id: 'slp_new',
              dayKey: notWornDayKey,
              deletedAt: DateTime.utc(2026, 11, 30, 9),
              restoreUntil: DateTime.utc(2026, 12, 7, 9),
            ),
          ],
        ),
      );
      await second;
      older.complete(
        DeletedSleepList(
          count: 1,
          items: [
            DeletedSleep(
              id: 'slp_old',
              dayKey: notWornDayKey,
              deletedAt: DateTime.utc(2026, 11, 30, 9),
              restoreUntil: DateTime.utc(2026, 12, 7, 9),
            ),
          ],
        ),
      );
      await first;

      expect(controller.deletedSleep.value?.id, 'slp_new');
      expect(controller.pageState, NightPageState.deleted);
    });
  });

  group('page state', () {
    test('reads loading before the night arrives', () {
      final controller = NightFixture.loading().put();
      expect(controller.pageState, NightPageState.loading);
      expect(controller.onState, isTrue);
    });

    test('reads a good night with two wakes', () async {
      final controller = NightFixture.good().put();
      await controller.load();
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.pageState, NightPageState.goodNight);
      expect(controller.score, 86);
      expect(controller.sleptMins, 466);
      expect(controller.efficiencyPct, 95);
      expect(controller.inBedMins, 491);
      expect(controller.scoreDelta, 9);
      expect(controller.maxStageMins, 231);
    });

    test('reads a broken night at three wakes', () async {
      final controller = NightFixture.broken().put();
      await controller.load();
      expect(controller.pageState, NightPageState.brokenNight);
      expect(controller.onState, isFalse);
      expect(controller.note, 'woke 4 times');
      expect(controller.scoreDelta, -21);
    });

    test('lets a nap night outrank a broken night', () async {
      final controller = NightFixture.withNaps().put();
      await controller.load();
      expect(controller.pageState, NightPageState.withNaps);
      expect(controller.napSessions, hasLength(2));
      expect(controller.onState, isTrue);
    });

    test('reads a cut timeline before a missing one', () async {
      final controller = NightFixture.cutTimeline().put();
      await controller.load();
      expect(controller.pageState, NightPageState.cutTimeline);
      expect(controller.bars, isNotEmpty);
    });

    test('reads a night without stages', () async {
      final controller = NightFixture.noTimeline().put();
      await controller.load();
      expect(controller.pageState, NightPageState.noTimeline);
      expect(controller.bars, isEmpty);
      expect(controller.maxStageMins, isNull);
    });

    test('reads not worn with no start', () async {
      final controller = NightFixture.notWorn().put();
      await controller.load();
      expect(controller.pageState, NightPageState.notWorn);
      expect(controller.title, 'Tue 1 Dec');
      expect(controller.bars, isEmpty);
    });

    test('reads a failed load as an off day', () async {
      final controller = NightFixture.failed().put();
      await controller.load();
      expect(controller.status.value, LoadStatus.failed);
      expect(controller.pageState, NightPageState.error);
      expect(controller.onState, isFalse);
    });

    test('reads a request past its timeout as a failed load', () {
      fakeAsync((async) {
        final controller = NightFixture.timedOut().put();

        async.elapse(const Duration(milliseconds: 1));
        async.flushMicrotasks();

        expect(controller.status.value, LoadStatus.failed);
        expect(controller.pageState, NightPageState.error);
      });
    });

    test('keeps a null note when the notes request fails', () async {
      final controller = NightFixture.notesFail().put();
      await controller.load();
      expect(controller.pageState, NightPageState.goodNight);
      expect(controller.note, isNull);
    });
  });

  group('timeline', () {
    test('puts the four clock labels a third apart', () async {
      final controller = NightFixture.good().put();
      await controller.load();
      final times = controller.clockTimes;
      expect(times, hasLength(4));
      expect(times.first, controller.startedAt);
      expect(times.last, controller.endedAt);
      expect(times[1].difference(times[0]), times[3].difference(times[2]));
    });

    test('ends the clocks at the last stage of a cut night', () async {
      final controller = NightFixture.cutTimeline().put();
      await controller.load();
      expect(controller.clockTimes.last, controller.stages.last.end);
      expect(controller.timelineEnd, isNot(controller.endedAt));
    });

    test('has no clocks with a zero span', () async {
      final controller = NightFixture.good().put();
      await controller.load();
      controller.summary.value = SleepDaySummary(
        dayKey: nightDayKey,
        startedAt: controller.startedAt,
        endedAt: controller.startedAt,
      );
      expect(controller.clockTimes, isEmpty);
      expect(controller.bars, isEmpty);
    });

    test('clamps bars into the track and skips empty stages', () async {
      final controller = NightFixture.good().put();
      await controller.load();
      final start = controller.startedAt!;
      final end = controller.endedAt!;
      controller.summary.value = SleepDaySummary(
        dayKey: nightDayKey,
        startedAt: start,
        endedAt: end,
        stages: [
          SleepStagePoint(
            start: start.subtract(const Duration(hours: 1)),
            end: start.add(const Duration(hours: 1)),
            type: 5,
          ),
          SleepStagePoint(start: end, end: end, type: 4),
          SleepStagePoint(
            start: end.subtract(const Duration(hours: 1)),
            end: end.add(const Duration(hours: 1)),
            type: 7,
          ),
        ],
      );
      final bars = controller.bars;
      expect(bars, hasLength(2));
      expect(bars.first.left, 0);
      expect(bars.first.kind, SleepStageKind.deep);
      expect(bars.last.left + bars.last.width, 1);
      expect(bars.last.kind, SleepStageKind.awake);
    });
  });

  group('wiring', () {
    test('reads the day key it was built with', () async {
      final controller = NightFixture.broken().put();
      await controller.load();
      expect(controller.dayKey, brokenDayKey);
      expect(controller.title, 'Thu 3 Dec');
    });
  });

  group('a sync run', () {
    const empty = SleepDaySummary(dayKey: nightDayKey);

    /// A page that loaded as not worn, before the night was uploaded.
    Future<(NightFixture, NightController)> drawn() async {
      final fixture = NightFixture.good();
      final controller = fixture.put();
      await pumpEventQueue();
      when(
        () => fixture.trends.sleepDay(nightDayKey),
      ).thenAnswer((_) async => empty);
      await controller.load();
      clearInteractions(fixture.trends);
      when(
        () => fixture.trends.sleepDay(nightDayKey),
      ).thenAnswer((_) async => NightFixture.good().summary!);
      return (fixture, controller);
    }

    test('that uploads reads the night once, with no loading state', () async {
      final (fixture, controller) = await drawn();
      expect(controller.pageState, NightPageState.notWorn);
      final seen = <LoadStatus>[];
      final watching = ever<LoadStatus>(controller.status, seen.add);
      addTearDown(watching.dispose);

      fixture.sync.end(const SyncAccepted());
      await pumpEventQueue();

      expect(controller.pageState, NightPageState.goodNight);
      expect(seen, isEmpty);
      verify(() => fixture.trends.sleepDay(nightDayKey)).called(1);
    });

    test('that fails reads nothing', () async {
      final (fixture, controller) = await drawn();

      fixture.sync.end(const SyncFailed('Stopped'));
      await pumpEventQueue();

      verifyNever(() => fixture.trends.sleepDay(nightDayKey));
      expect(controller.pageState, NightPageState.notWorn);
    });

    test('keeps the shown night when the read after it fails', () async {
      final fixture = NightFixture.good();
      final controller = fixture.put();
      await pumpEventQueue();
      when(
        () => fixture.trends.sleepDay(nightDayKey),
      ).thenAnswer((_) async => throw StateError('down'));

      fixture.sync.end(const SyncAccepted());
      await pumpEventQueue();

      expect(controller.pageState, NightPageState.goodNight);
    });

    test('an older load cannot replace the read after it', () async {
      final fixture = NightFixture.good();
      final controller = fixture.put();
      await pumpEventQueue();
      final older = Completer<SleepDaySummary>();
      final answers = <Future<SleepDaySummary>>[
        older.future,
        Future.value(NightFixture.good().summary!),
      ];
      when(
        () => fixture.trends.sleepDay(nightDayKey),
      ).thenAnswer((_) => answers.removeAt(0));

      final first = controller.load();
      fixture.sync.end(const SyncAccepted());
      await pumpEventQueue();
      older.complete(empty);
      await first;

      expect(controller.pageState, NightPageState.goodNight);
    });
  });
}
