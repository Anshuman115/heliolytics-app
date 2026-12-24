// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/vo2_max_day.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/vo2_max_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/vo2_max_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  Vo2MaxFixture fixture, {
  TdMode mode = TdMode.light,
  double textScale = 1,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const Vo2MaxView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

const _withheld = [
  (
    Vo2MaxWithheldReason.needsBirthDate,
    'Add your birth date to get an estimate from your profile.',
    'Add birth date',
    Routes.profileEdit,
  ),
  (
    Vo2MaxWithheldReason.ageOutOfRange,
    'The estimate from your profile is for ages 20 to 79.',
    null,
    null,
  ),
  (
    Vo2MaxWithheldReason.needsSex,
    'Add your sex to get an estimate from your profile.',
    'Add sex',
    Routes.profileEdit,
  ),
  (
    Vo2MaxWithheldReason.needsBody,
    'Add your height and weight to get an estimate from your profile.',
    'Open profile',
    Routes.profileEdit,
  ),
  (
    Vo2MaxWithheldReason.confirmBody,
    'Check your height and weight, then save. Save even if nothing changed.',
    'Confirm',
    Routes.profileEdit,
  ),
  (
    Vo2MaxWithheldReason.needsActivity,
    'Say how active you usually are to get an estimate from your profile.',
    'Answer',
    Routes.profileExtras,
  ),
  (
    Vo2MaxWithheldReason.confirmActivity,
    'Check how active you usually are, then save. '
        'Save even if nothing changed.',
    'Confirm',
    Routes.confirmActivity,
  ),
  (
    Vo2MaxWithheldReason.notApplicable,
    'No estimate from your profile while pregnant or on beta-blockers.',
    null,
    null,
  ),
  (
    Vo2MaxWithheldReason.preparing,
    'Working through your past days. This takes a few minutes.',
    'Retry',
    null,
  ),
  (
    Vo2MaxWithheldReason.unknown,
    'No estimate from your profile right now.',
    null,
    null,
  ),
  (
    Vo2MaxWithheldReason.notEnoughNights,
    'Needs resting heart rate from 5 nights. 3 so far.',
    null,
    null,
  ),
];

const _actions = [
  'Add birth date',
  'Add sex',
  'Open profile',
  'Confirm',
  'Answer',
  'Retry',
];

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    for (final textScale in const [1.0, 2.0]) {
      final name = '${mode.name} ${textScale}x';

      testWidgets('$name: a workout value names its workout and day, with the '
          'profile estimate apart', (tester) async {
        await _pump(
          tester,
          Vo2MaxFixture.value(),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text('VO2 MAX \u00b7 WORKOUT'), findsOneWidget);
        expect(find.text('46'), findsOneWidget);
        expect(find.text('From your Run on Mon 30 Nov.'), findsOneWidget);
        expect(find.text('You 46'), findsOneWidget);
        expect(find.text('41\u201351 ml/kg/min'), findsOneWidget);
        expect(find.text('Estimate as of Mon 30 Nov'), findsOneWidget);
        expect(find.text('20\u201335'), findsOneWidget);
        expect(find.text(Vo2MaxCopy.chartCaption), findsOneWidget);
        expect(find.text('4 workouts'), findsOneWidget);
        expect(find.text(Vo2MaxCopy.dotsCaption), findsOneWidget);
      });

      testWidgets("$name: the strap's last value says when it arrived", (
        tester,
      ) async {
        await _pump(
          tester,
          Vo2MaxFixture.from(Vo2MaxOrigin.strapLastValid),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text("VO2 MAX \u00b7 STRAP'S LAST"), findsOneWidget);
        expect(find.text('45'), findsOneWidget);
        expect(
          find.text(
            "Strap's last value, received Fri 20 Nov. Not a new measurement.",
          ),
          findsOneWidget,
        );
        expect(find.textContaining('today'), findsNothing);
        expect(find.text('41\u201351 ml/kg/min'), findsOneWidget);
        expect(find.text(Vo2MaxCopy.chartCaption), findsNothing);
        expect(find.text(Vo2MaxCopy.dotsCaption), findsNothing);
      });

      testWidgets('$name: a profile headline is the range, never the middle', (
        tester,
      ) async {
        await _pump(
          tester,
          Vo2MaxFixture.from(Vo2MaxOrigin.profile),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text('VO2 MAX \u00b7 ESTIMATE'), findsOneWidget);
        expect(find.text('41\u201351'), findsOneWidget);
        expect(find.text('46'), findsNothing);
        expect(find.text('You 46'), findsNothing);
        expect(
          find.text(
            'Estimate from your profile as of Mon 30 Nov. Not measured.',
          ),
          findsOneWidget,
        );
        expect(find.text('41\u201351 ml/kg/min'), findsNothing);
        expect(find.text('20\u201335'), findsOneWidget);
        expect(find.text('58 bpm'), findsOneWidget);
      });

      testWidgets('$name: no number at all draws none', (tester) async {
        await _pump(
          tester,
          Vo2MaxFixture.from(null),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text(Vo2MaxCopy.noEstimateChip), findsOneWidget);
        expect(find.textContaining('From your'), findsNothing);
        expect(find.textContaining('You '), findsNothing);
      });

      for (final (reason, message, action, _) in _withheld) {
        testWidgets('$name: ${reason.name} says why', (tester) async {
          await _pump(
            tester,
            reason == Vo2MaxWithheldReason.preparing
                ? Vo2MaxFixture.withheld(reason)
                : Vo2MaxFixture.withheld(reason, have: 3, need: 5),
            mode: mode,
            textScale: textScale,
          );

          expect(find.text(message), findsOneWidget);
          for (final label in _actions) {
            expect(
              find.text(label),
              label == action ? findsOneWidget : findsNothing,
              reason: label,
            );
          }
        });
      }

      testWidgets('$name: the workouts row opens the sources sheet', (
        tester,
      ) async {
        await _pump(
          tester,
          Vo2MaxFixture.value(),
          mode: mode,
          textScale: textScale,
        );

        await tester.ensureVisible(find.text(Vo2MaxCopy.chartCaption));
        await tester.pumpAndSettle();
        await tester.tap(find.text(Vo2MaxCopy.chartCaption));
        await tester.pumpAndSettle();

        expect(find.text(Vo2MaxCopy.sourcesTitle), findsOneWidget);
        expect(find.text('Run \u00b7 30 Nov'), findsOneWidget);
        expect(find.text(Vo2MaxCopy.workedOutByStrap), findsOneWidget);

        await tester.tap(find.text(Vo2MaxCopy.gotIt));
        await tester.pumpAndSettle();

        expect(find.text(Vo2MaxCopy.sourcesTitle), findsNothing);
      });

      testWidgets('$name: a failed read draws the banner and a retry', (
        tester,
      ) async {
        await _pump(
          tester,
          Vo2MaxFixture.failed(),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text(Vo2MaxCopy.unavailable), findsOneWidget);
        expect(find.text(Vo2MaxCopy.nothingToShow), findsOneWidget);
        expect(find.text(HealthMetricsCopy.retry), findsOneWidget);
      });

      testWidgets('$name: offline draws the saved copy', (tester) async {
        await _pump(
          tester,
          Vo2MaxFixture.offline(),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text(HealthMetricsCopy.offlineTitle), findsOneWidget);
        expect(find.text('46'), findsOneWidget);
        expect(find.text('From your Run on Mon 30 Nov.'), findsOneWidget);
        expect(find.text(HealthMetricsCopy.lastSeen('09:40')), findsOneWidget);
      });

      testWidgets('$name: loading draws the skeletons', (tester) async {
        await _pump(
          tester,
          Vo2MaxFixture.loading(),
          mode: mode,
          textScale: textScale,
        );

        expect(find.text(HealthMetricsCopy.statusSyncing), findsOneWidget);
        expect(find.textContaining('VO2 MAX'), findsNothing);
      });
    }
  }

  testWidgets('Retry while preparing reads again', (tester) async {
    final fixture = Vo2MaxFixture.withheld(Vo2MaxWithheldReason.preparing);
    await _pump(tester, fixture);
    clearInteractions(fixture.health);

    await tester.ensureVisible(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    verify(() => fixture.health.fetchVo2Max(any())).called(1);
    expect(find.text(Vo2MaxCopy.preparingChip), findsOneWidget);
  });

  testWidgets('ten workouts fit the sheet and scroll', (tester) async {
    await _pump(tester, Vo2MaxFixture.manySources());

    await tester.tap(find.text(Vo2MaxCopy.chartCaption));
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('Brisk walk \u00b7 3 Nov'),
      find.byType(ListView).last,
      const Offset(0, -80),
    );

    expect(find.text('Brisk walk \u00b7 3 Nov'), findsOneWidget);
  });

  for (final (reason, _, action, route) in _withheld) {
    if (action == null || route == null) continue;
    testWidgets('${reason.name} opens its form and reads again', (tester) async {
      final fixture = Vo2MaxFixture.withheld(reason);
      fixture.put();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        GetMaterialApp(
          theme: tdTheme(TdMode.light, TdDayState.on),
          home: const Vo2MaxView(),
          getPages: [
            for (final name in const [
              Routes.profileEdit,
              Routes.profileExtras,
            ])
              GetPage<void>(name: name, page: () => const Text('form')),
          ],
        ),
      );
      await tester.pumpAndSettle();
      clearInteractions(fixture.health);

      await tester.ensureVisible(find.text(action));
      await tester.pumpAndSettle();
      await tester.tap(find.text(action));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, route);
      Get.back<void>();
      await tester.pumpAndSettle();

      verify(() => fixture.health.fetchVo2Max(any())).called(1);
    });
  }
}
