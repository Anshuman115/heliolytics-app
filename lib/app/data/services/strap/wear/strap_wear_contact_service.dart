import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/strap_wear_contact.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Contact quality and the off-body reminder.
///
/// No decoded source exists yet, so the values come from the
/// `strap-wear-contact` capability fixture in debug builds and tests, and
/// nowhere else. A write keeps the value in memory for this session only.
class StrapWearContactService extends ApiService {
  StrapWearContactService(
    super.config, {
    super.dio,
    super.policy,
    super.signer,
  });

  static const String capability = 'strap-wear-contact';

  final Rxn<StrapWearContact> _contact = Rxn<StrapWearContact>();

  /// The last value read or written; null before the first read.
  Rxn<StrapWearContact> get contact => _contact;

  /// Reads the capability fixture; outside debug and tests it throws
  /// [CapabilityUnavailable].
  Future<StrapWearContact> fetch() async {
    final data = await capabilityFixture(capability);
    final found = parseModel(capability, () => StrapWearContact.fromJson(data));
    _contact.value = found;
    return found;
  }

  /// Turns the off-body reminder on or off. The sample only changes this
  /// session's value; a failure keeps the old one.
  Future<StrapWearContact> setReminderEnabled(bool enabled) async {
    final current = _contact.value;
    if (current == null) {
      final data = await capabilityFixture(capability);
      return _store(
        StrapWearContact.fromJson({...data, 'reminderEnabled': enabled}),
      );
    }
    return _store(
      StrapWearContact(
        contactScore: current.contactScore,
        weakSince: current.weakSince,
        reminderEnabled: enabled,
        reminderBuzzedAt: current.reminderBuzzedAt,
      ),
    );
  }

  StrapWearContact _store(StrapWearContact value) {
    _contact.value = value;
    return value;
  }
}
