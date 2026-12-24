// ignore_for_file: deprecated_member_use


import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/modules/sleep_edit/controllers/delete_sleep_controller.dart';
import 'package:heliolytics/modules/sleep_edit/views/delete_sleep_view.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_edit_copy.dart';
import 'package:heliolytics/modules/sleep_edit/views/sleep_undo_toast.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../sleep_edit_test_support.dart';

Future<DeleteSleepController> _pump(
  WidgetTester tester,
  DeleteSleepFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 864);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 864),
        child: themed(mode, TdDayState.on, const DeleteSleepView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  setUpAll(registerSleepEditFallbacks);
  tearDown(resetGetx);

  for (final mode in [TdMode.light, TdMode.dark]) {
    testWidgets(
      'the confirm sheet names the night and its effects (${mode.name})',
      (tester) async {
        await _pump(tester, DeleteSleepFixture.confirm(), mode: mode);

        expect(find.text("Delete last night's sleep?"), findsOneWidget);
        expect(
          find.text('Mon 30 Nov \u00b7 22:58\u201306:44 \u00b7 7h 46m'),
          findsOneWidget,
        );
        expect(find.text('Leaves totals and scores'), findsOneWidget);
        expect(find.text('Heart rate stays'), findsOneWidget);
        expect(find.text('Restore for 7 days'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);
      },
    );
  }

  testWidgets('a failed delete swaps the effects for the banner and a retry', (
    tester,
  ) async {
    await _pump(tester, DeleteSleepFixture.deleteFailed());

    expect(find.text("Couldn't delete"), findsOneWidget);
    expect(find.text('No cloud. Nothing changed.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Heart rate stays'), findsNothing);
  });

  testWidgets('a failed delete shows the server message', (tester) async {
    await _pump(
      tester,
      DeleteSleepFixture.deleteFailed(message: 'Night already deleted'),
    );

    expect(find.text("Couldn't delete"), findsOneWidget);
    expect(find.text('Night already deleted'), findsOneWidget);
    expect(find.text('No cloud. Nothing changed.'), findsNothing);
  });

  testWidgets('a deleted night drops the sheet and offers the undo', (
    tester,
  ) async {
    final controller = await _pump(tester, DeleteSleepFixture.deletedUndo());

    expect(controller.pageState, DeleteSleepState.deletedUndo);
    expect(find.text("Last night's sleep deleted"), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    expect(find.text("Delete last night's sleep?"), findsNothing);
  });

  testWidgets('a landed undo closes the route instead of reopening the sheet', (
    tester,
  ) async {
    final controller = DeleteSleepFixture.deletedUndo().put();
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    themed(TdMode.light, TdDayState.on, const DeleteSleepView()),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();

    expect(controller.pageState, DeleteSleepState.confirm);
    expect(find.byType(DeleteSleepView), findsNothing);
    expect(find.text("Delete last night's sleep?"), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('the delete button asks the controller to delete', (
    tester,
  ) async {
    final controller = await _pump(tester, DeleteSleepFixture.confirm());

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(controller.pageState, DeleteSleepState.deletedUndo);
    expect(find.text("Last night's sleep deleted"), findsOneWidget);
  });

  testWidgets('cancel closes the route back to the page beneath', (
    tester,
  ) async {
    final controller = DeleteSleepFixture.confirm().put();
    await tester.pumpWidget(
      const GetMaterialApp(
        home: ColoredBox(
          color: Colors.transparent,
          child: Text('night behind'),
        ),
      ),
    );
    Get.to<void>(
      () => SizedBox.fromSize(
        size: const Size(360, 864),
        child: themed(TdMode.light, TdDayState.on, const DeleteSleepView()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text("Delete last night's sleep?"), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('night behind'), findsOneWidget);
    expect(controller.pageState, isNot(DeleteSleepState.restoreConfirm));
  });

  testWidgets('a delete leaves a toast that goes and fails its undo aloud', (
    tester,
  ) async {
    final fixture = DeleteSleepFixture.confirm();
    fixture.put();
    when(
      () => fixture.sleep.restoreSession(any()),
    ).thenThrow(Exception('offline'));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 864);
    addTearDown(tester.view.reset);
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        // The toast outlives the page, so it draws under the app theme.
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: Builder(
          builder: (context) => Column(
            children: [
              TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => themed(
                      TdMode.light,
                      TdDayState.on,
                      const DeleteSleepView(),
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
              TextButton(onPressed: () => taps++, child: const Text('beneath')),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('beneath'));
    expect(taps, 1);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text(SleepEditCopy.couldNotRestore), findsOneWidget);
    expect(find.text(SleepEditCopy.retry), findsOneWidget);

    await tester.pump(SleepUndoToast.stay);
    await tester.pumpAndSettle();
    expect(find.text(SleepEditCopy.couldNotRestore), findsNothing);
  });

  testWidgets('a night that did not arrive offers Retry and Cancel', (
    tester,
  ) async {
    final fixture = DeleteSleepFixture.confirm();
    final controller = fixture.put();
    when(
      () => fixture.trends.sleepDay(any()),
    ).thenThrow(Exception('offline'));
    await controller.load();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 864);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: themed(TdMode.light, TdDayState.on, const DeleteSleepView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text(SleepEditCopy.nightDidNotArrive), findsOneWidget);
    expect(find.text(SleepEditCopy.retry), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });
}
