import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/strap_wake_alarm.dart';
import 'package:heliolytics/app/data/models/wake_buzz_pattern.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/storage/wake_buzz_storage.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/wake_buzz_controller.dart';

import '../sleep_plan_test_support.dart';

void main() {
  late MockSleepService sleep;
  late MockNotesService notes;
  late MockBandSessionService band;
  late Rx<BandSessionSnapshot> snapshot;
  late WakeBuzzStorage settings;
  late String today;

  setUpAll(() {
    registerFallbackValue(BandSessionOp.none);
  });

  setUp(() async {
    sleep = MockSleepService();
    notes = MockNotesService();
    band = MockBandSessionService();
    snapshot = bandSnapshot();
    settings = await wakeBuzzStorage();
    today = sleepToday;
    when(() => sleep.fetchPlan()).thenAnswer((_) async => planFixture());
    when(() => sleep.fetchWakeAlarm()).thenAnswer(
      (_) async => const StrapWakeAlarm(enabled: true, onStrap: true),
    );
    when(() => notes.fetchDay(any())).thenAnswer((_) async => notesFixture());
    when(() => band.snapshot).thenAnswer((_) => snapshot);
    when(() => band.open(any())).thenThrow(
      const BandUnavailable('No strap paired', failure: BandFailure.notPaired),
    );
  });

  WakeBuzzController controller() => WakeBuzzController(
    sleep: sleep,
    notes: notes,
    settings: settings,
    band: band,
    today: () => today,
  );

  Future<WakeBuzzController> loaded({
    bool enabled = false,
    BandLinkState link = BandLinkState.connected,
    bool? onStrap = true,
  }) async {
    if (enabled) await settings.setEnabled(true);
    if (onStrap == null) {
      when(() => sleep.fetchWakeAlarm()).thenThrow(Exception('capability'));
    } else {
      when(() => sleep.fetchWakeAlarm()).thenAnswer(
        (_) async => StrapWakeAlarm(enabled: true, onStrap: onStrap),
      );
    }
    snapshot.value = BandSessionSnapshot(linkState: link);
    final result = controller();
    await result.load();
    return result;
  }

  test('the alarm starts off', () async {
    final page = await loaded();

    expect(page.pageState, WakeBuzzPageState.off);
    expect(page.enabled.value, isFalse);
    expect(page.followPlan.value, isTrue);
  });

  test('an off alarm stays off while the strap is away', () async {
    final page = await loaded(link: BandLinkState.disconnected);

    expect(page.pageState, WakeBuzzPageState.off);
  });

  test('an on alarm the strap holds is the on state', () async {
    final page = await loaded(enabled: true);

    expect(page.pageState, WakeBuzzPageState.on);
    expect(page.onStrap, isTrue);
  });

  test('an on alarm with no link is the strap lost state', () async {
    final page = await loaded(enabled: true, link: BandLinkState.disconnected);

    expect(page.pageState, WakeBuzzPageState.strapLost);
    expect(page.strapLost, isTrue);
  });

  test('an on alarm the strap does not hold is the strap lost state', () async {
    final page = await loaded(enabled: true, onStrap: false);

    expect(page.pageState, WakeBuzzPageState.strapLost);
    expect(page.onStrap, isFalse);
  });

  test('an unreadable alarm capability keeps the alarm on the strap', () async {
    final page = await loaded(enabled: true, onStrap: null);

    expect(page.pageState, WakeBuzzPageState.on);
    expect(page.onStrap, isTrue);
  });

  test('the loading state stays until the plan answers', () async {
    final answer = Completer<void>();
    when(() => sleep.fetchPlan()).thenAnswer((_) async {
      await answer.future;
      return planFixture();
    });
    final page = controller();
    unawaited(page.load());

    expect(page.pageState, WakeBuzzPageState.loading);

    answer.complete();
    await Future<void>.delayed(Duration.zero);
    expect(page.pageState, isNot(WakeBuzzPageState.loading));
  });

  test('a plan failure is the failed state while following the plan', () async {
    when(() => sleep.fetchPlan()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/sleep-plan',
      ),
    );
    final page = controller();
    await page.load();

    expect(page.pageState, WakeBuzzPageState.failed);
  });

  test('a plan failure without a follow plan still draws the alarm', () async {
    when(() => sleep.fetchPlan()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/sleep-plan',
      ),
    );
    await settings.setEnabled(true);
    await settings.setFollowPlan(false);
    final page = controller();
    await page.load();

    expect(page.pageState, WakeBuzzPageState.on);
  });

  test('a not configured plan is the failed state', () async {
    when(() => sleep.fetchPlan()).thenThrow(
      const ApiException(
        type: ApiFailureType.notConfigured,
        path: '/api/sleep-plan',
      ),
    );
    final page = controller();
    await page.load();

    expect(page.pageState, WakeBuzzPageState.failed);
  });

  test('following the plan takes the weekend wake on a Saturday', () async {
    final page = await loaded(enabled: true);

    expect(page.time, '08:00');
    expect(page.planWake, '08:00');
    expect(page.canEditTime, isFalse);
  });

  test('following the plan takes the weekday wake on a Friday', () async {
    today = sleepFriday;
    final page = await loaded(enabled: true);

    expect(page.time, '06:30');
  });

  test('following the plan takes its repeat days', () async {
    final page = await loaded(enabled: true);

    expect(page.days, [true, true, true, true, true, false, false]);
    expect(page.repeatDays, 5);
    expect(page.everyDay, isFalse);
  });

  test('without the follow plan the stored time and days are drawn', () async {
    await settings.setFollowPlan(false);
    await settings.setTime('07:15');
    await settings.setDaysMask('1111111');
    final page = await loaded(enabled: true);

    expect(page.time, '07:15');
    expect(page.canEditTime, isTrue);
    expect(page.everyDay, isTrue);
  });

  test('the time edits wait while the alarm follows the plan', () async {
    final page = await loaded(enabled: true);

    await page.setTime('09:00');

    expect(page.storedTime, '06:30');
    expect(page.time, '08:00');
  });

  test('the time edits land without the follow plan', () async {
    await settings.setFollowPlan(false);
    final page = await loaded(enabled: true);

    await page.setTime('09:00');

    expect(page.storedTime, '09:00');
    expect(page.time, '09:00');
  });

  test('the day edits wait while the alarm follows the plan', () async {
    final page = await loaded(enabled: true);

    await page.setDaysMask('1111111');

    expect(settings.daysMask.value, '0000000');
  });

  test('the pattern row draws the Rise bars', () async {
    final page = await loaded();

    expect(page.pattern.value, WakeBuzzPattern.rise);
    expect(page.patternBars, [300, 200, 300, 200, 600]);
  });

  test('removing the alarm turns it off', () async {
    final page = await loaded(enabled: true);

    await page.removeAlarm();

    expect(page.pageState, WakeBuzzPageState.off);
  });

  test('the note comes from its slot and a failure leaves it null', () async {
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => notesFixture('plan wake is 06:30'));
    final page = await loaded();

    expect(page.note, 'plan wake is 06:30');

    when(() => notes.fetchDay(any())).thenThrow(Exception('offline'));
    final failed = await loaded();
    expect(failed.note, isNull);
  });

  test('a retry on the strap swallows a connection failure', () async {
    final page = await loaded(enabled: true);

    await page.retryStrap();

    verify(() => band.open(BandSessionOp.strapConfig)).called(1);
    expect(page.pageState, WakeBuzzPageState.on);
  });

  test('a load that started on another day publishes nothing', () async {
    final firstAnswer = Completer<void>();
    when(() => sleep.fetchPlan()).thenAnswer((_) async {
      await firstAnswer.future;
      return planFixture(wakeWeekday: '09:00');
    });
    final page = controller();
    unawaited(page.load());

    today = sleepFriday;
    when(
      () => sleep.fetchPlan(),
    ).thenAnswer((_) async => planFixture(wakeWeekday: '05:00'));
    await page.load();
    firstAnswer.complete();
    await Future<void>.delayed(Duration.zero);

    expect(page.dayKey.value, sleepFriday);
    expect(page.time, '05:00');
  });
}
