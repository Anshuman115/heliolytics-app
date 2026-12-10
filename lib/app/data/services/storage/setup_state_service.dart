import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/routes/middlewares/setup_gate_middleware.dart';

/// Onboarding and auth-key status for [SetupGateMiddleware].
///
/// Reads the existing Riverpod providers until they move to GetX services.
/// When either value changes while a screen is open (onboarding finishes, the
/// auth key is removed), it moves the app to where [setupRedirect] says.
class SetupStateService extends GetxService {
  SetupStateService(this._container, {void Function(String route)? goTo})
    : _goTo = goTo ?? Get.offAllNamed;

  final ProviderContainer _container;
  final void Function(String route) _goTo;
  final List<ProviderSubscription<Object?>> _subscriptions = [];

  bool get onboardingComplete =>
      _container.read(onboardingProvider).onboardingComplete;

  bool? get hasKey => _container.read(authKeyStatusProvider).valueOrNull;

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
