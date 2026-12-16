// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/profile_extras/controllers/profile_extras_controller.dart';
import 'package:heliolytics/app/modules/profile_extras/views/profile_extras_view.dart';

import '../../../core/support/screen_harness.dart';
import '../profile_extras_test_support.dart';

Widget _frame({
  bool loading = false,
  bool failed = false,
  bool offline = false,
  bool betaBlockers = false,
  bool pregnant = false,
  String? level,
  int? need,
  ProfileExtrasSaveStatus saveStatus = ProfileExtrasSaveStatus.idle,
}) {
  ProfileExtrasOpenPencilFixture().put(
    loading: loading,
    failed: failed,
    offline: offline,
    betaBlockers: betaBlockers,
    pregnant: pregnant,
    level: level,
    need: need,
    saveStatus: saveStatus,
  );
  return const ProfileExtrasView();
}

void main() {
  screenCaptureTests('you-settings/profile-extras', {
    '00-default': _frame,
    '01-edited': () => _frame(level: 'mid', betaBlockers: true, need: 450),
    '02-saved': () => _frame(
      level: 'mid',
      betaBlockers: true,
      need: 450,
      saveStatus: ProfileExtrasSaveStatus.saved,
    ),
    '03-pregnant-on': () =>
        _frame(level: 'mid', betaBlockers: true, pregnant: true, need: 450),
    '04-save-failed': () => _frame(
      level: 'mid',
      betaBlockers: true,
      need: 450,
      saveStatus: ProfileExtrasSaveStatus.failed,
    ),
    '05-loading': () => _frame(loading: true),
    '06-offline': () => _frame(offline: true),
    '07-load-failed': () => _frame(failed: true),
  });
}
