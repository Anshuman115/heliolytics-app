import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/strap_battery_reminder.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The 15 percent battery reminder setting and its last send.
///
/// No reminder setting or delivery record exists yet, so the values come from
/// the `strap-battery-reminder` capability fixture in debug builds and tests,
/// and nowhere else. A write keeps the value in memory for this session only.
class StrapBatteryReminderService extends ApiService {
  StrapBatteryReminderService(
    super.config, {
    super.dio,
    super.policy,
    super.signer,
  });

  static const String capability = 'strap-battery-reminder';

  final Rxn<StrapBatteryReminder> _reminder = Rxn<StrapBatteryReminder>();

  /// The last value read or written; null before the first read.
  Rxn<StrapBatteryReminder> get reminder => _reminder;

  /// Reads the capability fixture; outside debug and tests it throws
  /// [CapabilityUnavailable].
  Future<StrapBatteryReminder> fetch() async {
    final data = await capabilityFixture(capability);
    final found = parseModel(
      capability,
      () => StrapBatteryReminder.fromJson(data),
    );
    _reminder.value = found;
    return found;
  }

  /// Turns the reminder on or off. The sample only changes this session's
  /// value; a failure keeps the old one.
  Future<StrapBatteryReminder> setEnabled(bool enabled) async {
    final current = _reminder.value;
    if (current == null) {
      final data = await capabilityFixture(capability);
      return _store(
        StrapBatteryReminder.fromJson({...data, 'enabled': enabled}),
      );
    }
    return _store(
      StrapBatteryReminder(enabled: enabled, sentAt: current.sentAt),
    );
  }

  /// Moves the last send to [at], which hides the reminder for a while.
  Future<StrapBatteryReminder> setSnoozed({required DateTime at}) async {
    final current = _reminder.value;
    return _store(StrapBatteryReminder(enabled: current?.enabled, sentAt: at));
  }

  StrapBatteryReminder _store(StrapBatteryReminder value) {
    _reminder.value = value;
    return value;
  }
}
