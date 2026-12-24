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

void main() {
  late SettingsStore store;
  late FakeReminderPlugin plugin;
  late SyncClocksStorage clocks;
  late CheckInPendingStorage pending;
  late _MockSleep sleep;
  late _MockCheckIns checkIns;
  late DateTime now;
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
    now: () => now,
  );

  setUp(() async {
    store = await openMemorySettings();
    plugin = FakeReminderPlugin();
    clocks = SyncClocksStorage(store);
    pending = CheckInPendingStorage(store);
    sleep = _MockSleep();
    checkIns = _MockCheckIns();
    when(sleep.fetchPlan).thenAnswer((_) async => const SleepPlan());
    when(() => checkIns.fetchDay(any())).thenAnswer(
      (call) async => CheckIn(dayKey: call.positionalArguments[0] as String),
    );
    now = ist(10, 9);
  });

  test('old sync is scheduled a day ahead and moved by the next', () async {
    await clocks.saveSyncDone(now);
    await start().sync();
    expect(plugin.scheduled[syncId], ist(11, 9));

    now = ist(10, 18);
    await clocks.saveSyncDone(now);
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
    await clocks.saveSyncDone(now);
    await start().sync();
    plugin.fire(ist(11, 9));
    now = ist(11, 12);
    await start().sync();
    await start().sync();
    expect(plugin.shown.keys, [syncId]);

    plugin.shown.clear();
    await start().sync();
    expect(plugin.shown, isEmpty);
    plugin.shown[syncId] = null;

    await clocks.saveSyncDone(now);
    await start().sync();
    expect(plugin.shown, isEmpty);
  });

  test('the check-in waits for the night to sync', () async {
    await clocks.saveSyncDone(ist(9, 20));
    await start().sync();
    expect(plugin.scheduled.keys, isNot(contains(checkInId)));

    await clocks.saveSyncDone(now);
    await start().sync();
    expect(plugin.scheduled[checkInId], ist(10, 9, 30));

    now = ist(10, 9, 20);
    await clocks.saveSyncDone(now);
    await start().sync();
    expect(plugin.scheduled[checkInId], ist(10, 9, 30));
  });

  test('a night synced before wake is asked about at wake', () async {
    now = ist(10, 6);
    await clocks.saveSyncDone(now);
    await start().sync();

    expect(plugin.scheduled[checkInId], ist(10, 8));
  });

  test('giving the check-in cancels it for the day', () async {
    await clocks.saveSyncDone(now);
    final service = start();
    await service.start();
    await pending.save('2026-12-10', 4);
    await service.sync();
    await pending.clear('2026-12-10');
    await start().sync();

    expect(plugin.scheduled.keys, isNot(contains(checkInId)));
  });

  test('a check-in the server already has is not asked for', () async {
    when(() => checkIns.fetchDay(any())).thenAnswer(
      (_) async => const CheckIn(dayKey: '2026-12-10', score: 3),
    );
    await clocks.saveSyncDone(now);
    await start().sync();

    expect(plugin.scheduled.keys, isNot(contains(checkInId)));
  });

  test('yesterday check-in goes at midnight, none after noon', () async {
    await clocks.saveSyncDone(now);
    await start().sync();
    plugin.fire(ist(10, 9, 30));

    now = ist(11, 0, 1);
    await start().sync();
    expect(plugin.shown.keys, isNot(contains(checkInId)));

    now = ist(11, 11, 45);
    await clocks.saveSyncDone(now);
    await start().sync();
    expect(plugin.scheduled.keys, isNot(contains(checkInId)));
  });
}
