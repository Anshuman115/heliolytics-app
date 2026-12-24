import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/notifications/phone_reminders_service.dart';
import 'package:heliolytics/data/services/storage/sync_clocks_storage.dart';
import 'package:heliolytics/data/services/storage/sync_kinds_storage.dart';
import 'package:heliolytics/data/services/strap/actions/strap_background_link_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/battery/strap_battery_reminder_service.dart';
import 'package:heliolytics/data/services/strap/health_events/strap_health_event_service.dart';
import 'package:heliolytics/data/services/strap/off_body/strap_off_body_service.dart';
import 'package:heliolytics/data/services/strap/workout/strap_detection_service.dart';

/// Removes what the phone kept about one strap, for Forget.
///
/// Health history and every queued or pending upload stay as they are: a
/// pending upload is sent later under its own session id and strap address.
/// History cursors live on the server (its coverage), so none is kept here;
/// pairing the same strap again resumes from that coverage as a delta.
/// Capability, endpoint and health-config reads are held in memory per
/// connection only.
class StrapStateCleaner {
  StrapStateCleaner({
    required AuthKeyStorage auth,
    required SyncKindsStorage kinds,
    required SyncClocksStorage clocks,
    required StrapBatteryReminderService Function() battery,
    required StrapOffBodyService Function() offBody,
    required StrapDetectionService Function() detection,
    required StrapHealthEventService Function() healthEvents,
    required PhoneRemindersService Function() reminders,
    required StrapBackgroundLinkService Function() backgroundLink,
  }) : _auth = auth,
       _backgroundLink = backgroundLink,
       _kinds = kinds,
       _clocks = clocks,
       _battery = battery,
       _offBody = offBody,
       _detection = detection,
       _healthEvents = healthEvents,
       _reminders = reminders;

  final AuthKeyStorage _auth;
  final SyncKindsStorage _kinds;
  final SyncClocksStorage _clocks;
  final StrapBatteryReminderService Function() _battery;
  final StrapOffBodyService Function() _offBody;
  final StrapDetectionService Function() _detection;
  final StrapHealthEventService Function() _healthEvents;
  final PhoneRemindersService Function() _reminders;
  final StrapBackgroundLinkService Function() _backgroundLink;

  /// Clears the state of the strap at [mac] (null when none is saved).
  Future<void> clear(String? mac) async {
    if (mac != null) {
      await _battery().clearFor(mac);
      _log('battery episode cleared');
      await _offBody().forgetStrap(mac);
      _log('wear transitions cleared');
      await _healthEvents().forgetStrap(mac);
      _log('health events cleared');
    }
    await _detection().forgetStrap();
    _log('workout detection settings cleared');
    await _backgroundLink().forget();
    _log('companion association removed');
    await _kinds.clear();
    _log('per-kind sync storage cleared');
    await _clocks.clear();
    _log('sync clocks cleared');
    await _reminders().forgetStrap();
    _log('sync reminder cleared');
    await _auth.clearReadings();
    _log('last battery and last fetch time cleared');
  }

  void _log(String message) =>
      AppLogger.instance.log('Forget strap: $message', tag: 'strap');
}
