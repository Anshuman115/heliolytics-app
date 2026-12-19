import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Where the app must go instead of [location], or null to stay.
///
/// Profile setup comes first; then a strap auth key is required. Once the key
/// is saved, Auth key hands over to the strap steps ([SetupWizard.first]); the
/// wizard ends at Home.
///
/// [coldStartResume] is the strap step an interrupted setup resumes at (see
/// [strapSetupResume]). Pass it only for the route chosen at cold start: Home
/// stays open while the first sync runs, so later routes must not get it.
///
/// The Zepp sign-in page stays reachable without a key: the Auth key gate
/// opens it to fetch one.
///
/// [backTo] is the step the user just went back to on purpose. About you
/// (key still missing) and Auth key (key already saved) stay open there; the
/// next save clears it and the gate moves forward again.
String? setupRedirect({
  required String location,
  required bool onboardingComplete,
  required bool hasKey,
  String? coldStartResume,
  String? backTo,
}) {
  if (!onboardingComplete) {
    if (location == Routes.intro ||
        location == Routes.setupAboutYou) {
      return null;
    }
    return Routes.intro;
  }
  final onAuth = location == Routes.auth;
  if (location == backTo && (onAuth || location == Routes.setupAboutYou)) {
    return null;
  }
  if (!hasKey && !onAuth && location != Routes.zeppSignIn) return Routes.auth;
  if (hasKey && onAuth) return SetupWizard.first;
  if (hasKey && coldStartResume != null && location != coldStartResume) {
    return coldStartResume;
  }
  return null;
}

/// The strap step to reopen when the app starts with the key saved but the
/// strap setup unfinished, or null when there is nothing to resume.
///
/// No strap picked: back to the first strap step. Once a strap address is
/// saved the phone is paired: a first sync that failed, waits for an upload or
/// never ran is a recoverable Today and Strap state, never a reason to reopen
/// setup. A secure store read that fails is no pairing decision either; the
/// app stays where the user left it and the screen shows its own problem.
Future<String?> strapSetupResume(AuthKeyStorage auth) async {
  try {
    if (!await auth.hasKey()) return null;
    if (!await auth.hasMac()) return SetupWizard.first;
    return null;
  } catch (error) {
    AppLogger.instance.log(
      'Strap setup resume read failed',
      tag: 'setup',
      error: error,
    );
    return null;
  }
}

/// Applies [setupRedirect] to every route the app opens.
class SetupGateMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final setup = Get.find<SetupStateService>();
    final target = setupRedirect(
      location: Uri.parse(route ?? Routes.home).path,
      onboardingComplete: setup.onboardingDone.value,
      hasKey: setup.hasKey.value,
      coldStartResume: setup.takeColdStartResume(),
      backTo: setup.backTo,
    );
    return target == null ? null : RouteSettings(name: target);
  }
}
