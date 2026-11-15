import 'package:heliolytics/band_alerts/notification_caps.dart';
import 'package:heliolytics/band_alerts/band_alerts_platform.dart';
import 'package:heliolytics/strap/link/band_link.dart';
import 'package:heliolytics/band_alerts/notification_channel_init.dart';
import 'package:heliolytics/band_alerts/phone_pair_service.dart';
import 'package:heliolytics/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/strap/link/zepp_service_registry.dart';

/// ZeppOS strap setup after BLE auth — service list, pairing, patterns, caps.
class BandAlertsInitService {
  final void Function(String) log;
  BandAlertsInitService({required this.log});

  /// Returns the strap's notification capabilities. Throws when any setup
  /// command cannot be sent.
  Future<NotificationCaps> run(
    BandLink link, {
    required bool forwardCalls,
  }) async {
    await ZeppServiceRegistry(log: log).requestServices(link);
    final caps = await NotificationChannelInit(log: log).initialize(link);
    if (forwardCalls) {
      final name =
          await BandAlertsPlatform.bluetoothAdapterName() ?? 'Heliolytics';
      await PhonePairService(log: log).initialize(link, bluetoothName: name);
    }
    await VibrationPatternService(log: log).pushDefaults(link);
    log('✓ band alerts strap init complete');
    return caps;
  }
}
