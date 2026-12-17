// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/sleep_plan_controller.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/sleep_plan_copy.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/sleep_plan_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../sleep_plan_test_support.dart';
import 'sleep_plan_view_support.dart';

Future<SleepPlanController> _pump(
  WidgetTester tester,
  SleepPlanFixture fixture,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  final controller = fixture.put();
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, const SleepPlanView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  setUpAll(() {
    registerFallbackValue(
      const SleepPlanUpdate(
        wakeWeekday: '06:30',
        wakeWeekend: '08:00',
        daysMask: '1111100',
      ),
    );
  });
  tearDown(resetGetx);

  testWidgets('tapping a night chip turns that night off and saves the plan', (
    tester,
  ) async {
    final fixture = SleepPlanFixture.set();
    final sent = <SleepPlanUpdate>[];
    when(() => fixture.sleep.savePlan(any())).thenAnswer((invocation) async {
      final update = invocation.positionalArguments.first as SleepPlanUpdate;
      sent.add(update);
      return planFixture(
        wakeWeekday: update.wakeWeekday,
        wakeWeekend: update.wakeWeekend,
        daysMask: update.daysMask,
      );
    });
    final controller = await _pump(tester, fixture);
    expect(controller.planDays.first, isTrue);

    final monday = find.text('M');
    await tester.ensureVisible(monday);
    await tester.pumpAndSettle();
    await tester.tap(monday);
    await tester.pumpAndSettle();

    expect(sent, hasLength(1));
    expect(sent.single.wakeWeekday, '06:30');
    expect(sent.single.wakeWeekend, '08:00');
    expect(sent.single.daysMask, '0111100');
    expect(controller.planDays.first, isFalse);
  });

  testWidgets('a failed plan save shows the banner, the pill and Retry', (
    tester,
  ) async {
    final fixture = SleepPlanFixture.set();
    final sent = <SleepPlanUpdate>[];
    var attempts = 0;
    when(() => fixture.sleep.savePlan(any())).thenAnswer((invocation) async {
      attempts++;
      final update = invocation.positionalArguments.first as SleepPlanUpdate;
      sent.add(update);
      if (attempts == 1) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: SleepService.planPath,
        );
      }
      return planFixture(
        wakeWeekday: update.wakeWeekday,
        wakeWeekend: update.wakeWeekend,
        daysMask: update.daysMask,
      );
    });
    final planController = await _pump(tester, fixture);

    await tester.tap(find.text(SleepPlanCopy.wake));
    await tester.pumpAndSettle();
    planController.setDraftWake('07:15');
    await tester.pump();
    await tester.tap(find.text(SleepPlanCopy.save));
    await tester.pumpAndSettle();

    expect(planController.saveFailed.value, isTrue);
    expect(find.text(SleepPlanCopy.saveFailedTitle), findsOneWidget);
    expect(find.text(SleepPlanCopy.saveFailedSub), findsOneWidget);
    expect(find.text(SleepPlanCopy.retry), findsOneWidget);
    expect(find.text(SleepPlanCopy.notSavedPill), findsOneWidget);
    expect(find.text(SleepPlanCopy.lightsOut), findsNothing);

    await tester.tap(find.text(SleepPlanCopy.retry));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(sent[0].wakeWeekday, '07:15');
    expect(sent[1].wakeWeekday, '07:15');
    expect(planController.saveFailed.value, isFalse);
    expect(find.text(SleepPlanCopy.saveFailedTitle), findsNothing);
    expect(find.text(SleepPlanCopy.notSavedPill), findsNothing);
  });

  for (final failure in const [
    (status: 422, code: 'invalid_sleep_plan', message: 'the sleep plan is not valid'),
    (status: 400, code: 'invalid_body', message: 'the request body is not valid'),
  ]) {
    testWidgets(
      'a ${failure.status} ${failure.code} save shows the server message',
      (tester) async {
        final fixture = SleepPlanFixture.set();
        when(() => fixture.sleep.savePlan(any())).thenThrow(
          ApiException(
            type: ApiFailureType.clientError,
            path: SleepService.planPath,
            statusCode: failure.status,
            code: failure.code,
            message: failure.message,
          ),
        );
        final planController = await _pump(tester, fixture);

        await tester.tap(find.text(SleepPlanCopy.wake));
        await tester.pumpAndSettle();
        planController.setDraftWake('07:15');
        await tester.pump();
        await tester.tap(find.text(SleepPlanCopy.save));
        await tester.pumpAndSettle();

        expect(planController.saveFailed.value, isTrue);
        expect(find.text(SleepPlanCopy.saveFailedTitle), findsOneWidget);
        expect(find.text(failure.message), findsOneWidget);
        expect(find.text(SleepPlanCopy.saveFailedSub), findsNothing);
        expect(find.text(SleepPlanCopy.retry), findsOneWidget);
      },
    );
  }

  testWidgets('a server 5xx save keeps the generic banner line', (
    tester,
  ) async {
    final fixture = SleepPlanFixture.set();
    when(() => fixture.sleep.savePlan(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.serverError,
        path: SleepService.planPath,
        statusCode: 500,
        code: 'internal',
        message: 'internal error',
      ),
    );
    final planController = await _pump(tester, fixture);

    await tester.tap(find.text(SleepPlanCopy.wake));
    await tester.pumpAndSettle();
    planController.setDraftWake('07:15');
    await tester.pump();
    await tester.tap(find.text(SleepPlanCopy.save));
    await tester.pumpAndSettle();

    expect(planController.saveFailed.value, isTrue);
    expect(find.text(SleepPlanCopy.saveFailedSub), findsOneWidget);
    expect(find.text('internal error'), findsNothing);
  });
}
