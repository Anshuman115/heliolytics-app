// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/habit_age_week.dart';
import 'package:heliolytics/modules/health_metrics/controllers/habit_age_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/habit_age_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/habit_age_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<HabitAgeController> _pump(
  WidgetTester tester,
  HabitAgeFixture fixture, {
  TdMode mode = TdMode.light,
  double textScale = 1,
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themeWithoutMaterial(mode, TdDayState.on, const HabitAgeView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

const _withheld = [
  (
    HabitAgeWithheldReason.needsBirthDate,
    'Add your birth date to get your Habit Age.',
    'Needs a profile',
    'Add birth date',
  ),
  (
    HabitAgeWithheldReason.ageOutOfRange,
    'Habit Age is for ages 20 to 79.',
    'No estimate',
    null,
  ),
  (
    HabitAgeWithheldReason.needsSex,
    'Add your sex to get your Habit Age.',
    'Needs a profile',
    'Add sex',
  ),
  (
    HabitAgeWithheldReason.notApplicable,
    'No Habit Age while pregnant or on beta-blockers.',
    'No estimate',
    null,
  ),
  (
    HabitAgeWithheldReason.preparing,
    'Working through your past days, 18 of 30. This takes a few minutes.',
    'Almost ready',
    'Retry',
  ),
  (
    HabitAgeWithheldReason.unknown,
    'No Habit Age right now.',
    'No estimate',
    null,
  ),
  (
    HabitAgeWithheldReason.building,
    'Still learning your habits. Needs 30 days of data, 18 so far.',
    'Your age for now',
    null,
  ),
  (
    HabitAgeWithheldReason.notEnoughRestingHr,
    'Needs resting heart rate from 30 nights. 18 so far.',
    'Not enough data',
    null,
  ),
  (
    HabitAgeWithheldReason.notEnoughSteps,
    'Needs steps from 30 days. 18 so far.',
    'Not enough data',
    null,
  ),
  (
    HabitAgeWithheldReason.notEnoughRegularity,
    'Needs 30 weeks of sleep timing. 18 so far.',
    'Not enough data',
    null,
  ),
  (
    HabitAgeWithheldReason.notEnoughSleep,
    'Needs 30 nights of sleep. 18 so far.',
    'Not enough data',
    null,
  ),
];

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    for (final textScale in const [1.0, 2.0]) {
      final name = '${mode.name} ${textScale}x';

      testWidgets('$name: the estimate draws its Sunday, range and habits', (
        tester,
      ) async {
        await _pump(
          tester,
          HabitAgeFixture.estimate(),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text('Sun 29 Nov'), findsOneWidget);
        expect(find.text('31'), findsOneWidget);
        expect(find.text('Likely 27\u201335'), findsOneWidget);
        expect(find.text(HabitAgeCopy.earlyChip), findsNothing);
        expect(find.text('1 year younger than last week'), findsOneWidget);
        expect(find.text('You, 34'), findsOneWidget);
        expect(find.text(HabitAgeCopy.estimateLine), findsOneWidget);
        expect(find.text('Slower \u00b7 0.5x'), findsOneWidget);
        expect(find.text('182 days'), findsOneWidget);
        expect(find.text('11,240 a day'), findsOneWidget);
        expect(find.text('Typical 7,803 a day'), findsOneWidget);
        expect(find.text('\u22121.2 y'), findsOneWidget);
        expect(find.text('+0.3 y'), findsOneWidget);
        expect(find.text(HabitAgeCopy.habitNoChange), findsOneWidget);
        expect(find.text(HabitAgeCopy.habitNoData), findsOneWidget);
        expect(
          find.text('Needs 3 workouts with a strap VO2 value. 1 so far.'),
          findsOneWidget,
        );
        expect(find.text(HabitAgeCopy.capped), findsNothing);
        expect(find.text('Next update Sun 6 Dec'), findsOneWidget);
      });

      testWidgets('$name: an early, capped estimate with no pace says so', (
        tester,
      ) async {
        await _pump(
          tester,
          HabitAgeFixture.estimate(
            week: healthHabitAge(
              early: true,
              capped: true,
              pace: null,
              changeFromLastWeek: 0,
            ),
          ),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text(HabitAgeCopy.earlyChip), findsOneWidget);
        expect(find.text(HabitAgeCopy.capped), findsOneWidget);
        expect(find.text('Same as last week'), findsOneWidget);
        expect(find.text(HabitAgeCopy.paceCaption), findsNothing);
      });

      for (final (reason, message, chip, action) in _withheld) {
        testWidgets('$name: ${reason.name} says why', (tester) async {
          await _pump(
            tester,
            HabitAgeFixture.withheld(reason, have: 18, need: 30),
            mode: mode,
            textScale: textScale,
          );

          expect(find.text(message), findsOneWidget);
          expect(find.text(chip), findsOneWidget);
          for (final label in const ['Add birth date', 'Add sex', 'Retry']) {
            expect(
              find.text(label),
              label == action ? findsOneWidget : findsNothing,
              reason: label,
            );
          }
          expect(
            find.text(
              reason == HabitAgeWithheldReason.building
                  ? 'First estimate from Sun 6 Dec'
                  : 'Next update Sun 6 Dec',
            ),
            reason == HabitAgeWithheldReason.preparing
                ? findsNothing
                : findsOneWidget,
          );
          expect(find.text('31'), findsNothing);
          expect(find.text(HabitAgeCopy.habitsCaption), findsNothing);
        });
      }

      testWidgets('$name: the info sheet opens and closes', (tester) async {
        await _pump(
          tester,
          HabitAgeFixture.estimate(),
          mode: mode,
          textScale: textScale,
        );

        await tester.tap(find.byIcon(TdIcons.info));
        await tester.pumpAndSettle();

        expect(find.text(HabitAgeCopy.whatItIsBody), findsOneWidget);
        expect(find.text(HabitAgeCopy.howItWorksBody), findsOneWidget);
        expect(
          DefaultTextStyle.of(
            tester.element(find.text(HabitAgeCopy.whatItIs)),
          ).style.decoration,
          anyOf(isNull, TextDecoration.none),
        );

        await tester.ensureVisible(find.text(HabitAgeCopy.gotIt));
        await tester.pumpAndSettle();
        await tester.tap(find.text(HabitAgeCopy.gotIt));
        await tester.pumpAndSettle();

        expect(find.text(HabitAgeCopy.whatItIs), findsNothing);
      });

      testWidgets('$name: a failed read shows the notice and a retry', (
        tester,
      ) async {
        await _pump(
          tester,
          HabitAgeFixture.failed(),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text(HabitAgeCopy.failedTitle), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text(HabitAgeCopy.nothingToShow), findsOneWidget);
      });

      testWidgets('$name: the saved copy keeps the estimate', (tester) async {
        await _pump(
          tester,
          HabitAgeFixture.offline(),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text('Saved copy \u00b7 09:02'), findsOneWidget);
        expect(find.text('31'), findsOneWidget);
        expect(find.text(HabitAgeCopy.savedCopyNote), findsOneWidget);
      });

      testWidgets('$name: a pending read draws the skeletons', (tester) async {
        await _pump(
          tester,
          HabitAgeFixture.loading(),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text(HabitAgeCopy.caption), findsNothing);
        expect(find.byType(CustomPaint), findsWidgets);
      });
    }
  }

  testWidgets('Retry while preparing reads again', (tester) async {
    final fixture = HabitAgeFixture.withheld(HabitAgeWithheldReason.preparing);
    await _pump(tester, fixture);
    clearInteractions(fixture.health);

    await tester.ensureVisible(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    verify(() => fixture.health.fetchHabitAge(any())).called(1);
  });

  testWidgets('Android back closes the info sheet first', (tester) async {
    final controller = await _pump(tester, HabitAgeFixture.estimate());
    controller.openInfo();
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(controller.infoOpen.value, isFalse);
  });

  testWidgets('coming back from the profile reads the week again', (
    tester,
  ) async {
    final fixture = HabitAgeFixture.withheld(
      HabitAgeWithheldReason.needsBirthDate,
    );
    fixture.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const HabitAgeView(),
        getPages: [
          GetPage<void>(
            name: Routes.profileEdit,
            page: () => const Text('profile'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    clearInteractions(fixture.health);

    await tester.tap(find.text('Add birth date'));
    await tester.pumpAndSettle();
    expect(find.text('profile'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();

    verify(() => fixture.health.fetchHabitAge(any())).called(1);
  });
}
