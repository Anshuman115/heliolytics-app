import 'package:flutter/services.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_platform.dart';
import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/models/band_alerts_readiness.dart';
import 'package:permission_handler/permission_handler.dart';

class BandAlertsPermissions {
  Future<BandAlertsReadiness> check(BandAlertsConfig config) async {
    final listener = config.needsNotificationListener()
        ? await BandAlertsPlatform.isNotificationListenerEnabled()
        : true;
    final phone = config.needsPhonePermission()
        ? await Permission.phone.status.isGranted
        : true;
    final post = await Permission.notification.status.isGranted;
    return BandAlertsReadiness(
      notificationListenerGranted: listener,
      phoneStateGranted: phone,
      postNotificationsGranted: post,
    );
  }

  Future<void> requestFor(BandAlertsConfig config) async {
    if (!await _ask(Permission.notification)) return;
    if (config.needsPhonePermission() && !await _ask(Permission.phone)) return;
    if (config.needsNotificationListener() &&
        !await BandAlertsPlatform.isNotificationListenerEnabled()) {
      await _openNotificationListenerSettings();
    }
  }

  /// Asks for [permission] unless granted. False when Android will not ask
  /// again, so the app's settings were opened instead; the page reads the
  /// answer on resume.
  Future<bool> _ask(Permission permission) async {
    if (await permission.status.isGranted) return true;
    if (!(await permission.request()).isPermanentlyDenied) return true;
    await openAppSettings();
    return false;
  }

  Future<void> _openNotificationListenerSettings() async {
    try {
      await BandAlertsPlatform.openNotificationListenerSettings();
    } on PlatformException {
      await openAppSettings();
    }
  }
}
