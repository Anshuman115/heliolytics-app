import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/strap_firmware.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The strap's firmware version, the offered update and the install progress.
///
/// The app cannot read the strap's firmware, check Zepp for a newer build or
/// install it, so every value comes from the `strap-firmware` capability
/// fixture in debug builds and tests, and nowhere else. Checking, installing
/// and retrying keep their result in memory for this session only.
class StrapFirmwareService extends ApiService {
  StrapFirmwareService(super.config, {super.dio, super.policy, super.signer});

  static const String capability = 'strap-firmware';

  final Rxn<StrapFirmware> _firmware = Rxn<StrapFirmware>();

  /// The last value read or written; null before the first read.
  Rxn<StrapFirmware> get firmware => _firmware;

  /// Reads the capability fixture; outside debug and tests it throws
  /// [CapabilityUnavailable].
  Future<StrapFirmware> fetch() async {
    final data = await capabilityFixture(capability);
    final found = parseModel(capability, () => StrapFirmware.fromJson(data));
    _firmware.value = found;
    return found;
  }

  /// Checks for an update and records when it ran at [at]. The sample keeps
  /// the fixture's offered version; nothing is checked on the strap.
  Future<StrapFirmware> check({required DateTime at}) async {
    final current = _firmware.value ?? await fetch();
    return _store(_copy(current, lastCheckedAt: at));
  }

  /// Installs the offered version. The sample reports the install finished and
  /// the offered version running; a failure keeps the old version.
  Future<StrapFirmware> install() async {
    final current = _firmware.value ?? await fetch();
    return _store(
      _copy(
        current,
        installedVersion: current.availableVersion,
        installPct: 100,
        clearError: true,
      ),
    );
  }

  /// Retries a failed install from the same offered version.
  Future<StrapFirmware> retry() async {
    if (_firmware.value == null) await fetch();
    return install();
  }

  StrapFirmware _store(StrapFirmware value) {
    _firmware.value = value;
    return value;
  }

  static StrapFirmware _copy(
    StrapFirmware from, {
    String? installedVersion,
    int? installPct,
    DateTime? lastCheckedAt,
    bool clearError = false,
  }) => StrapFirmware(
    installedVersion: installedVersion ?? from.installedVersion,
    availableVersion: from.availableVersion,
    downloadBytes: from.downloadBytes,
    installMinutes: from.installMinutes,
    releaseNote: from.releaseNote,
    installPct: installPct ?? from.installPct,
    lastCheckedAt: lastCheckedAt ?? from.lastCheckedAt,
    error: clearError ? null : from.error,
  );
}
