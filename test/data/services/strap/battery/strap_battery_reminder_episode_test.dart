import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/data/services/storage/battery_reminder_storage.dart';
import 'package:heliolytics/data/services/storage/settings_store.dart';
import 'package:heliolytics/data/services/strap/battery/low_battery_notifier.dart';
import 'package:heliolytics/data/services/strap/battery/strap_battery_reminder_service.dart';

import '../../../../support/memory_settings.dart';
import '../../../../support/test_server.dart';

const _strap = 'AA:BB:CC:DD:EE:FF';

final _t0 = DateTime.utc(2026, 12, 20, 8);

class _Notifier implements LowBatteryNotifier {
  final posts = <({int id, int level})>[];
  final cancels = <int>[];
  bool failPost = false;

  @override
  Future<void> post({required int id, required int level}) async {
    if (failPost) throw StateError('post failed');
    posts.add((id: id, level: level));
  }

  @override
  Future<void> cancel(int id) async => cancels.add(id);
}

class _Permission implements NotificationPermission {
  bool granted = true;

  @override
  Future<bool> isGranted() async => granted;

  @override
  Future<void> request() async {}
}

StrapBatteryReminderService _service(
  SettingsStore store,
  _Notifier notifier,
  _Permission permission,
) => StrapBatteryReminderService(
  testServer(),
  episodes: BatteryReminderStorage(store),
  notifier: notifier,
  permission: permission,
  now: () => _t0,
);

void main() {
  late _Notifier notifier;
  late _Permission permission;
  late SettingsStore store;
  late StrapBatteryReminderService service;

  setUp(() async {
    notifier = _Notifier();
    permission = _Permission();
    store = await openMemorySettings();
    service = _service(store, notifier, permission);
  });

  Future<BatteryReminderOutcome> see(
    int level, {
    bool? charging = false,
    StrapBatteryReminderService? on,
    DateTime? at,
  }) => (on ?? service).observe(
    _strap,
    level: level,
    charging: charging,
    observedAt: at ?? _t0,
  );

  test('16, 15, 14, restart, 13 gives exactly one reminder', () async {
    await see(16);
    expect(await see(15), BatteryReminderOutcome.posted);
    expect(await see(14), BatteryReminderOutcome.statusOnly);

    final restarted = _service(
      await SettingsStore.open(),
      notifier,
      permission,
    );
    expect(await see(13, on: restarted), BatteryReminderOutcome.statusOnly);

    expect(notifier.posts, hasLength(1));
  });

  test('charging removes the posted reminder', () async {
    await see(14);
    await see(14, charging: true);

    expect(notifier.cancels, [notifier.posts.single.id]);
  });

  test('plugging in low and unplugging does not start another drop', () async {
    expect(await see(12, charging: true), BatteryReminderOutcome.suppressed);
    expect(await see(14), BatteryReminderOutcome.statusOnly);
    expect(notifier.posts, isEmpty);

    await see(16);
    expect(await see(15), BatteryReminderOutcome.posted);
    expect(notifier.posts, hasLength(1));
  });

  test('denied then granted records nothing sent and the current reading '
      'decides', () async {
    permission.granted = false;
    expect(await see(14), BatteryReminderOutcome.denied);
    expect(notifier.posts, isEmpty);
    expect(
      BatteryReminderStorage(store).read(_strap)?.phase,
      BatteryEpisodePhase.pending,
    );

    permission.granted = true;
    expect(await service.reevaluate(_strap), BatteryReminderOutcome.posted);
    expect(notifier.posts, hasLength(1));

    // A pending reminder whose reading recovered sends nothing.
    final other = await openMemorySettings();
    final again = _service(other, notifier, permission);
    permission.granted = false;
    await see(14, on: again);
    permission.granted = true;
    await see(20, on: again);
    expect(notifier.posts, hasLength(1));
  });

  test(
    'a restart between post and record reuses the notification id',
    () async {
      notifier.failPost = true;
      expect(await see(14), BatteryReminderOutcome.failed);
      notifier.failPost = false;
      await see(14);
      final restarted = _service(
        await SettingsStore.open(),
        notifier,
        permission,
      );
      await see(13, on: restarted);

      expect(notifier.posts.map((p) => p.id).toSet(), hasLength(1));
      expect(
        notifier.posts.first.id,
        StrapBatteryReminderService.notificationId(_strap, 1),
      );
    },
  );

  test('re-arming retires the old notification and the next drop gets a new '
      'id', () async {
    await see(14);
    await see(17);
    await see(14);

    expect(notifier.cancels, [notifier.posts.first.id]);
    expect(notifier.posts.map((p) => p.id).toSet(), hasLength(2));
  });

  test('unknown charge, stale, out-of-range and off create nothing', () async {
    expect(await see(14, charging: null), BatteryReminderOutcome.unknown);
    expect(
      await see(14, at: _t0.subtract(const Duration(minutes: 30))),
      BatteryReminderOutcome.ignored,
    );
    expect(await see(101), BatteryReminderOutcome.ignored);
    expect(await see(-1), BatteryReminderOutcome.ignored);
    expect(notifier.posts, isEmpty);
    expect(BatteryReminderStorage(store).read(_strap), isNull);
  });

  test('clearFor forgets the episode so the strap starts fresh', () async {
    await see(14);
    await service.clearFor(_strap);

    expect(BatteryReminderStorage(store).read(_strap), isNull);
    expect(notifier.cancels, hasLength(1));
    expect(await see(13), BatteryReminderOutcome.posted);
    expect(notifier.posts, hasLength(2));
  });
}
