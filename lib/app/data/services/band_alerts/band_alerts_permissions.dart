import 'package:flutter/services.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_platform.dart';
import 'package:heliolytics/app/data/models/band_alerts_config.dart';
import 'package:heliolytics/app/data/models/band_alerts_readiness.dart';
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
    if (!await Permission.notification.status.isGranted) {
      await Permission.notification.request();
    }
    if (config.needsPhonePermission() &&
        !await Permission.phone.status.isGranted) {
      await Permission.phone.request();
    }
    if (config.needsNotificationListener() &&
        !await BandAlertsPlatform.isNotificationListenerEnabled()) {
      await _openNotificationListenerSettings();
    }
  }

  Future<void> _openNotificationListenerSettings() async {
    try {
      await BandAlertsPlatform.openNotificationListenerSettings();
    } on PlatformException {
      await openAppSettings();
    }
  }
}
