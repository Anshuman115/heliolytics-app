// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/profile_edit/controllers/profile_edit_controller.dart';
import 'package:heliolytics/app/modules/profile_edit/views/profile_edit_view.dart';

import '../../../core/support/screen_harness.dart';
import '../profile_edit_test_support.dart';

Widget _screen(ProfileEditState state) {
  ProfileEditOpenPencilFixture().put(state);
  return const ProfileEditView();
}

void main() {
  screenCaptureTests('you-settings/profile-edit', {
    '00-filled': () => _screen(ProfileEditState.filled),
    '01-empty': () => _screen(ProfileEditState.empty),
    '02-name-too-long': () => _screen(ProfileEditState.nameTooLong),
    '03-control-characters': () => _screen(ProfileEditState.controlCharacters),
    '04-bad-date-format': () => _screen(ProfileEditState.badDateFormat),
    '05-date-before-1900': () => _screen(ProfileEditState.dateBefore1900),
    '06-date-in-the-future': () => _screen(ProfileEditState.dateInTheFuture),
    '07-bad-height': () => _screen(ProfileEditState.badHeight),
    '08-bad-weight': () => _screen(ProfileEditState.badWeight),
    '09-saving': () => _screen(ProfileEditState.saving),
    '10-cloud-save-failed': () => _screen(ProfileEditState.cloudSaveFailed),
    '11-saved': () => _screen(ProfileEditState.saved),
    '12-offline': () => _screen(ProfileEditState.offline),
    '13-load-failed': () => _screen(ProfileEditState.loadFailed),
  });
}
