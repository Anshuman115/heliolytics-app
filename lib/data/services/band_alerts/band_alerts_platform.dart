import 'package:flutter/services.dart';
import 'package:heliolytics/core/logging/app_logger.dart';

const String bandAlertsMethodChannel = 'com.heliolytics/band_alerts';
const String bandAlertsEventChannel = 'com.heliolytics/band_alerts_events';

/// The platform supports the foreground service but could not start it.
class BandAlertsServiceStartException implements Exception {
  const BandAlertsServiceStartException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Android foreground service, notification-listener queries and platform
/// events for band alerts.
class BandAlertsPlatform {
  static const _channel = MethodChannel(bandAlertsMethodChannel);
  static const _events = EventChannel(bandAlertsEventChannel);

  static void _log(String message) =>
      AppLogger.instance.log(message, tag: 'band_alerts_platform');

  static Stream<dynamic> eventStream() => _events.receiveBroadcastStream();

  /// Starts the foreground service and confirms it is running. Throws on a
  /// platform that supports it and could not start it; an unsupported platform
  /// is not a failure.
  static Future<void> startForeground() async {
    try {
      await _channel.invokeMethod<void>('startForegroundService');
    } on MissingPluginException {
      // Not an Android build; there is no service to start.
    } on PlatformException catch (e) {
      _log('foreground service start failed: ${e.code} ${e.message}');
      throw BandAlertsServiceStartException(e.message ?? e.code);
    }
  }

  static Future<void> stopForeground() async {
    try {
      await _channel.invokeMethod<void>('stopForegroundService');
    } on MissingPluginException {
      // Nothing to stop.
    } on PlatformException catch (e) {
      _log('foreground service stop failed: $e');
    }
  }

  /// Sets whether the service's notification says the strap is connected or
  /// waited for.
  static Future<void> setStrapConnected(bool connected) async {
    try {
      await _channel.invokeMethod<void>('setStrapConnected', connected);
    } on MissingPluginException {
      // Not an Android build; there is no notification to change.
    } on PlatformException catch (e) {
      _log('notification text change failed: $e');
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
