import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Where the app must go instead of [location], or null to stay.
///
/// Profile setup comes first; then a strap auth key is required. Once the key
/// is saved, Auth key hands over to the strap steps ([SetupWizard.first]); the
/// wizard ends at Home. [hasKey] is null until storage has been read, so the
/// auth screen never flashes on cold start.
String? setupRedirect({
  required String location,
  required bool onboardingComplete,
  required bool? hasKey,
}) {
  if (!onboardingComplete) {
    if (location == Routes.intro ||
        location == Routes.profile ||
        location == Routes.setupAboutYou) {
      return null;
    }
    return Routes.intro;
  }
  final onAuth = location == Routes.auth;
  if (hasKey == false && !onAuth) return Routes.auth;
  if (hasKey != false && onAuth) return SetupWizard.first;
  return null;
}

/// Applies [setupRedirect] to every route the app opens.
class SetupGateMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final setup = Get.find<SetupStateService>();
    final target = setupRedirect(
      location: Uri.parse(route ?? Routes.home).path,
      onboardingComplete: setup.onboardingComplete,
      hasKey: setup.hasKey,
    );
    return target == null ? null : RouteSettings(name: target);
  }
}
