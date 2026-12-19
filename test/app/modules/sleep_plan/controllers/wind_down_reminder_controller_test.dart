import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/models/wind_down_pattern.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/wind_down_reminder_controller.dart';

import '../sleep_plan_test_support.dart';
import '../../../../support/memory_settings.dart';

Future<void> _noBody(BandLink link) async {}

void main() {
  late MockSleepService sleep;
  late MockNotesService notes;
  late MockNotificationPermission notifications;
  late MockBandSessionService band;
  late MockVibrationPatternService patterns;
  late MockWindDownDeliveryService delivery;
  late Rx<BandSessionSnapshot> snapshot;
  late WindDownReminderStorage settings;

  setUpAll(() {
    registerFallbackValue(
      const SleepPlanUpdate(
        wakeWeekday: '06:30',
        wakeWeekend: '08:00',
        daysMask: '1111100',
      ),
    );
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(_noBody);
    registerFallbackValue(MockBandLink());
    registerFallbackValue(VibrationSlot.appAlerts);
    registerFallbackValue(
      VibrationPattern.forBuzz(WindDownPattern.twoShort.barMs)!,
    );
  });

  setUp(() async {
    sleep = MockSleepService();
    notes = MockNotesService();
    notifications = MockNotificationPermission();
    band = MockBandSessionService();
    patterns = MockVibrationPatternService();
    delivery = windDownDeliveryMock();
    snapshot = bandSnapshot();
    settings = reminderStorage();
    when(() => sleep.fetchPlan()).thenAnswer((_) async => planFixture());
    when(() => sleep.savePlan(any())).thenAnswer((invocation) async {
      final update = invocation.positionalArguments.first as SleepPlanUpdate;
      return planFixture(windDownLeadMin: update.windDownLeadMin ?? 45);
    });
    when(() => notes.fetchDay(any())).thenAnswer((_) async => notesFixture());
    when(() => notifications.isGranted()).thenAnswer((_) async => true);
    when(() => notifications.request()).thenAnswer((_) async {});
    when(() => band.snapshot).thenAnswer((_) => snapshot);
  });

  Future<WindDownReminderController> loaded({
    bool granted = true,
    BandLinkState link = BandLinkState.connected,
  }) async {
    when(() => notifications.isGranted()).thenAnswer((_) async => granted);
    snapshot.value = BandSessionSnapshot(linkState: link);
    final controller = WindDownReminderController(
      sleep: sleep,
      notes: notes,
      settings: settings,
      notifications: notifications,
      band: band,
      patterns: patterns,
      delivery: delivery,
      today: () => sleepToday,
    );
    await controller.load();
    return controller;
  }

  test('the reminder starts off', () async {
    final controller = await loaded();

    expect(controller.pageState, WindDownPageState.off);
    expect(controller.enabled.value, isFalse);
    expect(controller.leadMin, 45);
  });

  test('a stored switch with both buzzes ready is on', () async {
    await settings.setEnabled(true);
    final controller = await loaded();

    expect(controller.pageState, WindDownPageState.on);
    expect(controller.phoneBuzzOn, isTrue);
    expect(controller.strapBuzzOn, isTrue);
  });

  test('blocked notifications win over the strap state', () async {
    await settings.setEnabled(true);
    final controller = await loaded(
      granted: false,
      link: BandLinkState.disconnected,
    );

    expect(controller.pageState, WindDownPageState.notificationsBlocked);
    expect(controller.phoneBuzzOn, isFalse);
    expect(controller.strapBuzzOn, isFalse);
  });

  test('a disconnected strap is the strap state', () async {
    await settings.setEnabled(true);
    final controller = await loaded(link: BandLinkState.disconnected);

    expect(controller.pageState, WindDownPageState.strapDisconnected);
    expect(controller.phoneBuzzOn, isTrue);
    expect(controller.strapBuzzOn, isFalse);
  });

  test('notification trouble while off keeps the off frame', () async {
    final controller = await loaded(granted: false);

    expect(controller.pageState, WindDownPageState.off);
  });

  test('the pattern sheet is shown over the page and saves', () async {
    await settings.setEnabled(true);
    final controller = await loaded();

    controller.openPatternSheet();
    expect(controller.pageState, WindDownPageState.patternChosen);
    expect(controller.draftPattern.value, WindDownPattern.twoShort);

    controller.selectPattern(WindDownPattern.threeShort);
    await controller.savePattern();

    expect(controller.pageState, WindDownPageState.saved);
    expect(controller.patternSheetOpen.value, isFalse);
    expect(settings.pattern.value, WindDownPattern.threeShort);
    expect(
      testSettings.getString(WindDownReminderStorage.patternKey),
      WindDownPattern.threeShort.wireName,
    );
  });

  test('opening the sheet clears the saved report', () async {
    await settings.setEnabled(true);
    final controller = await loaded();
    controller.openPatternSheet();
    await controller.savePattern();
    expect(controller.pageState, WindDownPageState.saved);

    controller.openPatternSheet();

    expect(controller.pageState, WindDownPageState.patternChosen);
  });

  test('a settings change clears the saved report', () async {
    await settings.setEnabled(true);
    final controller = await loaded();
    controller.openPatternSheet();
    await controller.savePattern();

    await controller.setLeadMin(30);

    expect(controller.pageState, WindDownPageState.on);
  });

  test('the buzz time is lights out minus the lead', () async {
    await settings.setEnabled(true);
    final controller = await loaded();

    expect(controller.lightsOut, '22:45');
    expect(controller.buzzAtMin, 22 * 60);
    expect(controller.buzzAt, '22:00');

    await controller.setLeadMin(30);
    expect(controller.buzzAt, '22:15');
  });

  test('a lead change saves the plan and reports today', () async {
    await settings.setEnabled(true);
    final controller = await loaded();
    SleepPlanUpdate? sent;
    when(() => sleep.savePlan(any())).thenAnswer((invocation) async {
      sent = invocation.positionalArguments.first as SleepPlanUpdate;
      return planFixture(windDownLeadMin: 30);
    });

    await controller.setLeadMin(30);

    expect(sent!.wakeWeekday, '06:30');
    expect(sent!.wakeWeekend, '08:00');
    expect(sent!.daysMask, '1111100');
    expect(sent!.windDownLeadMin, 30);
    expect(controller.leadMin, 30);
    expect(controller.buzzAt, '22:15');
    verify(() => sleep.markChanged(sleepToday)).called(1);
  });

  test('the buzz time wraps past midnight', () async {
    when(
      () => sleep.fetchPlan(),
    ).thenAnswer((_) async => planFixture(bedtime: '00:20'));
    final controller = await loaded();

    expect(controller.buzzAt, '23:35');
  });

  test('a missing plan leaves the buzz time blank', () async {
    when(() => sleep.fetchPlan()).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: SleepService.planPath,
      ),
    );
    final controller = await loaded();

    expect(controller.planStatus.value, LoadStatus.failed);
    expect(controller.buzzAt, isNull);
    expect(controller.pageState, WindDownPageState.off);
  });

  test('the plan wake is the one tomorrow ends the night on', () async {
    WindDownReminderController on(String day) => WindDownReminderController(
      sleep: sleep,
      notes: notes,
      settings: settings,
      notifications: notifications,
      band: band,
      patterns: patterns,
      delivery: delivery,
      today: () => day,
    );
    final saturday = await loaded();
    expect(saturday.tonightWake, '08:00');
    expect(saturday.tonightOff, isTrue);

    final friday = on(sleepFriday);
    await friday.load();
    expect(friday.tonightWake, '08:00');
    expect(friday.tonightOff, isTrue);

    final sunday = on('2026-12-06');
    await sunday.load();
    expect(sunday.tonightWake, '06:30');
    expect(sunday.tonightOff, isFalse);
  });

  test('a night the mask leaves off is off in the reminder', () async {
    when(
      () => sleep.fetchPlan(),
    ).thenAnswer((_) async => planFixture(daysMask: '0111111', bedtime: null));
    final controller = WindDownReminderController(
      sleep: sleep,
      notes: notes,
      settings: settings,
      notifications: notifications,
      band: band,
      patterns: patterns,
      delivery: delivery,
      today: () => '2026-12-06',
    );
    await controller.load();

    expect(controller.tonightOff, isTrue);
    expect(controller.buzzAt, isNull);
    expect(controller.tonightWake, '06:30');
  });

  test('a lead change from 45 to 30 moves the reminder and back', () async {
    await settings.setEnabled(true);
    final controller = await loaded();
    expect(controller.buzzAt, '22:00');

    await controller.setLeadMin(30);
    expect(controller.leadMin, 30);
    expect(controller.buzzAt, '22:15');

    await controller.setLeadMin(45);
    expect(controller.leadMin, 45);
    expect(controller.buzzAt, '22:00');
  });

  test('an older lead save landing late does not win', () async {
    final first = Completer<SleepPlan>();
    final second = Completer<SleepPlan>();
    final replies = [first, second];
    when(
      () => sleep.savePlan(any()),
    ).thenAnswer((_) => replies.removeAt(0).future);
    final controller = await loaded();

    final slow = controller.setLeadMin(30);
    final fast = controller.setLeadMin(15);
    second.complete(planFixture(windDownLeadMin: 15));
    await fast;
    first.complete(planFixture(windDownLeadMin: 30));
    await slow;

    expect(controller.leadMin, 15);
    verify(() => sleep.markChanged(sleepToday)).called(1);
  });

  test('the settings persist through the storage', () async {
    await settings.setEnabled(true);
    final controller = await loaded();

    await controller.setPhoneBuzz(false);
    await controller.setStrapBuzz(false);
    await controller.setLeadMin(15);

    expect(settings.phoneBuzz.value, isFalse);
    expect(settings.strapBuzz.value, isFalse);
    expect(controller.leadMin, 15);
    expect(testSettings.getBool(WindDownReminderStorage.phoneBuzzKey), isFalse);
    expect(testSettings.getBool(WindDownReminderStorage.strapBuzzKey), isFalse);
  });

  test('asking for notifications re-reads the answer', () async {
    await settings.setEnabled(true);
    final controller = await loaded(granted: false);
    expect(controller.pageState, WindDownPageState.notificationsBlocked);

    when(() => notifications.isGranted()).thenAnswer((_) async => true);
    await controller.requestNotifications();

    verify(() => notifications.request()).called(1);
    expect(controller.notificationsGranted.value, isTrue);
    expect(controller.pageState, WindDownPageState.on);
  });

  test('a notes failure leaves the hand note null', () async {
    when(() => notes.fetchDay(any())).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/notes'),
    );
    final controller = await loaded();

    expect(controller.note, isNull);
  });

  test('the served hand note reads for the row slot', () async {
    when(
      () => notes.fetchDay(any()),
    ).thenAnswer((_) async => notesFixture('45 min to unwind'));
    final controller = await loaded();

    expect(controller.note, '45 min to unwind');
  });

  test('the test buzz plays the chosen pattern on the strap', () async {
    final link = MockBandLink();
    when(
      () => patterns.buzz(
        any(),
        slot: any(named: 'slot'),
        pattern: any(named: 'pattern'),
      ),
    ).thenAnswer((_) async {});
    when(() => band.withLink<void>(any(), any())).thenAnswer((
      invocation,
    ) async {
      final body =
          invocation.positionalArguments[1] as Future<void> Function(BandLink);
      await body(link);
    });
    final controller = await loaded();
    controller.openPatternSheet();
    controller.selectPattern(WindDownPattern.oneLong);
    expect(controller.canTestBuzz, isTrue);

    await controller.testBuzz();

    verify(
      () => band.withLink<void>(BandSessionOp.motorProof, any()),
    ).called(1);
    final played =
        verify(
              () => patterns.buzz(
                link,
                slot: VibrationSlot.appAlerts,
                pattern: captureAny(named: 'pattern'),
              ),
            ).captured.single
            as VibrationPattern;
    expect(played.onOffMs, [600, 0]);
    expect(controller.buzzSteps, [600, 0]);
  });

  test('the default pattern is Two short with the strap play steps', () async {
    final controller = await loaded();

    expect(controller.pattern.value, WindDownPattern.twoShort);
    expect(controller.pattern.value.label, 'Two short');
    expect(controller.buzzSteps, [150, 150, 150, 0]);
  });

  test('the test buzz waits for a strap link', () async {
    final controller = await loaded(link: BandLinkState.disconnected);

    expect(controller.canTestBuzz, isFalse);
    await controller.testBuzz();

    verifyNever(() => band.withLink<void>(any(), any()));
    verifyNever(
      () => patterns.buzz(
        any(),
        slot: any(named: 'slot'),
        pattern: any(named: 'pattern'),
      ),
    );
  });

  test('a trailing on step appends a 0 ms off', () {
    expect(VibrationPattern.forBuzz(const [1200])!.onOffMs, [1200, 0]);
    expect(VibrationPattern.forBuzz(const []), isNull);
  });

  test(
    'a load asks the delivery service to bring both reminders up to date',
    () async {
      await loaded();

      verify(() => delivery.sync()).called(1);
    },
  );

  test('allowing notifications asks the delivery service again', () async {
    final controller = await loaded(granted: false);
    clearInteractions(delivery);
    when(() => notifications.request()).thenAnswer((_) async => true);
    when(() => notifications.isGranted()).thenAnswer((_) async => true);

    await controller.requestNotifications();

    verify(() => delivery.sync()).called(greaterThanOrEqualTo(1));
  });
}
