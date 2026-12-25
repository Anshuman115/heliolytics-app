import 'package:get/get.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/strap_state_cleaner.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/middlewares/setup_gate_middleware.dart';
import 'package:heliolytics/routes/replace_all_pages.dart';

/// Server, onboarding and auth-key status for [SetupGateMiddleware].
///
/// Both flags are read once before the app starts and only change through
/// the methods here. After each change it moves the app to where
/// [setupRedirect] says (onboarding finishes, the auth key is saved or
/// removed).
class SetupStateService extends GetxService {
  SetupStateService({
    required ServerConnection server,
    required UserProfileStorage profiles,
    required AuthKeyStorage auth,
    required BandSessionService band,
    required StrapStateCleaner strapState,
    required bool onboardingDone,
    required bool hasKey,
    void Function(String route)? goTo,
    String? coldStartResume,
  }) : _server = server,
       _profiles = profiles,
       _auth = auth,
       _band = band,
       _strapState = strapState,
       onboardingDone = onboardingDone.obs,
       hasKey = hasKey.obs,
       _goTo = goTo ?? replaceAllPages,
       _coldStartResume = coldStartResume;

  final ServerConnection _server;
  final UserProfileStorage _profiles;
  final AuthKeyStorage _auth;
  final BandSessionService _band;
  final StrapStateCleaner _strapState;
  final void Function(String route) _goTo;
  String? _coldStartResume;

  /// True once this phone signed in to a server, also after a sign-out.
  bool get connected => _server.status.value != ServerStatus.none;

  /// True once the setup profile was saved.
  final RxBool onboardingDone;

  /// True while an auth key is saved on this phone.
  final RxBool hasKey;

  /// The strap step an interrupted setup reopens at, read from storage before
  /// the first screen. Given out once, to the route chosen at cold start.
  String? takeColdStartResume() {
    final resume = _coldStartResume;
    _coldStartResume = null;
    return resume;
  }

  /// The setup step the user went back to on purpose; [setupRedirect] keeps
  /// it open. A save clears it so the gate moves forward again.
  String? backTo;

  /// Moves on after a sign-in: to About you from a setup step, else Home,
  /// where every page loads again from the server.
  void serverConnected() {
    // A Back press in a finished setup must not reopen it on a later sign-in,
    // so the page that signed in decides, not [backTo].
    final inSetup =
        !onboardingDone.value || Get.currentRoute.startsWith('/setup/');
    backTo = null;
    _goTo(inSetup ? Routes.setupAboutYou : Routes.home);
  }

  /// The profile saved on this device, for prefilling About you.
  Future<UserProfile?> readProfile() => _profiles.readProfile();

  /// Saves the setup profile and completes onboarding, then moves setup
  /// forward according to whether an auth key is already saved.
  Future<void> saveProfile(UserProfile profile) async {
    backTo = null;
    await _profiles.saveProfile(profile);
    await _profiles.markOnboardingComplete();
    onboardingDone.value = true;
    if (hasKey.value) {
      _goTo(SetupWizard.first);
    } else {
      _enforce();
    }
  }

  /// The auth key saved on this phone, or null when there is none.
  Future<String?> readAuthKey() => _auth.read();

  /// Saves a validated auth key, drops the strap link made with the old one,
  /// then moves the app past the auth key step. Setup and Settings both save
  /// through here.
  Future<void> saveAuthKey(String key) async {
    backTo = null;
    await _band.saveAuthKey(key);
    hasKey.value = true;
    _enforce();
  }

  /// Removes the saved strap and its key from this phone, then moves the app
  /// to the Auth key step. The link drops first (which invalidates the
  /// connection generation) so nothing writes strap state again; the strap's
  /// state is cleared by its address before the key goes, so a failed Forget
  /// can be retried. Health history and pending uploads stay.
  Future<void> forgetStrap() async {
    final mac = await _auth.readMac();
    await _band.disconnect();
    await _strapState.clear(mac);
    await _band.forget();
    hasKey.value = false;
    _enforce();
  }

  void _enforce() {
    final current = Get.currentRoute;
    if (current.isEmpty) return;
    final target = setupRedirect(
      location: Uri.parse(current).path,
      connected: connected,
      onboardingComplete: onboardingDone.value,
      hasKey: hasKey.value,
      backTo: backTo,
    );
    if (target != null) _goTo(target);
  }
}
