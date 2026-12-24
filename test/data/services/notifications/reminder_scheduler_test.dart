import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/notifications/night_window.dart';
import 'package:heliolytics/data/services/notifications/reminder_rules.dart';
import 'package:heliolytics/data/services/notifications/reminder_scheduler.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';

import '../../../support/memory_settings.dart';
import 'reminder_test_support.dart';

void main() {
  late SettingsStore store;
  late FakeReminderPlugin plugin;
  late FakeNotificationPermission permission;
  late DateTime now;
  final id = Reminder.strapOff.post!.id;

  ReminderScheduler scheduler() => ReminderScheduler(
    store: store,
    plugin: plugin,
    permission: permission,
    now: () => now,
  );

  Future<void> off(ReminderScheduler on) =>
      on.raise(Reminder.strapOff, episode: 'off');

  setUp(() async {
    store = await openMemorySettings();
    plugin = FakeReminderPlugin();
    permission = FakeNotificationPermission();
    now = ist(10, 14);
  });

  test('one post per episode, across a restart in the middle of it', () async {
    await off(scheduler());
    now = ist(10, 15);
    await off(scheduler());

    expect(plugin.posts, 1);
    expect(plugin.shown[id], Reminder.strapOff.payload);
  });

  test('clearing removes it and the next episode posts again', () async {
    final reminders = scheduler();
    await off(reminders);
    await reminders.clear(Reminder.strapOff);
    expect(plugin.shown, isEmpty);

    await off(reminders);
    expect(plugin.posts, 2);
  });

  test('quiet at night, delivered at 08:00', () async {
    now = ist(10, 23);
    await off(scheduler());

    expect(plugin.shown, isEmpty);
    expect(plugin.scheduled[id], ist(11, 8));
  });

  test('a waiting note is removed when its reason goes away', () async {
    now = ist(10, 23);
    final reminders = scheduler();
    await off(reminders);
    await reminders.clear(Reminder.strapOff);

    expect(plugin.scheduled, isEmpty);
  });

  test('a restart before the due time neither sends nor moves it', () async {
    now = ist(10, 23);
    await off(scheduler());
    now = ist(11, 2);
    await off(scheduler());

    expect(plugin.shown, isEmpty);
    expect(plugin.scheduled[id], ist(11, 8));

    plugin.fire(ist(11, 8));
    now = ist(11, 9);
    await off(scheduler());
    expect(plugin.posts, 1);
  });

  test('an alarm that never fired is shown at the next start', () async {
    now = ist(10, 23);
    await off(scheduler());
    now = ist(11, 9);
    await off(scheduler());

    expect(plugin.shown.keys, [id]);
    expect(plugin.scheduled, isEmpty);
  });

  test('one blocked by permission is posted once allowed', () async {
    permission.granted = false;
    await off(scheduler());
    expect(plugin.posts, 0);

    permission.granted = true;
    await scheduler().refresh(Reminder.strapOff);
    expect(plugin.posts, 1);
  });

  test('the night is the plan window, across midnight', () async {
    await scheduler().saveNight(
      const NightWindow(
        bedtimeMin: 30,
        wakeWeekdayMin: 6 * 60,
        wakeWeekendMin: 9 * 60,
        daysMask: '1111111',
      ),
    );
    final night = scheduler().night;

    // Thursday 10th: 23:00 is before a 00:30 lights out.
    expect(night.deliverAt(ist(10, 23)), ist(10, 23));
    expect(night.deliverAt(ist(11, 1)), ist(11, 6));
    // Saturday wakes by the weekend time.
    expect(night.deliverAt(ist(12, 8)), ist(12, 9));
    expect(night.deliverAt(ist(11, 6)), ist(11, 6));
  });

  test('a night the plan is off uses 22:00 to 08:00', () {
    const night = NightWindow(
      bedtimeMin: 30,
      wakeWeekdayMin: 6 * 60,
      wakeWeekendMin: 9 * 60,
      daysMask: '0000000',
    );

    expect(night.deliverAt(ist(10, 22)), ist(11, 8));
    expect(night.deliverAt(ist(11, 0)), ist(11, 8));
    expect(night.deliverAt(ist(11, 8)), ist(11, 8));
  });

  test('the phone time zone does not move the night', () {
    const night = NightWindow();
    final instant = ist(10, 23);

    expect(night.deliverAt(instant.toLocal()), ist(11, 8));
    expect(night.deliverAt(instant), ist(11, 8));
  });
}
