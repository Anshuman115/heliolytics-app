// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/modules/backup/views/backup_view.dart';

import '../../../core/support/screen_harness.dart';
import '../backup_view_support.dart';

Widget _screen(BackupViewFixture fixture) {
  fixture.put();
  return const BackupView();
}

void main() {
  screenCaptureTests('you-settings/backup', {
    '00-daily-backup-on': () => _screen(BackupViewFixture.on()),
    '01-choose-folder': () => _screen(BackupViewFixture.chooseFolder()),
    '02-running': () => _screen(BackupViewFixture.running()),
    '03-done': () => _screen(BackupViewFixture.done()),
    '04-restore-list': () => _screen(BackupViewFixture.restoreList()),
    '05-restore-confirm': () => _screen(BackupViewFixture.restoreConfirm()),
    '06-off-first-use': () => _screen(BackupViewFixture.firstUse()),
    '07-failed': () => _screen(BackupViewFixture.failed()),
    '08-offline': () => _screen(BackupViewFixture.offline()),
    '09-restored': () => _screen(BackupViewFixture.restored()),
  });
}
