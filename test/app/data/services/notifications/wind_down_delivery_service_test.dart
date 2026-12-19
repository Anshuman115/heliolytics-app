import 'dart:async';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/app/data/services/notifications/wind_down_delivery_service.dart';
import 'package:heliolytics/app/data/services/storage/wind_down_reminder_storage.dart';
import 'package:heliolytics/app/data/services/strap/alarms/strap_alarm_service.dart';

import '../../../../support/fake_alarm_strap.dart';
import '../../../../support/memory_settings.dart';
import '../../../modules/sleep_plan/sleep_plan_test_support.dart'
    show planFixture;

class _Scheduled {
  _Scheduled(this.id, this.at, this.body, this.mode, this.repeat);

  final int id;
  final tz.TZDateTime at;
  final String? body;
  final AndroidScheduleMode mode;
  final DateTimeComponents? repeat;
}

class _FakePlugin extends Fake implements FlutterLocalNotificationsPlugin {
  final Map<int, _Scheduled> pending = {};
  final List<int> cancelled = [];
  int initialized = 0;

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback?
    onDidReceiveBackgroundNotificationResponse,
  }) async {
    initialized++;
    return true;
  }

  @override
  Future<void> cancel({required int id, String? tag}) async {
    cancelled.add(id);
    pending.remove(id);
  }

  @override
  Future<void> zonedSchedule({
    required int id,
    required tz.TZDateTime scheduledDate,
    required NotificationDetails notificationDetails,
    required AndroidScheduleMode androidScheduleMode,
    String? title,
    String? body,
    String? payload,
    DateTimeComponents? matchDateTimeComponents,
  }) async {
    pending[id] = _Scheduled(
      id,
      scheduledDate,
      body,
      androidScheduleMode,
      matchDateTimeComponents,
    );
  }
}

class _MockSleep extends Mock implements SleepService {}

class _MockPermission extends Mock implements NotificationPermission {}

/// Monday 7 December 2026, 14:00 IST.
final DateTime _now = DateTime.utc(2026, 12, 7, 8, 30);

class _Rig {
  _Rig({SleepPlan? plan, bool granted = true}) {
    planNow = plan ?? planFixture();
    when(() => sleep.fetchPlan()).thenAnswer((_) async {
      planCalls++;
      final error = planError;
      if (error != null) throw error;
      return planNow;
    });
    when(() => sleep.changes).thenAnswer((_) => changes.stream);
    when(() => permission.isGranted()).thenAnswer((_) async => allowed);
    allowed = granted;
  }

  final _MockSleep sleep = _MockSleep();
  final _MockPermission permission = _MockPermission();
  final StreamController<String> changes = StreamController<String>.broadcast();
  final _FakePlugin plugin = _FakePlugin();
  final FakeAlarmStrap strap = FakeAlarmStrap();
  late final FakeAlarmBand band = FakeAlarmBand(strap);
  late final StrapAlarmService alarms = StrapAlarmService(
    band: band,
    now: () => _now,
    log: (_) {},
  );
  final List<String> log = [];
  late SleepPlan planNow;
  Object? planError;
  int planCalls = 0;
  bool allowed = true;
  late WindDownReminderStorage settings;
  WindDownDeliveryService? service;

  Future<WindDownDeliveryService> start({
    bool enabled = true,
    bool phone = true,
    bool strapBuzz = true,
    WindDownReminderStorage? existing,
  }) async {
    settings = existing ?? WindDownReminderStorage(testSettings);
    if (existing == null) {
      await settings.setEnabled(enabled);
      await settings.setPhoneBuzz(phone);
      await settings.setStrapBuzz(strapBuzz);
    }
    final built = WindDownDeliveryService(
      sleep: sleep,
      settings: settings,
      notifications: permission,
      alarms: alarms,
      plugin: plugin,
      now: () => _now,
      log: log.add,
    );
    service = built;
    await built.start();
    return built;
  }

  /// A plan change as the sleep service announces it.
  Future<void> changePlan(SleepPlan plan) async {
    planNow = plan;
    changes.add('2026-12-07');
    await Future<void>.delayed(Duration.zero);
    await service!.sync();
  }
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  String ist(tz.TZDateTime at) =>
      '${at.year}-${at.month.toString().padLeft(2, '0')}-'
      '${at.day.toString().padLeft(2, '0')} '
      '${at.hour.toString().padLeft(2, '0')}:'
      '${at.minute.toString().padLeft(2, '0')} ${at.timeZoneName}';

  group('the phone notification', () {
    test('is set at lights out minus the lead on each plan evening', () async {
      final rig = _Rig();
      await rig.start();

      expect(rig.plugin.pending.keys.toList()..sort(), [
        3411,
        3412,
        3413,
        3414,
        3417,
      ]);
      final monday = rig.plugin.pending[3411]!;
      expect(ist(monday.at), '2026-12-07 22:00 IST');
      expect(ist(rig.plugin.pending[3417]!.at), '2026-12-13 22:00 IST');
      expect(monday.body, 'Lights out at 22:45');
      expect(monday.repeat, DateTimeComponents.dayOfWeekAndTime);
      expect(monday.mode, AndroidScheduleMode.inexactAllowWhileIdle);
    });

    test('a time already past today rolls to the next matching day', () async {
      final rig = _Rig(
        plan: planFixture(bedtime: '14:20', windDownLeadMin: 45),
      );
      await rig.start();

      // Monday 13:35 has passed at 14:00: next Monday.
      expect(ist(rig.plugin.pending[3411]!.at), '2026-12-14 13:35 IST');
      expect(ist(rig.plugin.pending[3412]!.at), '2026-12-08 13:35 IST');
    });

    test('a plan change moves the notification', () async {
      final rig = _Rig();
      await rig.start();

      await rig.changePlan(planFixture(bedtime: '23:30', windDownLeadMin: 30));

      expect(ist(rig.plugin.pending[3411]!.at), '2026-12-07 23:00 IST');
      expect(rig.plugin.pending[3411]!.body, 'Lights out at 23:30');
      expect(rig.plugin.pending, hasLength(5));
    });

    test('a plan change to other days drops the days that are gone', () async {
      final rig = _Rig();
      await rig.start();

      await rig.changePlan(planFixture(daysMask: '0000010'));

      expect(rig.plugin.pending.keys.toList(), [3415]);
    });

    test('switching the reminder off cancels it', () async {
      final rig = _Rig();
      await rig.start();

      await rig.settings.setEnabled(false);
      await rig.service!.sync();

      expect(rig.plugin.pending, isEmpty);
    });

    test('phone buzz off cancels it and leaves the strap alarm', () async {
      final rig = _Rig();
      await rig.start();

      await rig.settings.setPhoneBuzz(false);
      await rig.service!.sync();

      expect(rig.plugin.pending, isEmpty);
      expect(rig.strap.records, hasLength(1));
    });

    test('a plan with no lights out time cancels it', () async {
      final rig = _Rig();
      await rig.start();

      await rig.changePlan(planFixture(set: false));

      expect(rig.plugin.pending, isEmpty);
    });

    test(
      'denied permission schedules nothing and says so in the log',
      () async {
        final rig = _Rig(granted: false);
        await rig.start();

        expect(rig.plugin.pending, isEmpty);
        expect(rig.log.join('\n'), contains('notifications are not allowed'));
      },
    );

    test('allowing notifications later schedules on the next sync', () async {
      final rig = _Rig(granted: false);
      final service = await rig.start();
      rig.allowed = true;

      await service.sync();

      expect(rig.plugin.pending, hasLength(5));
    });

    test('an unchanged plan does not schedule again', () async {
      final rig = _Rig();
      final service = await rig.start();
      rig.plugin.cancelled.clear();

      await service.sync();

      expect(rig.plugin.cancelled, isEmpty);
    });

    test('a plan that cannot be read leaves what is scheduled', () async {
      final rig = _Rig();
      final service = await rig.start();
      rig.planError = StateError('offline');

      await service.sync();

      expect(rig.plugin.pending, hasLength(5));
      expect(rig.strap.records, hasLength(1));
    });
  });

  group('the strap alarm', () {
    test('is added at the same time on the same days', () async {
      final rig = _Rig();
      await rig.start();

      expect(
        hexOf(rig.strap.writes.single),
        '03 01 04 00 16 00 4f 00 00 00 01 00',
      );
      expect(rig.settings.strapAlarm.value!.index, 0);
    });

    test(
      'a plan change moves both the notification and the strap alarm',
      () async {
        final rig = _Rig();
        await rig.start();

        await rig.changePlan(
          planFixture(bedtime: '23:30', windDownLeadMin: 30),
        );

        expect(rig.strap.records, hasLength(1));
        expect(
          hexOf(rig.strap.writes.last),
          '07 01 04 00 17 00 4f 00 00 00 01 00',
        );
        expect(ist(rig.plugin.pending[3411]!.at), '2026-12-07 23:00 IST');
        expect(rig.strap.opcodeCount(0x03), 1, reason: 'no second alarm');
      },
    );

    test('off cancels both and deletes the strap alarm', () async {
      final rig = _Rig();
      await rig.start();

      await rig.settings.setEnabled(false);
      await rig.service!.sync();

      expect(rig.plugin.pending, isEmpty);
      expect(rig.strap.records, isEmpty);
      expect(hexOf(rig.strap.writes.last), '05 01 00');
      expect(rig.settings.strapAlarm.value, isNull);
    });

    test('strap buzz off deletes only the strap alarm', () async {
      final rig = _Rig();
      await rig.start();

      await rig.settings.setStrapBuzz(false);
      await rig.service!.sync();

      expect(rig.strap.records, isEmpty);
      expect(rig.plugin.pending, hasLength(5));
    });

    test('still works when notifications are denied', () async {
      final rig = _Rig(granted: false);
      await rig.start();

      expect(rig.plugin.pending, isEmpty);
      expect(rig.strap.records, hasLength(1));
    });

    test('a restart keeps the record and adds nothing', () async {
      final rig = _Rig();
      await rig.start();
      final writes = rig.strap.writes.length;

      final again = WindDownDeliveryService(
        sleep: rig.sleep,
        settings: rig.settings,
        notifications: rig.permission,
        alarms: rig.alarms,
        plugin: rig.plugin,
        now: () => _now,
        log: rig.log.add,
      );
      await again.start();

      expect(rig.strap.writes, hasLength(writes));
      expect(rig.strap.records, hasLength(1));
    });

    test('an alarm the user changed is not ours: a new one is added', () async {
      final rig = _Rig();
      await rig.start();
      await rig.alarms.edit(0, hour: 5, minute: 0, repeatMask: 0x01);

      await rig.changePlan(planFixture(bedtime: '23:30'));

      expect(rig.strap.records, hasLength(2));
      expect(rig.strap.records[0]![2], 5, reason: 'the user alarm stays');
    });

    test('an alarm that is gone from the strap is added again', () async {
      final rig = _Rig();
      await rig.start();
      rig.strap.records.clear();

      await rig.changePlan(planFixture(bedtime: '23:30'));

      expect(rig.strap.records, hasLength(1));
    });

    test(
      'a strap that does not answer leaves the notification set and tries again',
      () async {
        final rig = _Rig();
        rig.strap.silentCapabilities = 1;
        await rig.start();

        expect(rig.plugin.pending, hasLength(5));
        expect(rig.settings.strapAlarm.value, isNull);

        await rig.service!.sync();

        expect(rig.strap.records, hasLength(1));
        expect(rig.settings.strapAlarm.value, isNotNull);
      },
    );

    test('a lost add reply is checked before any retry', () async {
      final rig = _Rig();
      rig.strap.loseReplyTo.add(0x03);
      await rig.start();

      await rig.service!.sync();

      expect(rig.strap.opcodeCount(0x03), 1);
      expect(rig.strap.records, hasLength(1));
    });

    test(
      'after midnight lights out sets the alarm on the later calendar day',
      () async {
        final rig = _Rig(
          plan: planFixture(bedtime: '01:30', windDownLeadMin: 45),
        );
        await rig.start();

        // 00:45 on Monday to Friday.
        expect(
          hexOf(rig.strap.writes.single),
          '03 01 04 00 00 2d 1f 00 00 00 01 00',
        );
        expect(ist(rig.plugin.pending[3411]!.at), '2026-12-14 00:45 IST');
      },
    );
  });

  test(
    'a plan change announced by the sleep service schedules by itself',
    () async {
      final rig = _Rig();
      await rig.start();
      rig.planNow = planFixture(bedtime: '23:30', windDownLeadMin: 30);

      rig.changes.add('2026-12-07');
      await Future<void>.delayed(Duration.zero);
      await rig.service!.sync();

      expect(ist(rig.plugin.pending[3411]!.at), '2026-12-07 23:00 IST');
    },
  );
}
