import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/strap_pairing.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/routes/middlewares/setup_gate_middleware.dart';

/// Onboarding and auth-key status for [SetupGateMiddleware].
///
/// Reads the existing Riverpod providers until they move to GetX services.
/// When either value changes while a screen is open (onboarding finishes, the
/// auth key is removed), it moves the app to where [setupRedirect] says.
class SetupStateService extends GetxService {
  SetupStateService(
    this._container, {
    void Function(String route)? goTo,
    String? coldStartResume,
  }) : _goTo = goTo ?? Get.offAllNamed,
       _coldStartResume = coldStartResume;

  final ProviderContainer _container;
  String? _coldStartResume;
  final void Function(String route) _goTo;
  final List<ProviderSubscription<Object?>> _subscriptions = [];

  bool get onboardingComplete =>
      _container.read(onboardingProvider).onboardingComplete;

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

  bool? get hasKey => _container.read(authKeyStatusProvider).valueOrNull;

  /// The profile saved on this device, for prefilling About you.
  Future<UserProfile?> readProfile() =>
      _container.read(userProfileStorageProvider).readProfile();

  /// Saves the setup profile and completes onboarding; [_enforce] then moves
  /// the app to the auth key step.
  Future<void> saveProfile(UserProfile profile) {
    backTo = null;
    return _container.read(onboardingProvider.notifier).saveProfile(profile);
  }

  /// The auth key saved on this phone, or null when there is none.
  Future<String?> readAuthKey() =>
      _container.read(authKeyStorageProvider).read();

  /// Saves a validated setup auth key and invalidates the strap link;
  /// [_enforce] then moves the app past the auth key step.
  Future<void> saveAuthKey(String key) {
    backTo = null;
    return _container.read(strapPairingProvider).saveAuthKey(key);
  }

  /// Removes the saved strap and its key from this phone; [_enforce] then
  /// moves the app to the Auth key step.
  Future<void> forgetStrap() => _container.read(strapPairingProvider).forget();

  @override
  void onInit() {
    super.onInit();
    _subscriptions
      ..add(_container.listen(onboardingProvider, (_, _) => _enforce()))
      ..add(_container.listen(authKeyStatusProvider, (_, _) => _enforce()));
  }

  void _enforce() {
    final current = Get.currentRoute;
    if (current.isEmpty) return;
    final target = setupRedirect(
      location: Uri.parse(current).path,
      onboardingComplete: onboardingComplete,
      hasKey: hasKey,
      backTo: backTo,
    );
    if (target != null) _goTo(target);
  }

  @override
  void onClose() {
    for (final s in _subscriptions) {
      s.close();
    }
    super.onClose();
  }
}
