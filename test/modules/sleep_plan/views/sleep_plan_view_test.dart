// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/sleep_plan_controller.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_plan_copy.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_plan_sheets.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_plan_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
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

  testWidgets('the leaving wake sheet keeps Saving', (tester) async {
    final fixture = SleepPlanFixture.set();
    final gate = Completer<SleepPlan>();
    when(() => fixture.sleep.savePlan(any())).thenAnswer((_) => gate.future);
    final controller = await _pump(tester, fixture);
    controller.openEditWake();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final sheet = find.byType(SleepPlanWakeSheet);
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.text(text));

    await tester.tap(inSheet(SleepPlanCopy.save));
    await tester.pump();
    gate.complete(planFixture());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(controller.editWakeOpen.value, isFalse);
    expect(inSheet(SleepPlanCopy.saving), findsOneWidget);

    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
  });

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

  testWidgets('the wake sheet redraws as the wheel and the target change', (
    tester,
  ) async {
    final fixture = SleepPlanFixture.set();
    final controller = await _pump(tester, fixture);
    await tester.tap(find.text(SleepPlanCopy.wake));
    await tester.pumpAndSettle();
    final sheet = find.byType(SleepPlanWakeSheet);
    Finder inSheet(String text) =>
        find.descendant(of: sheet, matching: find.text(text));
    expect(inSheet('06'), findsOneWidget);
    expect(inSheet('${SleepPlanCopy.lightsOut} 23:00'), findsOneWidget);

    await tester.tap(inSheet('07'));
    await tester.pumpAndSettle();

    expect(controller.draftWake.value, '07:30');
    expect(inSheet('09'), findsOneWidget);
    expect(inSheet('04'), findsNothing);
    expect(inSheet('10'), findsNothing);
    expect(inSheet('${SleepPlanCopy.lightsOut} 00:00'), findsOneWidget);

    await tester.tap(inSheet(SleepPlanCopy.weekend));
    await tester.pumpAndSettle();

    expect(controller.draftWake.value, '08:00');
    // 10 is now both an hour and a minute on the wheels.
    expect(inSheet('10'), findsNWidgets(2));
    expect(inSheet('${SleepPlanCopy.lightsOut} 00:30'), findsOneWidget);
  });

  testWidgets('the need sheet redraws as the need steps', (tester) async {
    final controller = await _pump(tester, SleepPlanFixture.set());
    controller.openEditNeed();
    await tester.pumpAndSettle();
    Finder inSheet(int minutes) => find.descendant(
      of: find.byType(SleepPlanNeedSheet),
      matching: find.text(SleepPlanCopy.hoursMinutes(minutes)),
    );
    expect(inSheet(450), findsOneWidget);
    expect(inSheet(480), findsNothing);

    controller.selectNeed(480);
    await tester.pumpAndSettle();

    expect(inSheet(480), findsOneWidget);
    expect(inSheet(450), findsNothing);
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
    (
      status: 422,
      code: 'invalid_sleep_plan',
      message: 'the sleep plan is not valid',
    ),
    (
      status: 400,
      code: 'invalid_body',
      message: 'the request body is not valid',
    ),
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

  testWidgets('offline need and wake rows are not drawn as buttons', (
    tester,
  ) async {
    await _pump(tester, SleepPlanFixture.offline());

    // Only Wind down and Wake buzz still lead somewhere.
    expect(find.byIcon(TdIcons.chevronRight), findsNWidgets(2));
  });

  testWidgets('Use age default over a saved need says it is from age', (
    tester,
  ) async {
    final fixture = SleepPlanFixture.set();
    final controller = await _pump(tester, fixture);
    when(() => fixture.profile.fetchProfile()).thenAnswer(
      (_) async => profileFixture(sleepNeedMin: 510, sleepNeedSource: 'user'),
    );
    await controller.load();
    controller.openEditNeed();
    await tester.pumpAndSettle();

    await tester.tap(find.text(SleepPlanCopy.useAgeDefault));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(SleepPlanNeedSheet),
        matching: find.text(SleepPlanCopy.fromYourAgeChip),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a screen reader hears each plan value with its name', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    // Offline rows are no buttons, so only the merge joins their words.
    final controller = await _pump(tester, SleepPlanFixture.offline());

    final weekday = controller.plan.value!.wakeWeekday;
    expect(
      find.bySemanticsLabel('${SleepPlanCopy.weekdays}\n$weekday'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('${SleepPlanCopy.wake}\n${controller.tonightWake}'),
      findsOneWidget,
    );
    handle.dispose();
  });
}
