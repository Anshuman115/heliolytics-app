import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:heliolytics/data/services/strap/battery/low_battery_copy.dart';
import 'package:heliolytics/data/services/notifications/notification_response.dart';
import 'package:heliolytics/data/services/notifications/reminder_rules.dart';

/// Posts and retires the low-battery notification. A post with an id that is
/// already showing replaces it, so a retry never stacks a second one.
abstract interface class LowBatteryNotifier {
  Future<void> post({required int id, required int level});

  Future<void> cancel(int id);
}

class LocalLowBatteryNotifier implements LowBatteryNotifier {
  LocalLowBatteryNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String channelId = 'strap_low_battery';

  final FlutterLocalNotificationsPlugin _plugin;

  /// Run once at app start.
  Future<void> initialize() => _plugin.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('ic_stat_heliolytics'),
    ),
    onDidReceiveNotificationResponse: onNotificationResponse,
  );

  @override
  Future<void> post({required int id, required int level}) => _plugin.show(
    id: id,
    title: LowBatteryCopy.title,
    body: LowBatteryCopy.body(level),
    payload: Reminder.lowBattery.payload,
    notificationDetails: const NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        LowBatteryCopy.channelName,
        channelDescription: LowBatteryCopy.channelDescription,
        icon: 'ic_stat_heliolytics',
        importance: Importance.defaultImportance,
        onlyAlertOnce: true,
        category: AndroidNotificationCategory.status,
      ),
    ),
  );

  @override
  Future<void> cancel(int id) => _plugin.cancel(id: id);
}
