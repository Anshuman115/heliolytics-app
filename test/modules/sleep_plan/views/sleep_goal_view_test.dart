// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/goals.dart';
import 'package:heliolytics/modules/sleep_plan/controllers/sleep_goal_controller.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_goal_view.dart';
import 'package:heliolytics/modules/sleep_plan/views/sleep_plan_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import 'sleep_goal_view_support.dart';
import 'sleep_plan_view_support.dart';

Future<void> _pump(
  WidgetTester tester,
  SleepGoalFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  fixture.put();
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const SleepGoalView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  // The plan page lays out with the OpenPencil fonts, so its toast and row fit.
  setUpAll(loadOpenPencilFonts);
  setUpAll(() {
    registerFallbackValue(
      const GoalTargets(
        steps: 1000,
        sleepMin: 300,
        activeHours: 1,
        workoutsPerWeek: 1,
        activeKcal: 100,
      ),
    );
    registerFallbackValue(<GoalKind, int>{});
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('the wheels show the goal over the need', (tester) async {
      await _pump(tester, SleepGoalFixture.wheels(), mode: mode);

      expect(find.text('SLEEP GOAL'), findsOneWidget);
      expect(find.text('8h 00m'), findsOneWidget);
      expect(find.text('+30m over need'), findsOneWidget);
      expect(find.text('Need 7h 30m'), findsOneWidget);
      expect(find.text('From your age'), findsOneWidget);
      expect(find.text('Goal ring and goal met use it.'), findsOneWidget);
      expect(find.text('7'), findsOneWidget);
      expect(find.text('8'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('55'), findsOneWidget);
      expect(find.text('00'), findsOneWidget);
      expect(find.text('05'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
    });

    testWidgets('a stop moves the wheel', (tester) async {
      await _pump(tester, SleepGoalFixture.wheels(), mode: mode);

      final controller = Get.find<SleepGoalController>();
      expect(controller.wheelMin, 480);
      expect(controller.limit, isNotNull);
      await tester.tap(find.text('05'));
      await tester.pumpAndSettle();

      expect(controller.wheelMin, 485);
      expect(find.text('8h 05m'), findsOneWidget);
      expect(find.text('+35m over need'), findsOneWidget);
    });

    testWidgets('the need view names the age the need came from', (
      tester,
    ) async {
      await _pump(tester, SleepGoalFixture.needFromAge(), mode: mode);

      expect(find.text('SLEEP NEED'), findsOneWidget);
      expect(find.text('7h 30m'), findsOneWidget);
      expect(find.text('From your age'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('Not set'), findsOneWidget);
      expect(find.text('Age'), findsOneWidget);
      expect(find.text('34 years \u00b7 7\u20139 h'), findsOneWidget);
      expect(find.text('Default'), findsOneWidget);
      expect(find.text('Until you add age'), findsOneWidget);
      expect(find.text('Set need in Profile to override.'), findsOneWidget);
      expect(find.text('Use 7h 30m as goal'), findsOneWidget);
      expect(find.text('Pick my own'), findsOneWidget);
    });

    testWidgets('using the need as the goal returns to the wheels', (
      tester,
    ) async {
      await _pump(tester, SleepGoalFixture.needFromAge(), mode: mode);

      await tester.tap(find.text('Use 7h 30m as goal'));
      await tester.pumpAndSettle();

      expect(find.text('SLEEP GOAL'), findsOneWidget);
      expect(find.text('7h 30m'), findsOneWidget);
      expect(find.text('+30m over need'), findsNothing);
    });

    testWidgets('a failed save shows the banner and Retry', (tester) async {
      await _pump(tester, SleepGoalFixture.failed(), mode: mode);

      expect(find.text("Couldn't save goal"), findsOneWidget);
      expect(find.text('No cloud. Try again.'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Goal ring and goal met use it.'), findsNothing);
    });

    testWidgets('the saved copy shows the banner and disables Save', (
      tester,
    ) async {
      final fixture = SleepGoalFixture.offline();
      await _pump(tester, fixture, mode: mode);

      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Showing saved copy'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('SLEEP GOAL'), findsOneWidget);
      expect(find.text('8h 00m'), findsOneWidget);
      final save = tester.widget<TdButton>(
        find.widgetWithText(TdButton, 'Save'),
      );
      expect(save.dimmed, isTrue);
      expect(save.onPressed, isNull);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      verifyNever(() => fixture.goalsService.update(any()));

      fixture.connectivity.markNetworkReply();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(find.text("You're offline"), findsNothing);
      expect(
        tester.widget<TdButton>(find.widgetWithText(TdButton, 'Save')).dimmed,
        isFalse,
      );
    });

    testWidgets('a failed read shows only the card and Try again', (
      tester,
    ) async {
      final fixture = SleepGoalFixture.loadFailed();
      await _pump(tester, fixture, mode: mode);

      expect(find.text('SLEEP GOAL'), findsOneWidget);
      expect(find.text('Not loaded'), findsOneWidget);
      expect(find.text('Sleep goal didn\u2019t load.'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Save'), findsNothing);
      expect(find.text('Cancel'), findsNothing);
      expect(find.text('Need 7h 30m'), findsNothing);

      when(
        () => fixture.goalsService.fetch(),
      ).thenAnswer((_) async => goalFixture());
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();

      expect(find.text('Not loaded'), findsNothing);
      expect(find.text('8h 00m'), findsOneWidget);
    });
  }

  testWidgets('the plan page names the goal and reports it', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    SleepPlanFixture.goalSaved().put();
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.fromSize(
          size: const Size(360, 760),
          child: themed(TdMode.light, TdDayState.on, const SleepPlanView()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('8h 00m'), findsOneWidget);
    expect(find.text('goal'), findsOneWidget);
    expect(find.text('Sleep goal saved \u00b7 8h 00m'), findsOneWidget);
  });

  testWidgets('Save sends the draft and pops with it', (tester) async {
    final fixture = SleepGoalFixture.wheels();
    final controller = fixture.put();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const Text('start'),
        getPages: [
          GetPage<void>(name: '/goal', page: () => const SleepGoalView()),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final result = Get.toNamed<int>('/goal');
    await tester.pumpAndSettle();
    expect(find.text('8h 00m'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(await result, 480);
    verify(() => fixture.goalsService.update(any())).called(1);
    expect(controller.state, SleepGoalState.saved);
  });

  testWidgets('Save blocks Cancel and system Back until it lands', (
    tester,
  ) async {
    final fixture = SleepGoalFixture.wheels();
    final controller = fixture.put();
    final pending = Completer<GoalTargets>();
    when(
      () => fixture.goalsService.update(any()),
    ).thenAnswer((_) => pending.future);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const Text('start'),
        getPages: [
          GetPage<void>(name: '/goal', page: () => const SleepGoalView()),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final result = Get.toNamed<int>('/goal');
    await tester.pumpAndSettle();
    expect(find.text('8h 00m'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(controller.state, SleepGoalState.saving);
    expect(find.byType(SleepGoalView), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pump();
    expect(find.byType(SleepGoalView), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byType(SleepGoalView), findsOneWidget);

    pending.complete(goalTargets());
    await tester.pumpAndSettle();

    expect(find.byType(SleepGoalView), findsNothing);
    expect(await result, 480);
  });

  testWidgets('the leaving sheet keeps its buttons waiting', (tester) async {
    final fixture = SleepGoalFixture.wheels()..put();
    final pending = Completer<GoalTargets>();
    when(
      () => fixture.goalsService.update(any()),
    ).thenAnswer((_) => pending.future);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const Text('start'),
        getPages: [
          GetPage<void>(
            name: '/goal',
            page: () => const SleepGoalView(),
            transitionDuration: const Duration(milliseconds: 180),
          ),
        ],
      ),
    );
    unawaited(Get.toNamed<int>('/goal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pump();
    pending.complete(goalTargets());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));

    for (final label in ['Cancel', 'Save']) {
      final button = find.widgetWithText(TdButton, label);
      expect(tester.widget<TdButton>(button).disabled, isTrue, reason: label);
    }
    await tester.pumpAndSettle();
    expect(find.byType(SleepGoalView), findsNothing);
  });
}
