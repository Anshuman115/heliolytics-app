// ignore_for_file: deprecated_member_use

import 'package:heliolytics/app/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/app/modules/setup/views/auth_key_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../../auth_key/auth_key_test_support.dart';

void main() {
  screenCaptureTests('setup/auth-key', {
    'empty': () {
      AuthKeyOpenPencilFixture().put(AuthKeyPageState.empty);
      return const AuthKeyView();
    },
    'wrong-length': () {
      AuthKeyOpenPencilFixture().put(AuthKeyPageState.wrongLength);
      return const AuthKeyView();
    },
    'not-hex': () {
      AuthKeyOpenPencilFixture().put(AuthKeyPageState.notHex);
      return const AuthKeyView();
    },
    'saving': () {
      AuthKeyOpenPencilFixture().put(AuthKeyPageState.saving);
      return const AuthKeyView();
    },
    'save-failed': () {
      AuthKeyOpenPencilFixture().put(AuthKeyPageState.saveFailed);
      return const AuthKeyView();
    },
  });
}
