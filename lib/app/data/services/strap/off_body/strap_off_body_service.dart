import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/strap_off_body_reminder.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The off-body reminder setting on the strap and the phone.
///
/// No off-body protocol exists yet, so the setting comes from the
/// `strap-off-body-reminder` capability fixture in debug builds and tests,
/// and nowhere else. A write keeps the value in memory for this session only.
class StrapOffBodyService extends ApiService {
  StrapOffBodyService(super.config, {super.dio, super.policy, super.signer});

  static const String capability = 'strap-off-body-reminder';

  final Rxn<StrapOffBodyReminder> _reminder = Rxn<StrapOffBodyReminder>();

  /// The last value read or written; null before the first read.
  Rxn<StrapOffBodyReminder> get reminder => _reminder;

  /// Reads the capability fixture; outside debug and tests it throws
  /// [CapabilityUnavailable].
  Future<StrapOffBodyReminder> fetch() async {
    final data = await capabilityFixture(capability);
    final found = parseModel(
      capability,
      () => StrapOffBodyReminder.fromJson(data),
    );
    _reminder.value = found;
    return found;
  }

  /// Turns the strap buzz on or off.
  Future<StrapOffBodyReminder> setBuzz(bool enabled) async {
    final current = _reminder.value ?? await fetch();
    return _store(current.copyWith(buzz: enabled));
  }

  /// Turns the phone note on or off.
  Future<StrapOffBodyReminder> setPhoneNote(bool enabled) async {
    final current = _reminder.value ?? await fetch();
    return _store(current.copyWith(phoneNote: enabled));
  }

  StrapOffBodyReminder _store(StrapOffBodyReminder value) {
    _reminder.value = value;
    return value;
  }
}
