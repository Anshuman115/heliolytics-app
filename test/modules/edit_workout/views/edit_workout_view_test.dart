// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/data/models/hr_sample.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/edit_workout/controllers/edit_workout_controller.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_copy.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_sheets.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_trim_bar.dart';
import 'package:heliolytics/modules/edit_workout/views/edit_workout_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../edit_workout_test_support.dart';

const ApiException _serverError = ApiException(
  type: ApiFailureType.serverError,
  path: '/api/activities/act_01J',
);

const ApiException _rejected = ApiException(
  type: ApiFailureType.clientError,
  path: '/api/activities/act_01J',
  statusCode: 422,
  code: 'invalid_workout_times',
  message: 'End is too soon',
);

Future<EditWorkoutController> _pump(
  WidgetTester tester,
  EditWorkoutRequest request, {
  TdMode mode = TdMode.light,
  EditWorkoutFixture? fixture,
  FutureOr<void> Function(EditWorkoutController controller)? prepare,
  bool settle = true,
  Size size = const Size(360, 760),
  double textScale = 1,
}) async {
  final f = fixture ?? (EditWorkoutFixture()..setUp());
  final controller = Get.put(f.controller(request));
  await prepare?.call(controller);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: SizedBox.fromSize(
        size: size,
        child: themed(mode, TdDayState.on, const EditWorkoutView()),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return controller;
}

EditWorkoutFixture _failingTrimFixture(ApiException error) {
  final fixture = EditWorkoutFixture()..setUp();
  when(
    () => fixture.activities.updateActivityTimes(
      any(),
      start: any(named: 'start'),
      end: any(named: 'end'),
    ),
  ).thenAnswer((_) async => throw error);
  return fixture;
}

/// Ends a test with the saved toast's close timer behind it.
Future<void> _letToastClose(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 2));
  await tester.pump();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  setUpAll(registerEditWorkoutFallbacks);
  tearDown(resetGetx);

  for (final mode in [TdMode.light, TdMode.dark]) {
    testWidgets(
      '00 trim sheet shows recorded, keeps, handles and copy (${mode.name})',
      (tester) async {
        final controller = await _pump(tester, trimRequest(), mode: mode);

        expect(controller.pageState, EditWorkoutPageState.trim);
        expect(find.text('TRIM START AND END'), findsOneWidget);
        expect(find.text('Trim workout'), findsOneWidget);
        expect(find.text('RECORDED'), findsOneWidget);
        expect(find.text('42:18'), findsOneWidget);
        expect(find.text('7:10\u20137:52'), findsOneWidget);
        expect(find.text('KEEPS'), findsOneWidget);
        expect(find.text('38:04'), findsOneWidget);
        expect(find.text('7:12\u20137:50'), findsOneWidget);
        expect(find.text('7:12'), findsWidgets);
        expect(find.text('7:50'), findsWidgets);
        expect(find.text('7:10'), findsOneWidget);
        expect(find.text('7:52'), findsOneWidget);
        expect(
          find.text('Drag the handles. Nothing recorded is deleted.'),
          findsOneWidget,
        );
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);
        expect(find.byType(EditWorkoutTrimBar), findsOneWidget);
        expect(find.byType(EditWorkoutSavedToast), findsNothing);
      },
    );

    testWidgets(
      '01 trim dragging shows the moved kept range and scrub readout (${mode.name})',
      (tester) async {
        final controller = await _pump(
          tester,
          trimRequest(),
          mode: mode,
          prepare: (controller) {
            controller.beginDrag(EditWorkoutHandle.start);
            controller.setStart(trimDraggedStart);
            controller.setEnd(trimDraggedEnd);
          },
        );

        expect(controller.pageState, EditWorkoutPageState.trimDragging);
        expect(find.text('TRIM START AND END'), findsOneWidget);
        expect(find.text('RECORDED'), findsOneWidget);
        expect(find.text('42:18'), findsOneWidget);
        expect(find.text('KEEPS'), findsOneWidget);
        expect(find.text('35:04'), findsOneWidget);
        expect(find.text('7:15\u20137:50'), findsOneWidget);
        expect(find.text('7:15'), findsWidgets);
        expect(find.text('7:50'), findsWidgets);
        expect(find.text('At 7:15'), findsOneWidget);
        expect(find.text('121 bpm \u00b7 Zone 2'), findsOneWidget);
        expect(
          find.text('Drag the handles. Nothing recorded is deleted.'),
          findsNothing,
        );
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);
      },
    );

    testWidgets(
      '02 add sheet shows the axis, draft readout, sport and day (${mode.name})',
      (tester) async {
        final controller = await _pump(tester, addRequest(), mode: mode);

        expect(controller.pageState, EditWorkoutPageState.add);
        expect(find.text('ADD A WORKOUT'), findsOneWidget);
        expect(find.text('When was it?'), findsOneWidget);
        expect(find.text('12:40'), findsOneWidget);
        expect(find.text('13:14'), findsOneWidget);
        expect(find.text('11:00'), findsOneWidget);
        expect(find.text('13:00'), findsOneWidget);
        expect(find.text('15:00'), findsOneWidget);
        expect(find.text('34 min'), findsOneWidget);
        expect(find.text('avg 142 bpm'), findsOneWidget);
        expect(find.text('Sport'), findsOneWidget);
        expect(find.text('Outdoor cycling'), findsOneWidget);
        expect(find.text('Day'), findsOneWidget);
        expect(find.text('Mon 30 Nov'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Save'), findsOneWidget);
      },
    );

    testWidgets('the add readout follows the trim window (${mode.name})', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        addRequest(
          samples: [
            HeartRateSample(
              dayKey: editWorkoutDayKey,
              sampledAt: addDraftStart,
              bpm: 100,
            ),
            HeartRateSample(
              dayKey: editWorkoutDayKey,
              sampledAt: addDraftStart.add(const Duration(minutes: 10)),
              bpm: 200,
            ),
          ],
        ),
        mode: mode,
      );

      expect(find.text('34 min'), findsOneWidget);
      expect(find.text('avg 150 bpm'), findsOneWidget);

      controller.setStart(addDraftStart.add(const Duration(minutes: 10)));
      await tester.pump();

      expect(find.text('24 min'), findsOneWidget);
      expect(find.text('avg 200 bpm'), findsOneWidget);
    });

    testWidgets(
      '03 suggested sheet shows its sport, facts and two choices (${mode.name})',
      (tester) async {
        final controller = await _pump(tester, suggestedRequest(), mode: mode);

        expect(controller.pageState, EditWorkoutPageState.suggested);
        expect(find.text('SUGGESTED'), findsOneWidget);
        expect(find.text('Looks like a workout'), findsOneWidget);
        expect(find.text('7:10'), findsOneWidget);
        expect(find.text('7:52'), findsOneWidget);
        expect(find.text('Running'), findsOneWidget);
        expect(find.text('42 min \u00b7 avg 148 bpm'), findsOneWidget);
        expect(find.text('Not a workout'), findsOneWidget);
        expect(find.text('Save it'), findsOneWidget);
        expect(find.text('Cancel'), findsNothing);
        expect(find.text('Save'), findsNothing);
      },
    );

    testWidgets(
      '04 delete confirm shows the dialog over the page (${mode.name})',
      (tester) async {
        final controller = await _pump(tester, deleteRequest(), mode: mode);

        expect(controller.pageState, EditWorkoutPageState.deleteConfirm);
        expect(find.text('Delete this workout?'), findsOneWidget);
        expect(
          find.text('Also deletes the cloud copy.\nUndo within 5 seconds.'),
          findsOneWidget,
        );
        expect(find.text('Delete'), findsOneWidget);
        expect(find.text('Keep it'), findsOneWidget);
        expect(find.text('Trim workout'), findsNothing);
        expect(find.byType(EditWorkoutTrimBar), findsNothing);
      },
    );

    testWidgets(
      '05 saved toast shows the trimmed time and Undo without a sheet (${mode.name})',
      (tester) async {
        final controller = await _pump(
          tester,
          trimRequest(),
          mode: mode,
          prepare: (controller) async => controller.save(),
        );

        expect(controller.pageState, EditWorkoutPageState.saved);
        expect(find.text('Trimmed to 7:12'), findsOneWidget);
        expect(find.text('Undo'), findsOneWidget);
        expect(find.text('Trim workout'), findsNothing);
        expect(find.text('Cancel'), findsNothing);
        expect(find.byType(EditWorkoutSavedToast), findsOneWidget);
        await _letToastClose(tester);
      },
    );

    testWidgets(
      '06 saving dims Cancel and shows Saving with no tap (${mode.name})',
      (tester) async {
        final pending = Completer<void>();
        final fixture = EditWorkoutFixture()..setUp();
        fixture.pendingSave = pending;
        final controller = await _pump(
          tester,
          trimRequest(),
          mode: mode,
          fixture: fixture,
          settle: false,
          prepare: (controller) {
            unawaited(controller.save());
          },
        );

        expect(controller.pageState, EditWorkoutPageState.saving);
        expect(find.text('TRIM START AND END'), findsOneWidget);
        expect(find.text('Trim workout'), findsOneWidget);
        expect(find.text('Saving\u2026'), findsOneWidget);
        expect(find.text('Save'), findsNothing);
        final cancel = tester.widget<TdButton>(
          find.widgetWithText(TdButton, 'Cancel'),
        );
        expect(cancel.dimmed, isTrue);
        expect(cancel.onPressed, isNull);
        final primary = tester.widget<TdButton>(
          find.widgetWithText(TdButton, 'Saving\u2026'),
        );
        expect(primary.onPressed, isNull);

        pending.complete();
        await tester.pump();
        await tester.pumpAndSettle();
        await _letToastClose(tester);
      },
    );

    testWidgets(
      '07 save failed shows the banner, Retry, Save again and keeps the draft (${mode.name})',
      (tester) async {
        final fixture = _failingTrimFixture(_serverError);
        final controller = await _pump(
          tester,
          trimRequest(),
          mode: mode,
          fixture: fixture,
          prepare: (controller) async => controller.save(),
        );

        expect(controller.pageState, EditWorkoutPageState.saveFailed);
        expect(find.text('TRIM START AND END'), findsOneWidget);
        expect(find.text('Trim workout'), findsOneWidget);
        expect(find.text("Couldn't save"), findsOneWidget);
        expect(find.text("Cloud didn't answer"), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('KEEPS'), findsOneWidget);
        expect(find.text('38:04'), findsOneWidget);
        expect(find.text('7:12\u20137:50'), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Save again'), findsOneWidget);
        expect(find.text('Save'), findsNothing);
      },
    );
  }

  testWidgets('a local copy asks to discard, not to delete the cloud', (
    tester,
  ) async {
    final fixture = EditWorkoutFixture()..setUp();
    final controller = await _pump(
      tester,
      EditWorkoutRequest.delete(
        localClientId: 'local_1',
        dayKey: editWorkoutDayKey,
      ),
      fixture: fixture,
    );

    expect(find.text('Discard this copy?'), findsOneWidget);
    expect(
      find.text('Only on this phone.\nThis can\u2019t be undone.'),
      findsOneWidget,
    );
    expect(find.text('Discard'), findsOneWidget);
    expect(find.text('Delete this workout?'), findsNothing);
    expect(find.text('Delete'), findsNothing);

    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();

    expect(controller.deleted.value, isTrue);
    verify(() => fixture.recorder.discard('local_1')).called(1);
    verifyNever(() => fixture.activities.deleteActivity(any()));
  });

  testWidgets('a failed dismissal offers Retry and closes when it succeeds', (
    tester,
  ) async {
    final fixture = EditWorkoutFixture()..setUp();
    var calls = 0;
    when(() => fixture.activities.dismissSuggestion(any())).thenAnswer((
      _,
    ) async {
      calls++;
      if (calls == 1) throw _serverError;
    });
    final controller = await _pump(
      tester,
      suggestedRequest(),
      fixture: fixture,
      prepare: (controller) async => controller.dismissSuggestion(),
    );

    expect(controller.pageState, EditWorkoutPageState.saveFailed);
    expect(find.text("Couldn't dismiss"), findsOneWidget);
    expect(find.text("Cloud didn't answer"), findsOneWidget);
    expect(find.text('Retry'), findsNWidgets(2));
    expect(find.text('Save again'), findsNothing);
    expect(find.text('Not a workout'), findsOneWidget);

    await tester.tap(find.text('Retry').last);
    await tester.pumpAndSettle();

    expect(calls, 2);
    expect(controller.pageState, isNot(EditWorkoutPageState.saveFailed));
    expect(find.text("Couldn't dismiss"), findsNothing);
  });

  testWidgets(
    'dragging the start handle moves the kept range and shows the scrub',
    (tester) async {
      final controller = await _pump(tester, trimRequest());
      final bar = find.byType(EditWorkoutTrimBar);
      final topLeft = tester.getTopLeft(bar);

      final gesture = await tester.startGesture(topLeft + const Offset(28, 60));
      await gesture.moveBy(const Offset(34, 0));
      await tester.pump();

      expect(controller.pageState, EditWorkoutPageState.trimDragging);
      expect(
        controller.start.value,
        trimDraftStart.add(const Duration(minutes: 5)),
      );
      expect(find.text('At 7:17'), findsOneWidget);
      expect(find.text('7:17'), findsWidgets);

      // The readout and KEEPS keep following the handle.
      await gesture.moveBy(const Offset(34, 0));
      await tester.pump();
      expect(find.text('At 7:22'), findsOneWidget);
      expect(
        find.text(EditWorkoutCopy.rangeText(controller.start.value, controller.end.value)),
        findsOneWidget,
      );
      await gesture.moveBy(const Offset(-34, 0));
      await tester.pump();

      await gesture.up();
      await tester.pump();

      expect(controller.pageState, EditWorkoutPageState.trim);
      expect(find.text('At 7:17'), findsNothing);
      expect(find.text('7:17'), findsWidgets);
      expect(
        find.text('Drag the handles. Nothing recorded is deleted.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'a 4xx save shows the server message and no Retry; Save again succeeds',
    (tester) async {
      final fixture = _failingTrimFixture(_rejected);
      final controller = await _pump(
        tester,
        trimRequest(),
        fixture: fixture,
        prepare: (controller) async => controller.save(),
      );

      expect(controller.pageState, EditWorkoutPageState.saveFailed);
      expect(find.text("Couldn't save"), findsOneWidget);
      expect(find.text('End is too soon'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(find.text('Save again'), findsOneWidget);

      when(
        () => fixture.activities.updateActivityTimes(
          any(),
          start: any(named: 'start'),
          end: any(named: 'end'),
        ),
      ).thenAnswer((_) async {});

      await tester.tap(find.text('Save again'));
      await tester.pumpAndSettle();

      expect(controller.pageState, EditWorkoutPageState.saved);
      expect(find.text('Trimmed to 7:12'), findsOneWidget);
      await _letToastClose(tester);
    },
  );

  testWidgets('Retry after a lost save lands the trim', (tester) async {
    final fixture = _failingTrimFixture(_serverError);
    final controller = await _pump(
      tester,
      trimRequest(),
      fixture: fixture,
      prepare: (controller) async => controller.save(),
    );

    when(
      () => fixture.activities.updateActivityTimes(
        any(),
        start: any(named: 'start'),
        end: any(named: 'end'),
      ),
    ).thenAnswer((_) async {});

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(controller.pageState, EditWorkoutPageState.saved);
    expect(find.text('Trimmed to 7:12'), findsOneWidget);
    await _letToastClose(tester);
  });

  testWidgets(
    'Undo after a trim closes the route and patches the previous times',
    (tester) async {
      final fixture = EditWorkoutFixture()..setUp();
      final controller = Get.put(fixture.controller(trimRequest()));
      controller.setStart(trimDraggedStart);
      controller.setEnd(trimDraggedEnd);
      await controller.save();
      expect(controller.pageState, EditWorkoutPageState.saved);

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        GetMaterialApp(
          debugShowCheckedModeBanner: false,
          home: Builder(
            builder: (context) => Scaffold(
              body: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => Get.to<void>(
                  () => SizedBox.fromSize(
                    size: const Size(360, 760),
                    child: themed(
                      TdMode.light,
                      TdDayState.on,
                      const EditWorkoutView(),
                    ),
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(find.text('Trimmed to 7:15'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();

      expect(find.byType(EditWorkoutView), findsNothing);
      expect(find.text('open'), findsOneWidget);
      expect(controller.pageState, EditWorkoutPageState.trim);
      verify(
        () => fixture.activities.updateActivityTimes(
          editWorkoutId,
          start: trimDraggedStart,
          end: trimDraggedEnd,
        ),
      ).called(1);
      verify(
        () => fixture.activities.updateActivityTimes(
          editWorkoutId,
          start: trimDraftStart,
          end: trimDraftEnd,
        ),
      ).called(1);
    },
  );

  testWidgets('add sheet Sport and Day rows pick values for the POST', (
    tester,
  ) async {
    final fixture = EditWorkoutFixture()..setUp();
    final controller = await _pump(tester, addRequest(), fixture: fixture);

    await tester.tap(find.text('Sport'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Run').last);
    await tester.pumpAndSettle();
    expect(find.text('Run'), findsOneWidget);
    expect(controller.sportId.value, 'run');

    await tester.tap(find.text('Day'));
    await tester.pumpAndSettle();
    final dialog = tester.widget<DatePickerDialog>(
      find.byType(DatePickerDialog),
    );
    expect(dialog.firstDate, DateTime(2026, 11, 24));
    expect(dialog.lastDate, DateTime(2026, 11, 30));
    final dayContext = tester.element(find.text('Day'));
    controller.chooseDay('2026-11-25');
    Navigator.of(dayContext).pop();
    await tester.pumpAndSettle();
    expect(find.byType(DatePickerDialog), findsNothing);
    expect(find.text('Wed 25 Nov'), findsOneWidget);
    expect(controller.dayKey.value, '2026-11-25');

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(controller.pageState, EditWorkoutPageState.saved);
    verify(
      () => fixture.activities.createActivity(
        dayKey: '2026-11-25',
        start: addDraftStart.subtract(const Duration(days: 5)),
        end: addDraftEnd.subtract(const Duration(days: 5)),
        sportId: 'run',
      ),
    ).called(1);
    await _letToastClose(tester);
  });

  testWidgets('Cancel closes the trim sheet back to the page beneath', (
    tester,
  ) async {
    final fixture = EditWorkoutFixture()..setUp();
    Get.put(fixture.controller(trimRequest()));

    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => Scaffold(
            body: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => Get.to<void>(
                () => SizedBox.fromSize(
                  size: const Size(360, 760),
                  child: themed(
                    TdMode.light,
                    TdDayState.on,
                    const EditWorkoutView(),
                  ),
                ),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Trim workout'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Trim workout'), findsNothing);
    expect(find.text('open'), findsOneWidget);
  });

  /// The edit route over a page, as the app opens it.
  Future<void> openOverPage(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const GetMaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(body: Text('tabs')),
      ),
    );
    Get.to<void>(() => const Scaffold(body: Text('workout page')));
    await tester.pumpAndSettle();
    Get.to<void>(
      () => SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, const EditWorkoutView()),
      ),
      opaque: false,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('a slow Undo that fails says so and leaves the page beneath', (
    tester,
  ) async {
    final fixture = EditWorkoutFixture()..setUp();
    final controller = Get.put(fixture.controller(trimRequest()));
    controller.setStart(trimDraggedStart);
    await controller.save();
    final reply = Completer<void>();
    when(
      () => fixture.activities.updateActivityTimes(
        any(),
        start: any(named: 'start'),
        end: any(named: 'end'),
      ),
    ).thenAnswer((_) => reply.future);
    await openOverPage(tester);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(find.text('Undoing\u2026'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EditWorkoutView), findsOneWidget);

    reply.completeError(_serverError);
    await tester.pumpAndSettle();
    expect(find.text("Couldn't undo"), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('workout page'), findsOneWidget);
  });

  testWidgets('back during a delete does not close a second page', (
    tester,
  ) async {
    final fixture = EditWorkoutFixture()..setUp();
    fixture.pendingSave = Completer<void>();
    Get.put(fixture.controller(deleteRequest()));
    await openOverPage(tester);

    await tester.tap(find.text('Delete'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(EditWorkoutView), findsOneWidget);

    fixture.pendingSave!.complete();
    await tester.pumpAndSettle();
    expect(find.byType(EditWorkoutView), findsNothing);
    expect(find.text('workout page'), findsOneWidget);
  });

  testWidgets('the trim times stay whole at 320 px and twice the text size', (
    tester,
  ) async {
    final controller = await _pump(
      tester,
      trimRequest(),
      size: const Size(320, 760),
      textScale: 2,
    );
    bool whole(Finder text) {
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: text, matching: find.byType(RichText)),
      );
      return !paragraph.didExceedMaxLines &&
          paragraph.size.width >=
              paragraph.getMaxIntrinsicWidth(double.infinity);
    }

    final bar = find.byType(EditWorkoutTrimBar);
    Finder onBar(String time) =>
        find.descendant(of: bar, matching: find.text(time));

    expect(whole(find.text('42:18')), isTrue);
    expect(whole(find.text('38:04')), isTrue);
    for (final time in ['7:12', '7:50']) {
      expect(whole(onBar(time)), isTrue);
      expect(tester.getRect(onBar(time)).width, lessThanOrEqualTo(40));
      expect(
        tester.getRect(onBar(time)).bottom,
        lessThanOrEqualTo(tester.getRect(bar).top + 20),
      );
    }

    controller.beginDrag(EditWorkoutHandle.end);
    await tester.pump();
    expect(whole(onBar('7:50')), isTrue);
    expect(tester.getRect(onBar('7:50')).width, lessThanOrEqualTo(52));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a screen reader hears each trim handle and moves it by a minute', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final controller = await _pump(tester, trimRequest());
    final start = find.semantics.byLabel(EditWorkoutCopy.startHandle);
    final end = find.semantics.byLabel(EditWorkoutCopy.endHandle);
    String value(FinderBase<SemanticsNode> handle) =>
        handle.evaluate().single.value;

    expect(value(start), '7:12');
    expect(value(end), '7:50');

    tester.semantics.increase(start);
    await tester.pumpAndSettle();
    expect(value(start), '7:13');
    tester.semantics.decrease(start);
    await tester.pumpAndSettle();
    expect(value(start), '7:12');

    // The recording ends within 7:52, so the end stops there.
    for (var minute = 0; minute < 3; minute++) {
      tester.semantics.increase(end);
      await tester.pumpAndSettle();
    }
    expect(value(end), '7:52');
    expect(controller.end.value, controller.axisEnd.value);
    expect(
      controller.nudged(EditWorkoutHandle.end, const Duration(minutes: 1)),
      isNull,
    );

    controller.saving.value = true;
    await tester.pump();
    final data = start.evaluate().single.getSemanticsData();
    expect(data.hasAction(SemanticsAction.increase), isFalse);
    expect(data.hasAction(SemanticsAction.decrease), isFalse);
    controller.saving.value = false;
    semantics.dispose();
  });

  testWidgets('an add time label opens the time picker', (tester) async {
    final controller = await _pump(tester, addRequest());

    await tester.tap(
      find.descendant(
        of: find.byType(EditWorkoutTrimBar),
        matching: find.text(EditWorkoutCopy.clock(addDraftStart)),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TimePickerDialog), findsOneWidget);

    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(controller.start.value, addDraftStart);
  });
}
