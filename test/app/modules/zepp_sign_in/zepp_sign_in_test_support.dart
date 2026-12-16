import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/controllers/zepp_sign_in_controller.dart';

import '../auth_key/auth_key_test_support.dart' show MockZeppSignInService;

export '../auth_key/auth_key_test_support.dart' show MockZeppSignInService;

/// The key the fixture account holds; it ends in OpenPencil's `a3f2`.
const String zeppKey = '8d334e725b1ac6f0d77b02e89c41a3f2';

/// OpenPencil's email and address.
const String zeppEmail = 'anshu@example.com';
const String zeppMac = 'C8:0F:10:AB:A3:F2';

/// OpenPencil's ten-character password. Tests use it to prove it is never logged.
const String zeppPassword = 'hunter2hunter2';

const ZeppAccount keyedAccount = ZeppAccount(
  devices: [ZeppDevice(name: 'Helio strap', mac: zeppMac, authKey: zeppKey)],
);

const ZeppAccount noStrapAccount = ZeppAccount(devices: []);

const ZeppAccount noKeyAccount = ZeppAccount(
  devices: [ZeppDevice(name: 'Helio strap', mac: zeppMac)],
);

/// A Zepp sign-in controller over a mocked service.
class ZeppSignInFixture {
  ZeppSignInFixture();

  final MockZeppSignInService zepp = MockZeppSignInService();

  /// How many sign-in requests reached the service.
  int signIns = 0;

  /// Answers every [signIn] call with [answer] until it is replaced.
  void answers(Future<ZeppAccount> Function() answer) {
    when(
      () => zepp.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) {
      signIns++;
      return answer();
    });
  }

  /// A service that returns [account] at once.
  void returns(ZeppAccount account) => answers(() async => account);

  /// A service that fails with [error].
  void fails(Object error) => answers(() async => throw error);

  /// A service whose reply the test completes by hand.
  Completer<ZeppAccount> pending() {
    final completer = Completer<ZeppAccount>();
    answers(() => completer.future);
    return completer;
  }

  ZeppSignInController put({String email = zeppEmail, bool password = true}) {
    final controller = ZeppSignInController(zepp: zepp);
    Get.put(controller);
    controller.setEmail(email);
    controller.setPasswordFilled(password);
    return controller;
  }
}
