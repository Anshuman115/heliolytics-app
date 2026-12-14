import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/strap_actions_background.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The background link setting and the reconnect count behind Strap › Manage
/// strap › Strap actions.
///
/// No background-link source exists on the phone yet, so the values come from
/// the `strap-actions-background` capability fixture in debug builds and
/// tests, and nowhere else. A write keeps the value in memory for this
/// session only.
class StrapActionsBackgroundService extends ApiService {
  StrapActionsBackgroundService(
    super.config, {
    super.dio,
    super.policy,
    super.signer,
  });

  static const String capability = 'strap-actions-background';

  final Rxn<StrapActionsBackground> _background = Rxn<StrapActionsBackground>();

  /// The last value read or written; null before the first read.
  Rxn<StrapActionsBackground> get background => _background;

  /// Reads the capability fixture; outside debug and tests it throws
  /// [CapabilityUnavailable].
  Future<StrapActionsBackground> fetch() async {
    final data = await capabilityFixture(capability);
    final found = parseModel(
      capability,
      () => StrapActionsBackground.fromJson(data),
    );
    _background.value = found;
    return found;
  }

  /// Turns the background link on or off. The sample only changes this
  /// session's value; a failure keeps the old one.
  Future<StrapActionsBackground> setLinked(bool linked) async {
    final current = _background.value ?? await fetch();
    final next = StrapActionsBackground(
      linked: linked,
      supported: current.supported,
      reconnectTries: current.reconnectTries,
      reconnectDelaySeconds: current.reconnectDelaySeconds,
    );
    _background.value = next;
    return next;
  }
}
