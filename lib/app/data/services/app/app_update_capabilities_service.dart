import 'package:heliolytics/app/data/models/app_release.dart';
import 'package:heliolytics/app/data/models/app_update_capability.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/api/fixture_store.dart';

/// The phone capabilities the Updates screen needs before they exist on this
/// phone: downloading the APK, checking its sha256 and signature, installing
/// it, and knowing whether Android lets this app install packages at all.
///
/// The route read is [ReleaseService]; everything here runs on the phone.
/// Only a demo build answers these with the bundled capability sample: in
/// demo nothing leaves the phone, so a sample is safe. In every other build,
/// including debug, each call throws [CapabilityUnavailable] so a sample can
/// never stand in for a real download or install.
class AppUpdateCapabilitiesService extends ApiService {
  AppUpdateCapabilitiesService(
    super.config, {
    super.dio,
    super.policy,
    super.signer,
  });

  static const String downloadCapability = 'app-update-download';
  static const String installCapability = 'app-update-install';

  /// True when the capability sample may answer, which is demo only.
  ///
  /// The real pieces are owed before `main`: the APK download and its sha256
  /// check (packages `dio` with `crypto`, already in the app), the install
  /// intent (package `open_file` or the platform's package installer), and
  /// the install-unknown-sources setting (`permission_handler`'s
  /// `Permission.requestInstallPackages`).
  bool get available => demo;

  /// Downloads the APK of [release] and checks its sha256 and signature.
  ///
  /// [onProgress] receives the bytes on the phone as the download runs; the
  /// sample calls it once with its own count before it returns. The sample
  /// reports a full download that checks out; outside demo this throws
  /// [CapabilityUnavailable] instead.
  Future<AppUpdateCapability> download(
    AppRelease release, {
    void Function(int downloadedBytes)? onProgress,
  }) async {
    final data = await _capability(downloadCapability);
    final found = parseModel(
      downloadCapability,
      () => AppUpdateCapability.fromJson(data),
    );
    onProgress?.call(found.downloadedBytes);
    return found;
  }

  /// True when Android lets this app install packages.
  ///
  /// Read from the same install sample as [install]; outside demo it throws
  /// [CapabilityUnavailable]. The real answer is
  /// `Permission.requestInstallPackages.status` from `permission_handler`.
  Future<bool> installAllowed() async {
    final data = await _capability(installCapability);
    final found = parseModel(
      installCapability,
      () => AppUpdateCapability.fromJson(data),
    );
    return found.installAllowed;
  }

  /// Installs the downloaded APK.
  ///
  /// The sample reports the install finished; outside demo it throws
  /// [CapabilityUnavailable] instead. Android's install dialog is the phone's,
  /// so a real install always ends with the owner's confirmation.
  Future<AppUpdateCapability> install(AppRelease release) async {
    final data = await _capability(installCapability);
    return parseModel(
      installCapability,
      () => AppUpdateCapability.fromJson(data),
    );
  }

  Future<Map<String, dynamic>> _capability(String name) async {
    if (!available) throw CapabilityUnavailable(name);
    return capabilityFixture(name);
  }
}
