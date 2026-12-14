import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/strap_hr_alerts.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The heart-rate alert settings on the strap.
///
/// No heart-rate alert protocol exists yet, so the settings come from the
/// `strap-hr-alerts` capability fixture in debug builds and tests, and
/// nowhere else. A write keeps the value in memory for this session only.
class StrapHrAlertsService extends ApiService {
  StrapHrAlertsService(super.config, {super.dio, super.policy, super.signer});

  static const String capability = 'strap-hr-alerts';

  final Rxn<StrapHrAlerts> _settings = Rxn<StrapHrAlerts>();

  /// The last value read or written; null before the first read.
  Rxn<StrapHrAlerts> get settings => _settings;

  /// Reads the capability fixture; outside debug and tests it throws
  /// [CapabilityUnavailable].
  Future<StrapHrAlerts> fetch() async {
    final data = await capabilityFixture(capability);
    final found = parseModel(capability, () => StrapHrAlerts.fromJson(data));
    _settings.value = found;
    return found;
  }

  /// Stores [value] as the strap settings for this session.
  Future<StrapHrAlerts> save(StrapHrAlerts value) async {
    if (_settings.value == null) await fetch();
    _settings.value = value;
    return value;
  }
}
