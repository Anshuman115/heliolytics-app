import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// Where the app must go instead of [location], or null to stay.
///
/// A server comes first, then the profile, then a strap auth key. The server
/// pages always stay open. [connected] is false only on a phone that never
/// signed in; one the server signed out keeps working with saved data. Once the key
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
  required bool connected,
  required bool onboardingComplete,
  required bool hasKey,
  String? coldStartResume,
  String? backTo,
}) {
  if (location == Routes.setupServer ||
      location == Routes.setupPassword ||
      location == Routes.server) {
    return null;
  }
  if (!connected) {
    if (onboardingComplete) return Routes.setupServer;
    return location == Routes.intro ? null : Routes.intro;
  }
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
/// saved the phone is paired and the gate sends it Home: a first sync that
/// failed, waits for an upload or never ran is a recoverable Today and Strap
/// state, never a reason to reopen setup. Setup is then off screen, so its
/// pending mark is cleared here; left set it would hold automatic sync and
/// resend until a manual upload. A secure store read that fails is no pairing
/// decision either; the app stays where the user left it and the screen shows
/// its own problem.
Future<String?> strapSetupResume(AuthKeyStorage auth) async {
  try {
    if (!await auth.hasKey()) return null;
    if (!await auth.hasMac()) return SetupWizard.first;
    await auth.completeSetup();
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

/// Whether a strap auth key is saved, for the first route. A secure store read
/// that fails is no "no key" decision: the key is assumed saved, so the app
/// stays where the user left it instead of opening Auth key, and the screen
/// shows its own problem.
Future<bool> readHasKeyAtBoot(AuthKeyStorage auth) async {
  try {
    return await auth.hasKey();
  } catch (error) {
    AppLogger.instance.log(
      'Auth key read failed at start',
      tag: 'setup',
      error: error,
    );
    return true;
  }
}

/// Applies [setupRedirect] to every route the app opens.
class SetupGateMiddleware extends GetMiddleware {
  @override
  RouteSettings? redirect(String? route) {
    final setup = Get.find<SetupStateService>();
    final target = setupRedirect(
      location: Uri.parse(route ?? Routes.home).path,
      connected: setup.connected,
      onboardingComplete: setup.onboardingDone.value,
      hasKey: setup.hasKey.value,
      coldStartResume: setup.takeColdStartResume(),
      backTo: setup.backTo,
    );
    return target == null ? null : RouteSettings(name: target);
  }
}
