import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/core/utils/display_format.dart';
import 'package:heliolytics/data/models/strap_health_event.dart';

/// One phone note per alert type; a later one of that type replaces it.
abstract interface class HealthEventNotifier {
  Future<void> show(StrapHealthEvent event);
}

class LocalHealthEventNotifier implements HealthEventNotifier {
  LocalHealthEventNotifier({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  /// A type's note id is this plus its wire code.
  static const int notificationIdBase = 3420;

  final FlutterLocalNotificationsPlugin _plugin;

  @override
  Future<void> show(StrapHealthEvent event) async {
    final at = formatWallClock(istWallClock(event.time));
    final (title, body) = switch (event.type) {
      StrapHealthEventType.highHeartRate => (
        'High heart rate',
        '${event.value} bpm at $at',
      ),
      StrapHealthEventType.lowHeartRate => (
        'Low heart rate',
        '${event.value} bpm at $at',
      ),
      StrapHealthEventType.highStress => (
        'High stress',
        'Stress was high at $at',
      ),
      StrapHealthEventType.lowOxygen => (
        'Low blood oxygen',
        '${event.value}% at $at',
      ),
      StrapHealthEventType.irregularRhythm => (
        'Irregular rhythm',
        'Noticed at $at. This is not a diagnosis.',
      ),
    };
    try {
      await _plugin.show(
        id: notificationIdBase + event.type.code,
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'strap_health_alerts',
            'Health alerts',
            channelDescription: 'Alerts from your strap',
            icon: 'ic_stat_heliolytics',
            importance: Importance.defaultImportance,
            autoCancel: true,
          ),
        ),
      );
    } catch (error) {
      AppLogger.instance.log(
        'Health alert note failed',
        tag: 'health-events',
        error: error,
      );
    }
  }
}
