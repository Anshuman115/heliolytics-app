import 'dart:io';

import 'package:get/get.dart';

import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/app/usage_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/modules/about/controllers/about_controller.dart';

/// Registers the About controller over the services from main.dart.
///
/// The platform word is the phone's operating system name with its first
/// letter upper case, such as `Android`.
class AboutBinding extends Bindings {
  @override
  void dependencies() {
    Get.lazyPut<AboutController>(
      () => AboutController(
        version: Get.find<AppVersionService>(),
        releases: Get.find<ReleaseService>(),
        auth: Get.find<AuthKeyStorage>(),
        usage: Get.find<UsageService>(),
        platform: _platformWord,
      ),
    );
  }

  static String get _platformWord {
    final os = Platform.operatingSystem;
    if (os.isEmpty) return os;
    return os[0].toUpperCase() + os.substring(1);
  }
}
