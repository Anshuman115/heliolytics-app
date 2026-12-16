// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/night/views/night_view.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/delete_sleep_view.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/deleted_sleep_view.dart';

import '../../../core/support/screen_harness.dart';
import '../sleep_edit_test_support.dart';

/// The frame OpenPencil draws: the Night page with the delete route's scrim and
/// sheet stacked over it.
Widget _night(DeleteSleepFixture fixture) {
  fixture.put();
  fixture.nightPage();
  return const Stack(
    fit: StackFit.expand,
    children: [NightView(), DeleteSleepView()],
  );
}

Widget _list(DeleteSleepFixture fixture) {
  fixture.put();
  return const DeletedSleepView();
}

void main() {
  setUpAll(registerSleepEditFallbacks);
  screenCaptureTests('sleep/delete-sleep', {
    '00-confirm': () => _night(DeleteSleepFixture.confirm()),
    '01-deleted-undo': () => _night(DeleteSleepFixture.deletedUndo()),
    '02-deleted-sleep-page': () => _list(DeleteSleepFixture.list()),
    '03-restore-confirm': () => _list(DeleteSleepFixture.restoreConfirm()),
    '04-delete-failed': () => _night(DeleteSleepFixture.deleteFailed()),
    '05-nothing-deleted': () => _list(DeleteSleepFixture.nothingDeleted()),
    '06-restored': () => _list(DeleteSleepFixture.restored()),
  });
}
