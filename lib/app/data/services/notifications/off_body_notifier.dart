import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';

/// The phone's "Strap is off" note.
abstract interface class OffBodyNotifier {
  Future<void> show();

  Future<void> cancel();
}

class LocalOffBodyNotifier implements OffBodyNotifier {
  LocalOffBodyNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const int notificationId = 3403;

  final FlutterLocalNotificationsPlugin _plugin;

  @override
  Future<void> show() async {
    try {
      await _plugin.show(
        id: notificationId,
        title: 'Strap is off',
        body: 'Put it on to keep tracking.',
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'strap_off_body',
            'Off-body reminder',
            channelDescription: 'Strap is off',
            icon: 'ic_stat_heliolytics',
            importance: Importance.defaultImportance,
            autoCancel: true,
          ),
        ),
      );
    } catch (error) {
      AppLogger.instance.log(
        'Off-body note failed',
        tag: 'off-body',
        error: error,
      );
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _plugin.cancel(id: notificationId);
    } catch (error) {
      AppLogger.instance.log(
        'Off-body note cancel failed',
        tag: 'off-body',
        error: error,
      );
    }
  }
}
