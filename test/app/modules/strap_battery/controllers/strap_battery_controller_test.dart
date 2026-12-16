import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/data/models/battery_history.dart';
import 'package:heliolytics/app/data/models/strap_battery_reminder.dart';
import 'package:heliolytics/app/data/models/strap_battery_status.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/battery/battery_history_service.dart';
import 'package:heliolytics/app/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/app/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/strap_health_config_service.dart';
import 'package:heliolytics/app/modules/strap_battery/controllers/strap_battery_controller.dart';

class _MockBand extends Mock implements BandSessionService {}

class _MockHistory extends Mock implements BatteryHistoryService {}

class _MockAuth extends Mock implements AuthKeyStorage {}

class _MockHealth extends Mock implements StrapHealthConfigService {}

class _MockReminder extends Mock implements StrapBatteryReminderService {}

/// 14:30 IST on 11 December 2026.
final DateTime _now = DateTime.utc(2026, 12, 11, 9);

BatteryHistory _history({
  double drain = 9,
  List<int> levels = const [
    96,
    87,
    78,
    69,
    60,
    51,
    42,
    33,
    24,
    15,
    6,
    100,
    93,
    84,
  ],
  int charges = 2,
}) => BatteryHistory(
  from: '2026-11-28',
  to: '2026-12-11',
  points: [
    for (var index = 0; index < levels.length; index++)
      BatteryHistoryPoint(
        at: DateTime.utc(
          2026,
          11,
          28 + index,
          18,
        ).subtract(const Duration(seconds: istOffsetSec)),
        level: levels[index],
        chargeState: levels[index] > (index == 0 ? 100 : levels[index - 1])
            ? 1
            : 0,
      ),
  ],
  drainPerDayPct: drain,
  charges14: charges,
);

class _Fixture {
  _Fixture({
    BandSessionSnapshot bandState = const BandSessionSnapshot(
      linkState: BandLinkState.connected,
    ),
    StrapBatteryStatus? battery,
    int? savedLevel = 84,
    bool offline = false,
    BatteryHistory? history,
    Object? historyError,
    StrapHealthConfigState? healthState,
    StrapBatteryReminder? reminder,
    Object? reminderError,
  }) : bandRx = Rx<BandSessionSnapshot>(bandState),
       batteryRx = Rxn<StrapBatteryStatus>(battery),
       historyValue = history ?? _history(),
       historyError = historyError,
       reminderValue =
           reminder ??
           StrapBatteryReminder(
             enabled: true,
             sentAt: DateTime.utc(2026, 12, 11, 8, 55),
           ),
       reminderError = reminderError,
       healthRx = Rx<StrapHealthConfigState>(
         healthState ??
             const StrapHealthConfigState(
               phase: StrapHealthConfigPhase.ready,
               config: HealthConfigSnapshot(
                 version: 1,
                 spo2AllDay: true,
                 sleepBreathing: false,
                 spo2LowAlert: 85,
               ),
             ),
       ) {
    when(() => band.snapshot).thenReturn(bandRx);
    when(() => band.batteryStatus).thenReturn(batteryRx);
    when(() => auth.readBattery()).thenAnswer((_) async => savedLevel);
    when(
      () => auth.readLastFetchAt(),
    ).thenAnswer((_) async => DateTime.utc(2026, 12, 11, 8, 48));
    when(() => health.state).thenReturn(healthRx);
    when(() => reminderService.fetch()).thenAnswer((_) async {
      final error = reminderError;
      if (error != null) throw error;
      return reminderValue;
    });
    when(() => reminderService.setEnabled(any())).thenAnswer(
      (call) async => StrapBatteryReminder(
        enabled: call.positionalArguments.first as bool,
        sentAt: reminderValue.sentAt,
      ),
    );
    when(() => reminderService.setSnoozed(at: any(named: 'at'))).thenAnswer(
      (call) async => StrapBatteryReminder(
        enabled: reminderValue.enabled,
        sentAt: reminderValue.sentAt,
        snoozedAt: call.namedArguments[#at] as DateTime,
      ),
    );
    when(() => health.setAllDay(any())).thenAnswer((_) async {});
    connectivity.offline.value = offline;
    when(
      () => historyService.fetch(
        from: any(named: 'from'),
        to: any(named: 'to'),
      ),
    ).thenAnswer((_) async {
      final error = historyError;
      if (error != null) throw error;
      return historyValue;
    });
  }

  final _MockBand band = _MockBand();
  final _MockHistory historyService = _MockHistory();
  final _MockAuth auth = _MockAuth();
  final _MockHealth health = _MockHealth();
  final _MockReminder reminderService = _MockReminder();
  final ConnectivityState connectivity = ConnectivityState();
  final Rx<BandSessionSnapshot> bandRx;
  final Rxn<StrapBatteryStatus> batteryRx;
  final Rx<StrapHealthConfigState> healthRx;
  final BatteryHistory historyValue;
  final Object? historyError;
  final StrapBatteryReminder reminderValue;
  final Object? reminderError;

  StrapBatteryController newController() => StrapBatteryController(
    band: band,
    history: historyService,
    auth: auth,
    connectivity: connectivity,
    health: health,
    reminder: reminderService,
    now: () => _now,
  );
}

StrapBatteryStatus _status(int level, {StrapChargeState? charge}) =>
    StrapBatteryStatus(flags: 0, level: level, chargeState: charge);

void main() {
  setUp(() => Get.reset());

  Future<StrapBatteryController> loadedController(_Fixture fixture) async {
    final controller = fixture.newController();
    await controller.loaded;
    return controller;
  }

  group('states', () {
    test('loading before the first load finishes', () {
      final fixture = _Fixture();
      expect(fixture.newController().state, StrapBatteryPageState.loading);
    });

    test('offline when the phone has no network', () async {
      final controller = await loadedController(_Fixture(offline: true));
      expect(controller.state, StrapBatteryPageState.offline);
      expect(controller.footerNote, BatteryFooterNote.offline);
    });

    test('strap away when the link is not connected', () async {
      final controller = await loadedController(
        _Fixture(bandState: const BandSessionSnapshot()),
      );
      expect(controller.state, StrapBatteryPageState.strapAway);
      expect(controller.footerNote, BatteryFooterNote.outOfRange);
    });

    test('unknown when no level was ever read', () async {
      final controller = await loadedController(_Fixture(savedLevel: null));
      expect(controller.state, StrapBatteryPageState.unknown);
      expect(controller.footerNote, BatteryFooterNote.notReadYet);
      expect(controller.daysLeft, isNull);
    });

    test('history failed keeps the level and offers a retry', () async {
      final controller = await loadedController(
        _Fixture(historyError: StateError('cloud')),
      );
      expect(controller.state, StrapBatteryPageState.historyFailed);
      expect(controller.shownLevel, 84);
      expect(controller.footerNote, BatteryFooterNote.tryAgain);
      expect(controller.drainPerDay, isNull);
    });

    test('charging when the strap reports it', () async {
      final controller = await loadedController(
        _Fixture(battery: _status(62, charge: StrapChargeState.charging)),
      );
      expect(controller.state, StrapBatteryPageState.charging);
      expect(controller.footerNote, BatteryFooterNote.toppingUp);
    });

    test('critical at 5 percent or less', () async {
      final controller = await loadedController(
        _Fixture(battery: _status(5), history: _history(drain: 8)),
      );
      expect(controller.state, StrapBatteryPageState.critical5);
      expect(controller.footerNote, BatteryFooterNote.chargeNow);
    });

    test('low at 15 percent or less', () async {
      final controller = await loadedController(_Fixture(battery: _status(15)));
      expect(controller.state, StrapBatteryPageState.low15);
      expect(controller.daysLeft, 1);
      expect(controller.footerNote, BatteryFooterNote.chargeTonight);
    });

    test('draining fast when the last drop is twice the usual one', () async {
      final controller = await loadedController(
        _Fixture(
          battery: _status(61),
          history: _history(
            drain: 9,
            levels: const [90, 84, 78, 72, 66, 60, 54, 48, 42, 36, 30, 24, 2],
          ),
        ),
      );
      expect(controller.state, StrapBatteryPageState.drainingFast);
      expect(controller.footerNote, BatteryFooterNote.thirstyStrap);
      expect(controller.nowDrain, 22);
      expect(controller.usualDrain, 6);
    });

    test('loaded when the level lasts a week or more', () async {
      final controller = await loadedController(_Fixture(battery: _status(84)));
      expect(controller.state, StrapBatteryPageState.loaded);
      expect(controller.daysLeft, 9);
      expect(controller.footerNote, BatteryFooterNote.lastsAllWeek);
    });

    test('loaded with under a week left has no footer line', () async {
      final controller = await loadedController(
        _Fixture(battery: _status(30), history: _history(drain: 9)),
      );
      expect(controller.state, StrapBatteryPageState.loaded);
      expect(controller.daysLeft, 3);
      expect(controller.footerNote, BatteryFooterNote.none);
    });
  });

  group('rules', () {
    test('days left is null when the drain is zero', () async {
      final controller = await loadedController(
        _Fixture(history: _history(drain: 0)),
      );
      expect(controller.daysLeft, isNull);
    });

    test(
      'days left falls back to the saved level when the link has none',
      () async {
        final controller = await loadedController(_Fixture(savedLevel: 45));
        expect(controller.shownLevel, 45);
        expect(controller.daysLeft, 5);
      },
    );

    test('the live level wins over the saved one', () async {
      final controller = await loadedController(
        _Fixture(battery: _status(63), savedLevel: 45),
      );
      expect(controller.shownLevel, 63);
    });

    test('days with a charge are skipped in the drops', () async {
      final controller = await loadedController(
        _Fixture(history: _history(levels: const [90, 81, 72, 100, 91, 82])),
      );
      // The charge day and the day after it are skipped.
      expect(controller.dayDrops, [9, 9, 9]);
    });

    test('the all-day choice falls back to the strap report', () async {
      final controller = await loadedController(
        _Fixture(
          healthState: const StrapHealthConfigState(
            config: HealthConfigSnapshot(
              version: 1,
              spo2AllDay: true,
              sleepBreathing: false,
              spo2LowAlert: null,
            ),
          ),
        ),
      );
      expect(controller.allDayChoice, isTrue);
    });

    test('a saved all-day choice wins over the strap report', () async {
      final controller = await loadedController(
        _Fixture(
          healthState: const StrapHealthConfigState(
            desired: StrapHealthDesiredState(allDay: false),
            config: HealthConfigSnapshot(
              version: 1,
              spo2AllDay: true,
              sleepBreathing: false,
              spo2LowAlert: null,
            ),
          ),
        ),
      );
      expect(controller.allDayChoice, isFalse);
    });

    test('the all-day toggle is sent once per tap', () async {
      final fixture = _Fixture();
      final controller = await loadedController(fixture);
      final gate = Completer<void>();
      when(
        () => fixture.health.setAllDay(any()),
      ).thenAnswer((_) => gate.future);

      final first = controller.setAllDay(false);
      final second = controller.setAllDay(true);
      expect(identical(first, second), isTrue);
      gate.complete();
      await first;

      verify(() => fixture.health.setAllDay(false)).called(1);
      verifyNever(() => fixture.health.setAllDay(true));
    });
  });

  group('reminder', () {
    test('reads the enabled state and the sent label', () async {
      final controller = await loadedController(_Fixture());
      expect(controller.reminderEnabled, isTrue);
      expect(controller.reminderSentLabel, 'Sent 5m ago');
    });

    test('a send in the last minute reads as just now', () async {
      final controller = await loadedController(
        _Fixture(
          reminder: StrapBatteryReminder(
            enabled: true,
            sentAt: DateTime.utc(2026, 12, 11, 8, 59, 40),
          ),
        ),
      );
      expect(controller.reminderSentLabel, 'Sent just now');
    });

    test('no send has no label', () async {
      final controller = await loadedController(
        _Fixture(reminder: const StrapBatteryReminder(enabled: false)),
      );
      expect(controller.reminderSentLabel, isNull);
    });

    test('a failed read leaves the reminder unset', () async {
      final controller = await loadedController(
        _Fixture(reminderError: StateError('no fixture')),
      );
      expect(controller.reminderEnabled, isNull);
      expect(controller.reminderSentLabel, isNull);
    });

    test('toggling stores the new value', () async {
      final fixture = _Fixture();
      final controller = await loadedController(fixture);

      await controller.setReminder(false);

      expect(controller.reminderEnabled, isFalse);
      verify(() => fixture.reminderService.setEnabled(false)).called(1);
    });

    test('a second tap while a write is open returns the open one', () async {
      final fixture = _Fixture();
      final controller = await loadedController(fixture);
      final gate = Completer<StrapBatteryReminder>();
      when(
        () => fixture.reminderService.setEnabled(any()),
      ).thenAnswer((_) => gate.future);

      final first = controller.setReminder(false);
      final second = controller.setReminder(true);
      expect(identical(first, second), isTrue);
      gate.complete(const StrapBatteryReminder(enabled: false));
      await first;

      expect(controller.reminderEnabled, isFalse);
      verifyNever(() => fixture.reminderService.setEnabled(true));
    });

    test('a failed toggle keeps the old value', () async {
      final fixture = _Fixture();
      final controller = await loadedController(fixture);
      when(() => fixture.reminderService.setEnabled(any())).thenAnswer(
        (_) => Future<StrapBatteryReminder>.error(StateError('write failed')),
      );

      await controller.setReminder(false);

      expect(controller.reminderEnabled, isTrue);
    });

    test(
      'snooze records the tap time without changing the last send',
      () async {
        final fixture = _Fixture();
        final controller = await loadedController(fixture);

        await controller.snoozeReminder();

        verify(() => fixture.reminderService.setSnoozed(at: _now)).called(1);
        expect(controller.snoozedAt, _now);
        expect(controller.reminderSentLabel, 'Sent 5m ago');
      },
    );
  });

  group('guards', () {
    test('a stale history reply does not replace a newer one', () async {
      final fixture = _Fixture();
      final first = Completer<BatteryHistory>();
      final second = Completer<BatteryHistory>();
      var calls = 0;
      when(
        () => fixture.historyService.fetch(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).thenAnswer((_) {
        calls++;
        return calls == 2 ? second.future : first.future;
      });

      final controller = fixture.newController();
      final retry = controller.retryHistory();
      second.complete(_history(drain: 20));
      await retry;
      first.complete(_history(drain: 3));
      await Future<void>.delayed(Duration.zero);

      expect(controller.drainPerDay, 20);
    });

    test('a retry while one is open returns the open one', () async {
      fakeAsync((async) {
        final fixture = _Fixture();
        final gate = Completer<BatteryHistory>();
        when(
          () => fixture.historyService.fetch(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).thenAnswer((_) => gate.future);
        final controller = fixture.newController();
        async.flushMicrotasks();

        final first = controller.retryHistory();
        final second = controller.retryHistory();
        expect(identical(first, second), isTrue);
        gate.complete(_history());
        async.flushMicrotasks();
        verify(
          () => fixture.historyService.fetch(
            from: any(named: 'from'),
            to: any(named: 'to'),
          ),
        ).called(2);
      });
    });

    test('a retry clears the failed state', () async {
      var failed = true;
      final fixture = _Fixture();
      when(
        () => fixture.historyService.fetch(
          from: any(named: 'from'),
          to: any(named: 'to'),
        ),
      ).thenAnswer((_) async {
        if (failed) throw StateError('cloud');
        return _history();
      });

      final controller = fixture.newController();
      await controller.loaded;
      expect(controller.state, StrapBatteryPageState.historyFailed);

      failed = false;
      await controller.retryHistory();
      expect(controller.historyFailed.value, isFalse);
      expect(controller.state, StrapBatteryPageState.loaded);
    });

    test('read strap refreshes the live level once per tap', () async {
      fakeAsync((async) {
        final fixture = _Fixture();
        final controller = fixture.newController();
        async.flushMicrotasks();

        fixture.batteryRx.value = _status(42);
        final first = controller.readStrap();
        final second = controller.readStrap();
        expect(identical(first, second), isTrue);
        async.flushMicrotasks();
        expect(controller.shownLevel, 42);
      });
    });
  });
}
