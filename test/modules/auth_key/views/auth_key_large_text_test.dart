// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/modules/auth_key/views/auth_key_settings_view.dart';

import '../../../support/large_text.dart';
import '../auth_key_test_support.dart';

Widget _page(AuthKeyPageState state) {
  AuthKeyOpenPencilFixture().put(state);
  return const AuthKeySettingsView();
}

final Map<String, Widget Function()> authKeyPages = {
  for (final state in AuthKeyPageState.values) state.name: () => _page(state),
};

void main() => largeTextTests(authKeyPages);
