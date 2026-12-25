import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/check_in.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/notifications/phone_reminders_service.dart';
import 'package:heliolytics/data/services/notifications/reminder_rules.dart';
import 'package:heliolytics/data/services/notifications/reminder_scheduler.dart';
import 'package:heliolytics/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/storage/sync_clocks_storage.dart';

import '../../../support/memory_settings.dart';
import 'reminder_test_support.dart';

class _MockSleep extends Mock implements SleepService {}

class _MockCheckIns extends Mock implements CheckInsService {}

/// Weekday wake at [wake], weekend at 09:30, every night on.
SleepPlan _plan(String wake) => SleepPlan(
  wakeWeekday: wake,
  wakeWeekend: '09:30',
  bedtime: '23:00',
  daysMask: '1111111',
);

void main() {
  late SettingsStore store;
  late FakeReminderPlugin plugin;
  late SyncClocksStorage clocks;
  late CheckInPendingStorage pending;
  late _MockSleep sleep;
  late _MockCheckIns checkIns;
  late DateTime now;
  var onboarded = true;
  final syncId = Reminder.oldSync.post!.id;
  final checkInId = Reminder.checkIn.post!.id;

  /// A service as a fresh app start builds it.
  PhoneRemindersService start() => PhoneRemindersService(
    reminders: ReminderScheduler(
      store: store,
      plugin: plugin,
      permission: FakeNotificationPermission(),
      now: () => now,
    ),
    store: store,
    clocks: clocks,
    pending: pending,
    checkIns: checkIns,
    sleep: sleep,
    onboarded: () => onboarded,
    now: () => now,
  );

  setUp(() async {
    store = await openMemorySettings();
    plugin = FakeReminderPlugin();
    clocks = SyncClocksStorage(store);
    pending = CheckInPendingStorage(store);
    sleep = _MockSleep();
    checkIns = _MockCheckIns();
    onboarded = true;
    when(sleep.fetchPlan).thenAnswer((_) async => const SleepPlan());
    when(() => checkIns.fetchDay(any())).thenAnswer(
      (call) async => CheckIn(dayKey: call.positionalArguments[0] as String),
    );
    // Thursday 10 December, 07:00 IST.
    now = ist(10, 7);
  });

  test('every channel exists after start', () async {
    await start().start();

    expect(
      plugin.android.created,
      [for (final reminder in Reminder.values) reminder.channel.id],
    );
  });

  test('old sync is scheduled a day ahead and moved by the next', () async {
    await clocks.saveSyncDone(ist(10, 9));
    await start().sync();
    expect(plugin.scheduled[syncId], ist(11, 9));

    await clocks.saveSyncDone(ist(10, 18));
    await start().sync();
    expect(plugin.scheduled[syncId], ist(11, 18));
  });

  test('old sync due at night waits for the morning', () async {
    now = ist(10, 23);
    await clocks.saveSyncDone(now);
    await start().sync();

    expect(plugin.scheduled[syncId], ist(12, 8));
  });

  test('old sync comes once, and the next sync removes it', () async {
    await clocks.saveSyncDone(ist(10, 9));
    await start().sync();
    plugin.fire(ist(11, 9));
    now = ist(11, 12);
    await start().sync();
    plugin.shown.remove(syncId);
    await start().sync();
    expect(plugin.shown.keys, isNot(contains(syncId)));
    expect(plugin.scheduled.keys, isNot(contains(syncId)));
  });

  test('the check-in needs no sync: 09:00 while no plan is on', () async {
    await start().sync();

    expect(plugin.scheduled[checkInId], ist(10, 9));
  });

  test('an hour after wake, by the day of the week', () async {
    when(sleep.fetchPlan).thenAnswer((_) async => _plan('06:30'));
    await start().sync();
    expect(plugin.scheduled[checkInId], ist(10, 7, 30));

    // Friday noon: the next is Saturday, on the weekend wake time.
    now = ist(11, 12, 30);
    await start().sync();
    expect(plugin.scheduled[checkInId], ist(12, 10, 30));
  });

  test('a changed wake time moves the scheduled one', () async {
    when(sleep.fetchPlan).thenAnswer((_) async => _plan('07:00'));
    await start().sync();
    expect(plugin.scheduled[checkInId], ist(10, 8));

    when(sleep.fetchPlan).thenAnswer((_) async => _plan('08:00'));
    await start().sync();
    expect(plugin.scheduled[checkInId], ist(10, 9));
  });

  test('answering at 08:30 schedules tomorrow', () async {
    final service = start();
    await service.start();
    expect(plugin.scheduled[checkInId], ist(10, 9));

    now = ist(10, 8, 30);
    await pending.save('2026-12-10', 4);
    await service.sync();
    await pending.clear('2026-12-10');
    await start().sync();

    expect(plugin.scheduled[checkInId], ist(11, 9));
  });

  test('a check-in the server already has moves to tomorrow', () async {
    when(() => checkIns.fetchDay(any())).thenAnswer(
      (_) async => const CheckIn(dayKey: '2026-12-10', score: 3),
    );
    await start().sync();

    expect(plugin.scheduled[checkInId], ist(11, 9));
  });

  test('a phone restart keeps the one that is due', () async {
    await start().sync();
    now = ist(10, 8, 50);
    await start().sync();

    expect(plugin.scheduled[checkInId], ist(10, 9));
    expect(plugin.shown, isEmpty);
  });

  test('a shown one stays until noon and is not sent again', () async {
    await start().sync();
    plugin.fire(ist(10, 9));
    now = ist(10, 10);
    await start().sync();
    expect(plugin.shown.keys, [checkInId]);
    expect(plugin.posts, 1);

    now = ist(10, 12);
    await start().sync();
    expect(plugin.shown, isEmpty);
    expect(plugin.scheduled[checkInId], ist(11, 9));
  });

  test('opened after the time with none scheduled asks tomorrow', () async {
    now = ist(10, 10);
    await start().sync();

    expect(plugin.shown, isEmpty);
    expect(plugin.scheduled[checkInId], ist(11, 9));
  });

  test('nothing before onboarding', () async {
    onboarded = false;
    await start().sync();

    expect(plugin.scheduled, isEmpty);
  });
}
