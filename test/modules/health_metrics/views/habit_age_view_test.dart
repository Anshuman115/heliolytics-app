// ignore_for_file: deprecated_member_use

import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/health_metrics/controllers/habit_age_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/habit_age_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/habit_age_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<HabitAgeController> _pump(
  WidgetTester tester,
  HabitAgeFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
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

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: the estimate draws the age and its habits', (
      tester,
    ) async {
      await _pump(tester, HabitAgeFixture.estimate(), mode: mode);

      expect(find.text(HabitAgeCopy.caption), findsOneWidget);
      expect(find.text('31'), findsOneWidget);
      expect(find.text(HabitAgeCopy.unit), findsOneWidget);
      expect(find.text('Likely 30\u201333'), findsOneWidget);
      expect(find.text('Updated Sun'), findsOneWidget);
      expect(find.text('You, 34'), findsOneWidget);
      expect(find.text(HabitAgeCopy.paceCaption), findsOneWidget);
      expect(find.text('Slower \u00b7 0.8x'), findsOneWidget);
      expect(find.text('A little slower lately.'), findsOneWidget);
      expect(find.text('Next update Sunday'), findsOneWidget);
      expect(find.text('an estimate, not a verdict'), findsOneWidget);
      expect(find.text(HabitAgeCopy.habitsCaption), findsOneWidget);
      expect(find.text('6 months'), findsOneWidget);
      expect(find.text('Strength'), findsOneWidget);
      expect(find.text('VO2 max'), findsOneWidget);
      expect(find.text('Time asleep'), findsOneWidget);
      expect(find.text('\u22121.0 y'), findsOneWidget);
      expect(find.text(HabitAgeCopy.habitNoChange), findsWidgets);
    });

    testWidgets('${mode.name}: the info button opens and closes the sheet', (
      tester,
    ) async {
      await _pump(tester, HabitAgeFixture.estimate(), mode: mode);

      await tester.tap(find.byIcon(TdIcons.info));
      await tester.pumpAndSettle();

      expect(find.text(HabitAgeCopy.whatItIs), findsOneWidget);
      expect(
        DefaultTextStyle.of(
          tester.element(find.text(HabitAgeCopy.whatItIs)),
        ).style.decoration,
        anyOf(isNull, TextDecoration.none),
      );
      expect(find.text(HabitAgeCopy.whatItIsBody), findsOneWidget);
      expect(find.text(HabitAgeCopy.howItWorks), findsOneWidget);
      expect(find.text(HabitAgeCopy.howItWorksBody), findsOneWidget);
      expect(find.text(HabitAgeCopy.notMedical), findsOneWidget);
      expect(find.text(HabitAgeCopy.younger), findsOneWidget);
      expect(find.text(HabitAgeCopy.yourAge), findsOneWidget);
      expect(find.text(HabitAgeCopy.older), findsOneWidget);

      await tester.tap(find.text(HabitAgeCopy.gotIt));
      await tester.pumpAndSettle();

      expect(find.text(HabitAgeCopy.whatItIs), findsNothing);
    });

    testWidgets('${mode.name}: a building week shows the dots to fill', (
      tester,
    ) async {
      await _pump(tester, HabitAgeFixture.building(), mode: mode);

      expect(find.text('34'), findsOneWidget);
      expect(find.text('First estimate Sun'), findsOneWidget);
      expect(find.text(HabitAgeCopy.buildingChip), findsOneWidget);
      expect(find.text('learning you'), findsOneWidget);
      expect(find.text(HabitAgeCopy.wearCaption), findsOneWidget);
      expect(find.text('18 of 30'), findsOneWidget);
      expect(find.text(HabitAgeCopy.wearNeeds), findsOneWidget);
      expect(find.text(HabitAgeCopy.caption), findsOneWidget);
    });

    testWidgets('${mode.name}: a withheld week names what is missing', (
      tester,
    ) async {
      await _pump(tester, HabitAgeFixture.notEnoughData(), mode: mode);

      expect(find.text('Last 23 Nov'), findsOneWidget);
      expect(find.text(HabitAgeCopy.notEnoughDataChip), findsOneWidget);
      expect(find.text('give it a few days'), findsOneWidget);
      expect(find.text(HabitAgeCopy.missingCaption), findsOneWidget);
      expect(find.text('Resting HR'), findsOneWidget);
      expect(find.text('More nights'), findsOneWidget);
      expect(find.text(HabitAgeCopy.fullDaysLabel), findsOneWidget);
      expect(find.text('12 of 20'), findsOneWidget);
      expect(find.text(HabitAgeCopy.sleepNightsLabel), findsOneWidget);
      expect(find.text('5 of 7'), findsOneWidget);
      expect(find.text('31'), findsNothing);
    });

    testWidgets('${mode.name}: a missing profile offers the two adds', (
      tester,
    ) async {
      await _pump(tester, HabitAgeFixture.needsProfile(), mode: mode);

      expect(find.text(HabitAgeCopy.needsProfileChip), findsOneWidget);
      expect(find.text(HabitAgeCopy.profileCaption), findsOneWidget);
      expect(find.text(HabitAgeCopy.birthDateLabel), findsOneWidget);
      expect(find.text(HabitAgeCopy.sexLabel), findsOneWidget);
      expect(find.text(HabitAgeCopy.addLabel), findsNWidgets(2));
      expect(find.text(HabitAgeCopy.profileAges), findsOneWidget);
      expect(find.text(HabitAgeCopy.openProfile), findsOneWidget);
      expect(find.text('two quick adds'), findsOneWidget);
    });

    testWidgets('${mode.name}: one field gap with no note draws one Add', (
      tester,
    ) async {
      await _pump(tester, HabitAgeFixture.oneFieldGap(), mode: mode);

      expect(find.text(HabitAgeCopy.needsProfileChip), findsOneWidget);
      expect(find.text(HabitAgeCopy.sexLabel), findsOneWidget);
      expect(find.text(HabitAgeCopy.birthDateLabel), findsNothing);
      expect(find.text(HabitAgeCopy.addLabel), findsOneWidget);
      expect(find.text('one quick add'), findsNothing);
      expect(find.text('two quick adds'), findsNothing);
    });

    testWidgets('${mode.name}: the served vo2max habit draws the gauge icon', (
      tester,
    ) async {
      await _pump(tester, HabitAgeFixture.estimate(), mode: mode);

      expect(find.text('VO2 max'), findsOneWidget);
      expect(find.byIcon(TdIcons.gauge), findsOneWidget);
    });

    testWidgets('${mode.name}: a failed read shows the notice and a retry', (
      tester,
    ) async {
      await _pump(tester, HabitAgeFixture.failed(), mode: mode);

      expect(find.text(HabitAgeCopy.failedTitle), findsOneWidget);
      expect(find.text(HabitAgeCopy.failedSubtitle), findsNWidgets(2));
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text(HabitAgeCopy.failedCaption), findsOneWidget);
      expect(find.text(HabitAgeCopy.nothingToShow), findsOneWidget);
      expect(find.text(HabitAgeCopy.checkConnection), findsOneWidget);
      expect(find.byIcon(TdIcons.triangleAlert), findsOneWidget);
    });

    testWidgets('${mode.name}: the saved copy keeps the estimate', (
      tester,
    ) async {
      await _pump(tester, HabitAgeFixture.offline(), mode: mode);

      expect(find.text(HabitAgeCopy.offlineTitle), findsOneWidget);
      expect(find.text('Saved copy \u00b7 09:02'), findsOneWidget);
      expect(find.text('31'), findsOneWidget);
      expect(find.text(HabitAgeCopy.savedCopyNote), findsOneWidget);
      expect(find.text(HabitAgeCopy.paceCaption), findsOneWidget);
    });

    testWidgets('${mode.name}: a pending read draws the skeletons', (
      tester,
    ) async {
      await _pump(tester, HabitAgeFixture.loading(), mode: mode);

      expect(find.text(HabitAgeCopy.caption), findsNothing);
      expect(find.text('31'), findsNothing);
      expect(find.byType(CustomPaint), findsWidgets);
    });
  }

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
    final fixture = HabitAgeFixture.needsProfile();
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

    await tester.tap(find.text(HabitAgeCopy.addLabel).first);
    await tester.pumpAndSettle();
    expect(find.text('profile'), findsOneWidget);
    Get.back<void>();
    await tester.pumpAndSettle();

    verify(() => fixture.health.fetchHabitAge(any())).called(1);
  });
}
