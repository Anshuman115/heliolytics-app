import 'package:get/get.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';

/// The installed app version the About row draws.
///
/// Read once at startup from the package metadata. A failed read leaves the
/// version empty and logs, so the row shows no version instead of crashing.
class AppVersionService extends GetxService {
  AppVersionService({Future<PackageInfo> Function()? readPackageInfo})
    : _readPackageInfo = readPackageInfo ?? PackageInfo.fromPlatform;

  final Future<PackageInfo> Function() _readPackageInfo;

  /// The version from the installed package, such as `1.0.2`.
  final RxString version = ''.obs;

  /// The build number from the installed package, such as `3`.
  final RxString buildNumber = ''.obs;

  /// The version and build together, such as `1.0.2+3`.
  String get label => buildNumber.value.isEmpty
      ? version.value
      : '${version.value}+${buildNumber.value}';

  Future<AppVersionService> init() async {
    try {
      final info = await _readPackageInfo();
      version.value = info.version;
      buildNumber.value = info.buildNumber;
    } catch (error) {
      AppLogger.instance.log(
        'App version read failed',
        tag: 'app',
        error: error,
      );
    }
    return this;
  }
}
