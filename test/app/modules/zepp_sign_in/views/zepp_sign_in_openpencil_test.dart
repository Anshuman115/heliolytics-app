// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_settings_view.dart';
import 'package:heliolytics/app/modules/setup/views/auth_key_view.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/controllers/zepp_sign_in_controller.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_parts.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../../auth_key/auth_key_test_support.dart';
import '../../setup/support/setup_test_services.dart';
import '../zepp_sign_in_test_support.dart';

/// The spinner repeats forever, so the capture turns animations off.
Widget _still(Widget page) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: true),
    child: page,
  ),
);

Widget _page() {
  ZeppSignInFixture().put();
  return _still(const ZeppSignInView());
}

Widget _authKey(AuthKeyPageState state) {
  AuthKeyOpenPencilFixture().put(state).zeppSignInAvailable.value = true;
  return _still(const AuthKeySettingsView());
}

Widget _setupGate() {
  final services = SetupTestServices()..zeppAvailable = true;
  addTearDown(services.dispose);
  Get.put(services.create());
  return _still(const AuthKeyView());
}

/// Types OpenPencil's ten-dot password, then puts the controller in [apply]'s state.
Future<void> _state(
  WidgetTester tester,
  void Function(ZeppSignInController controller) apply,
) async {
  await tester.enterText(find.byKey(ZeppFormCard.passwordKey), '0123456789');
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pump();
  apply(Get.find<ZeppSignInController>());
}

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));

  screenCaptureTests(
    'strap/zepp-sign-in',
    {
      '00-email-and-password': _page,
      '01-signing-in': _page,
      '02-key-fetched-and-filled': _page,
      '03-wrong-password': _page,
      '04-no-connection': _page,
      '05-auth-key-with-zepp-link': () => _authKey(AuthKeyPageState.empty),
      '06-setup-key-gate-with-zepp-link': _setupGate,
      '07-auth-key-filled-from-zepp': () =>
          _authKey(AuthKeyPageState.filledFromZepp),
      '08-no-strap-on-account': _page,
      '09-no-key-on-account': _page,
    },
    beforeCapture: (tester, stem) async {
      switch (stem) {
        case '00-email-and-password':
          await _state(tester, (_) {});
        case '01-signing-in':
          await _state(tester, (c) => c.signingIn.value = true);
        case '02-key-fetched-and-filled':
          await _state(tester, (c) => c.account.value = keyedAccount);
        case '03-wrong-password':
          await _state(
            tester,
            (c) => c.failure.value = const ZeppWrongPassword(),
          );
        case '04-no-connection':
          await _state(
            tester,
            (c) => c.failure.value = const ZeppNoConnection(),
          );
        case '08-no-strap-on-account':
          await _state(tester, (c) => c.account.value = noStrapAccount);
        case '09-no-key-on-account':
          await _state(tester, (c) => c.account.value = noKeyAccount);
      }
    },
  );
}
