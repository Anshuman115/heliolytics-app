import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/api/server_sign_in.dart';
import 'package:heliolytics/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/routes/app_routes.dart';

/// The server address and password: two setup steps, and one page in You.
class ServerController extends GetxController {
  ServerController({
    required ServerSignIn signIn,
    required SetupStateService setup,
  }) : _signIn = signIn,
       _setup = setup;

  final ServerSignIn _signIn;
  final SetupStateService _setup;

  /// As typed, or the origin once checked.
  late final address = (server.origin?.toString() ?? '').obs;
  final password = ''.obs;
  final passwordHidden = true.obs;
  final busy = false.obs;
  final addressProblem = RxnString();
  final passwordProblem = RxnString();

  ServerConnection get server => _signIn.server;

  void setAddress(String value) {
    address.value = value;
    addressProblem.value = null;
  }

  void setPassword(String value) {
    password.value = value;
    passwordProblem.value = null;
  }

  /// Setup, first step: moves on once a Heliolytics server answers.
  Future<void> submitAddress() => _run(addressProblem, () async {
    address.value = (await _signIn.check(address.value)).toString();
    // Not awaited: it completes only when the pushed page closes.
    unawaited(Get.toNamed<void>(Routes.setupPassword));
  });

  /// Setup, second step. Coming back to it while signed in needs no password.
  Future<void> submitPassword() => _run(passwordProblem, () async {
    final origin = Uri.parse(address.value);
    if (!staysSignedIn) await _signIn.signIn(origin, password.value);
    _setup.serverConnected();
  });

  /// The page in You: both steps at once.
  Future<void> submitBoth() async {
    Uri? origin;
    await _run(addressProblem, () async {
      origin = await _signIn.check(address.value);
    });
    final checked = origin;
    if (checked == null) return;
    await _run(passwordProblem, () async {
      await _signIn.signIn(checked, password.value);
      _setup.serverConnected();
    });
  }

  bool get staysSignedIn =>
      password.value.isEmpty &&
      server.status.value == ServerStatus.signedIn &&
      server.origin.toString() == address.value;

  Future<void> _run(RxnString problem, Future<void> Function() step) async {
    if (busy.value) return;
    busy.value = true;
    problem.value = null;
    try {
      await step();
    } on ServerSignInException catch (e) {
      problem.value = e.message;
    } finally {
      busy.value = false;
    }
  }
}
