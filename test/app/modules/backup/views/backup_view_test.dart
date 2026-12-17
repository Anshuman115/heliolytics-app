// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/models/export_job.dart';
import 'package:heliolytics/app/modules/backup/views/backup_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../backup_view_support.dart';

Future<void> _pump(WidgetTester tester, BackupViewFixture fixture) async {
  fixture.put();
  await tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      home: const BackupView(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  tearDown(resetGetx);

  testWidgets('the on state draws the daily card and the history', (
    tester,
  ) async {
    final fixture = BackupViewFixture.on();
    await _pump(tester, fixture);

    expect(find.text('On'), findsOneWidget);
    expect(find.text('daily 03:00'), findsOneWidget);
    expect(find.text('Last copy 12h ago · 14 MB'), findsOneWidget);
    expect(find.text('Daily backup'), findsOneWidget);
    expect(find.text('Documents/Heliolytics'), findsOneWidget);
    expect(find.text('LAST 30 DAYS'), findsOneWidget);
    expect(find.text('Keeps 7'), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('Back up now'), findsOneWidget);
  });

  testWidgets('the folder sheet opens, stores and closes', (tester) async {
    final fixture = BackupViewFixture.chooseFolder();
    await _pump(tester, fixture);

    expect(find.text('Not set'), findsOneWidget);
    expect(find.text('PICK A FOLDER'), findsOneWidget);
    expect(find.text('Use this folder'), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('PICK A FOLDER')),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );

    await tester.tap(find.text('Use this folder'));
    await tester.pumpAndSettle();

    expect(fixture.controller.folder, 'Documents/Heliolytics');
    expect(find.text('PICK A FOLDER'), findsNothing);
    expect(find.text('Change'), findsOneWidget);
  });

  testWidgets('the Change pill opens the folder sheet', (tester) async {
    final fixture = BackupViewFixture.on();
    await _pump(tester, fixture);

    await tester.tap(find.text('Change'));
    await tester.pumpAndSettle();

    expect(find.text('PICK A FOLDER'), findsOneWidget);
  });

  testWidgets('the running state drops the switch card and cancels once', (
    tester,
  ) async {
    final fixture = BackupViewFixture.running();
    final pending = Completer<ExportJob>();
    when(
      () => fixture.exports.cancel('exp_02'),
    ).thenAnswer((_) => pending.future);
    await _pump(tester, fixture);

    expect(find.text('62%'), findsOneWidget);
    expect(find.text('Packing tables · 19 of 31'), findsOneWidget);
    expect(find.text('Daily backup'), findsNothing);
    expect(find.text('plugged in is best'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    pending.complete(
      const ExportJob(
        jobId: 'exp_02',
        state: ExportState.failed,
        error: 'cancelled',
      ),
    );
    await tester.pumpAndSettle();

    verify(() => fixture.exports.cancel('exp_02')).called(1);
    expect(fixture.controller.failed, isFalse);
  });

  testWidgets('the done state draws the zip and leaves on Done', (
    tester,
  ) async {
    final fixture = BackupViewFixture.done();
    await _pump(tester, fixture);

    expect(find.text('Done'), findsNWidgets(2));
    expect(find.text('14.2 MB'), findsOneWidget);
    expect(find.text('hl-2026-12-05.zip'), findsOneWidget);
    expect(find.text('31 tables · 14.2 MB'), findsOneWidget);
    expect(find.text('Backed up'), findsOneWidget);

    await tester.tap(find.widgetWithText(TdButton, 'Done'));
    await tester.pumpAndSettle();

    expect(fixture.controller.done, isFalse);
    expect(find.text('On'), findsOneWidget);
  });

  testWidgets('the first use state turns the daily copy on', (tester) async {
    final fixture = BackupViewFixture.firstUse();
    await _pump(tester, fixture);

    expect(find.text('Off'), findsOneWidget);
    expect(find.text('no copy yet'), findsOneWidget);
    expect(find.text('None yet'), findsOneWidget);
    expect(find.text('Turn on'), findsOneWidget);

    await tester.tap(find.text('Turn on'));
    await tester.pumpAndSettle();

    expect(fixture.controller.daily, isTrue);
    expect(find.text('On'), findsOneWidget);
  });

  testWidgets('the failed state names the missing folder', (tester) async {
    final fixture = BackupViewFixture.failed();
    await _pump(tester, fixture);

    expect(find.text('Last backup failed'), findsOneWidget);
    expect(find.text('Folder is gone'), findsOneWidget);
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('3 days ago'), findsOneWidget);
    expect(find.text('Pick a folder again'), findsOneWidget);
    expect(find.text('3 missed'), findsOneWidget);
    expect(find.text('Pick a folder'), findsOneWidget);
  });

  testWidgets('the offline state offers no start', (tester) async {
    final fixture = BackupViewFixture.offline();
    await _pump(tester, fixture);

    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Backup waits for a link'), findsOneWidget);
    expect(find.text('Waiting'), findsOneWidget);
    expect(find.text('next 03:00'), findsOneWidget);
    expect(find.text('Last copy 12h ago'), findsOneWidget);

    await tester.tap(find.text('Back up now'));
    await tester.pump();
    verifyNever(() => fixture.exports.startDaily());
  });

  testWidgets('a copy opens the confirm and restores', (tester) async {
    final fixture = BackupViewFixture.restoreList();
    await _pump(tester, fixture);

    expect(find.text('Restore'), findsOneWidget);
    expect(find.text('5'), findsOneWidget);
    expect(find.text('copies'), findsOneWidget);
    expect(find.text('On this phone'), findsOneWidget);
    expect(find.text('05 Dec · 03:02'), findsOneWidget);
    expect(find.text('14.2 MB · 31 tables'), findsOneWidget);
    expect(find.text('From a file…'), findsOneWidget);

    await tester.tap(find.text('04 Dec · 03:01'));
    await tester.pumpAndSettle();

    expect(find.text('Restore 04 Dec?'), findsOneWidget);
    expect(
      find.text("Fills in what's missing. Nothing is deleted."),
      findsOneWidget,
    );

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Restore 04 Dec?'), findsNothing);

    await tester.tap(find.text('04 Dec · 03:01'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TdButton, 'Restore'));
    await tester.pumpAndSettle();

    expect(find.text('restored'), findsOneWidget);
    expect(find.text('From 04 Dec'), findsOneWidget);
    expect(find.text('4,120'), findsOneWidget);
    expect(find.text('SETTINGS'), findsOneWidget);
    expect(find.text('FILLED IN'), findsOneWidget);
    expect(find.text('Restored'), findsOneWidget);
  });

  testWidgets('the restored state leaves on Done', (tester) async {
    final fixture = BackupViewFixture.restored();
    await _pump(tester, fixture);

    expect(find.text('restored'), findsOneWidget);
    expect(find.text('From 04 Dec'), findsOneWidget);
    expect(find.text('4,120'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('SKIPPED'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);

    await tester.tap(find.widgetWithText(TdButton, 'Done'));
    await tester.pumpAndSettle();

    expect(find.text('restored'), findsNothing);
    expect(find.text('On'), findsOneWidget);
  });
}
