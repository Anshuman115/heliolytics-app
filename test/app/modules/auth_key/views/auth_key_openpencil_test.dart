// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_settings_view.dart';

import '../../../core/support/screen_harness.dart';
import '../auth_key_test_support.dart';

Widget _screen(AuthKeyPageState state) {
  AuthKeyOpenPencilFixture().put(state);
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: const AuthKeySettingsView(),
    ),
  );
}

void main() {
  screenCaptureTests('you-settings/auth-key', {
    '00-empty': () => _screen(AuthKeyPageState.empty),
    '01-wrong-length': () => _screen(AuthKeyPageState.wrongLength),
    '02-not-hex': () => _screen(AuthKeyPageState.notHex),
    '03-key-shown': () => _screen(AuthKeyPageState.keyShown),
    '04-saving': () => _screen(AuthKeyPageState.saving),
    '05-save-failed': () => _screen(AuthKeyPageState.saveFailed),
    '06-saved': () => _screen(AuthKeyPageState.saved),
  });
}
