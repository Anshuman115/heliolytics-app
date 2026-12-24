import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import 'package:heliolytics/data/services/notifications/notification_permission.dart';

/// The phone's notifications: what is showing and what is scheduled.
class FakeReminderPlugin extends Fake
    implements FlutterLocalNotificationsPlugin {
  final Map<int, String?> shown = {};
  final Map<int, DateTime> scheduled = {};
  int posts = 0;
  final FakeAndroidChannels android = FakeAndroidChannels();

  @override
  T? resolvePlatformSpecificImplementation<
    T extends FlutterLocalNotificationsPlatform
  >() => android as T?;

  /// The alarm manager firing everything due by [now].
  void fire(DateTime now) {
    for (final entry in scheduled.entries.toList()) {
      if (entry.value.isAfter(now)) continue;
      scheduled.remove(entry.key);
      shown[entry.key] = null;
      posts++;
    }
  }

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {
    shown[id] = payload;
    posts++;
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
    scheduled[id] = DateTime.fromMicrosecondsSinceEpoch(
      scheduledDate.microsecondsSinceEpoch,
      isUtc: true,
    );
  }

  @override
  Future<void> cancel({required int id, String? tag}) async {
    shown.remove(id);
    scheduled.remove(id);
  }

  @override
  Future<List<PendingNotificationRequest>> pendingNotificationRequests() async =>
      [for (final id in scheduled.keys) PendingNotificationRequest(id, '', '', '')];
}

class FakeAndroidChannels extends Fake
    implements AndroidFlutterLocalNotificationsPlugin {
  final List<String> created = [];

  @override
  Future<void> createNotificationChannel(
    AndroidNotificationChannel notificationChannel,
  ) async => created.add(notificationChannel.id);
}

class FakeNotificationPermission implements NotificationPermission {
  bool granted = true;

  @override
  Future<bool> isGranted() async => granted;

  @override
  Future<void> request() async {}
}

/// [hour]:[minute] IST on the given December 2026 day, as an instant.
DateTime ist(int day, int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, day, hour - 5, minute - 30);
