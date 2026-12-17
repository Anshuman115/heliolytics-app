// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/sleep_edit/controllers/delete_sleep_controller.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/deleted_sleep_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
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
        child: themeWithoutMaterial(
          mode,
          TdDayState.on,
          const DeletedSleepView(),
        ),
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
    testWidgets('the list counts the nights kept for restore (${mode.name})', (
      tester,
    ) async {
      await _pump(tester, DeleteSleepFixture.list(), mode: mode);

      expect(find.text('2'), findsOneWidget);
      expect(find.text('Back within 7 days'), findsOneWidget);
      expect(find.text('to restore'), findsOneWidget);
      expect(find.text('Restore'), findsNWidgets(2));
    });
  }

  testWidgets('an empty list says so and points at nothing to restore', (
    tester,
  ) async {
    await _pump(tester, DeleteSleepFixture.nothingDeleted());

    expect(find.text('0'), findsOneWidget);
    expect(find.text('Nothing deleted'), findsOneWidget);
    expect(find.text('Deleted sleep waits here 7 days.'), findsOneWidget);
    expect(find.text('Restore'), findsNothing);
  });

  testWidgets('a restore asks first and reports the night back', (
    tester,
  ) async {
    final controller = await _pump(tester, DeleteSleepFixture.list());

    await tester.tap(find.text('Restore').first);
    await tester.pumpAndSettle();

    expect(controller.pageState, DeleteSleepState.restoreConfirm);
    expect(find.text('Restore this sleep?'), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('Restore this sleep?')),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text('Counts in totals again'), findsOneWidget);

    await tester.tap(find.text('Restore').last);
    await tester.pumpAndSettle();

    expect(controller.pageState, DeleteSleepState.restored);
    expect(find.textContaining('Sleep restored'), findsOneWidget);
    expect(controller.lastRestored.value, isNotNull);
  });

  testWidgets('a session with no score leaves the score effect out', (
    tester,
  ) async {
    await _pump(tester, DeleteSleepFixture.list());

    // The second row is the nap, which the server did not score.
    await tester.tap(find.text('Restore').last);
    await tester.pumpAndSettle();

    expect(find.text('Restore this sleep?'), findsOneWidget);
    expect(find.text('Counts in totals again'), findsOneWidget);
    expect(find.textContaining('Score back to'), findsNothing);
  });

  testWidgets('a failed restore keeps the sheet and retries the same session', (
    tester,
  ) async {
    final fixture = DeleteSleepFixture.restoreConfirm();
    final controller = await _pump(tester, fixture);
    when(() => fixture.sleep.restoreSession(any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.serverError,
        path: '/api/sleep/slp_01J/restore',
      ),
    );

    await tester.tap(find.text('Restore').last);
    await tester.pumpAndSettle();

    expect(controller.restoreFailed.value, isTrue);
    expect(find.text("Couldn't restore"), findsOneWidget);
    expect(find.text('Nothing changed.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    verify(() => fixture.sleep.restoreSession(sleepEditId)).called(2);
    expect(controller.selected.value, isNotNull);
  });

  testWidgets('a failed restore shows the server message', (tester) async {
    final fixture = DeleteSleepFixture.restoreConfirm();
    await _pump(tester, fixture);
    when(() => fixture.sleep.restoreSession(any())).thenAnswer(
      (_) async => throw const ApiException(
        type: ApiFailureType.conflict,
        path: '/api/sleep/slp_01J/restore',
        statusCode: 409,
        message: 'The hold has ended',
      ),
    );

    await tester.tap(find.text('Restore').last);
    await tester.pumpAndSettle();

    expect(find.text("Couldn't restore"), findsOneWidget);
    expect(find.text('The hold has ended'), findsOneWidget);
    expect(find.text('Nothing changed.'), findsNothing);
  });

  testWidgets('the restore sheet closes on cancel without a restore', (
    tester,
  ) async {
    final controller = await _pump(tester, DeleteSleepFixture.list());

    await tester.tap(find.text('Restore').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(controller.pageState, DeleteSleepState.list);
    expect(controller.selected.value, isNull);
  });
}
