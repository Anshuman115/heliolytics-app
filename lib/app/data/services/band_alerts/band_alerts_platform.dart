import 'package:flutter/services.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';

const String bandAlertsMethodChannel = 'com.heliolytics/band_alerts';
const String bandAlertsEventChannel = 'com.heliolytics/band_alerts_events';

/// Android foreground service, notification-listener queries and platform
/// events for band alerts.
class BandAlertsPlatform {
  static const _channel = MethodChannel(bandAlertsMethodChannel);
  static const _events = EventChannel(bandAlertsEventChannel);

  static void _log(String message) =>
      AppLogger.instance.log(message, tag: 'band_alerts_platform');

  static Stream<dynamic> eventStream() => _events.receiveBroadcastStream();

  static Future<void> startForeground() async {
    try {
      await _channel.invokeMethod<void>('startForegroundService');
    } on PlatformException {
      // Non-Android or unsupported — ignore.
    }
  }

  static Future<void> stopForeground() async {
    try {
      await _channel.invokeMethod<void>('stopForegroundService');
    } on PlatformException {
      // Non-Android or unsupported — ignore.
    }
  }

  /// The phone's Bluetooth name, or null when the platform cannot report it.
  static Future<String?> bluetoothAdapterName() async {
    try {
      return await _channel.invokeMethod<String>('getBluetoothAdapterName');
    } on PlatformException catch (e) {
      _log('adapter name unavailable: $e');
      return null;
    }
  }

  /// Whether the notification listener is enabled. A failed query counts as
  /// not enabled, so the user is sent to settings rather than assumed ready.
  static Future<bool> isNotificationListenerEnabled() async {
    try {
      return await _channel.invokeMethod<bool>(
            'isNotificationListenerEnabled',
          ) ??
          false;
    } on PlatformException catch (e) {
      _log('notification listener query failed: $e');
      return false;
    }
  }

  static Future<void> openNotificationListenerSettings() =>
      _channel.invokeMethod<void>('openNotificationListenerSettings');
}
