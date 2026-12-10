import 'package:heliolytics/app/data/models/band_alerts_config.dart';

/// OS permission + setup gates before band alerts can turn on.
class BandAlertsReadiness {
  final bool notificationListenerGranted;
  final bool phoneStateGranted;
  final bool postNotificationsGranted;

  const BandAlertsReadiness({
    this.notificationListenerGranted = false,
    this.phoneStateGranted = false,
    this.postNotificationsGranted = false,
  });

  bool isReadyFor(BandAlertsConfig config) =>
      hasPermissionsFor(config) && config.hasForwardingTarget;

  bool hasPermissionsFor(BandAlertsConfig config) {
    if (config.needsNotificationListener() && !notificationListenerGranted) {
      return false;
    }
    if (config.needsPhonePermission() && !phoneStateGranted) return false;
    if (!postNotificationsGranted) return false;
    return true;
  }

  List<BandAlertsReadinessItem> checklist(BandAlertsConfig config) => [
    if (config.needsNotificationListener())
      BandAlertsReadinessItem(
        label: 'Notification access',
        granted: notificationListenerGranted,
      ),
    if (config.needsPhonePermission())
      BandAlertsReadinessItem(
        label: 'Phone permission',
        granted: phoneStateGranted,
      ),
    BandAlertsReadinessItem(
      label: 'Notification permission',
      granted: postNotificationsGranted,
    ),
    BandAlertsReadinessItem(
      label: config.callsOnly
          ? 'Calls only selected'
          : 'At least one app or calls only',
      granted: config.hasForwardingTarget,
    ),
  ];
}

class BandAlertsReadinessItem {
  final String label;
  final bool granted;

  const BandAlertsReadinessItem({required this.label, required this.granted});
}
