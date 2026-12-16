import 'package:heliolytics/app/data/models/strap_restart.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The strap restart behind Strap › Manage strap › Strap actions.
///
/// The app has no strap restart command, so a restart sends nothing to the
/// strap. It reads the `strap-restart` capability fixture in debug builds and
/// tests, and nowhere else.
class StrapRestartService extends ApiService {
  StrapRestartService(super.config, {super.dio, super.policy, super.signer});

  static const String capability = 'strap-restart';

  /// How long a restart takes. Sends nothing to the strap; opening the page
  /// reads this. Outside debug and tests it throws [CapabilityUnavailable].
  Future<StrapRestart> read() async {
    final data = await capabilityFixture(capability);
    return parseModel(capability, () => StrapRestart.fromJson(data));
  }

  /// The restart command. The app has no strap restart command yet, so this
  /// sends nothing and answers like [read].
  Future<StrapRestart> restart() => read();
}
