// ignore_for_file: deprecated_member_use

import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/vo2_max_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/vo2_max_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  Vo2MaxFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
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

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: the value draws the estimate and its scale', (
      tester,
    ) async {
      await _pump(tester, Vo2MaxFixture.value(), mode: mode);

      expect(find.text(Vo2MaxCopy.caption), findsOneWidget);
      expect(find.text('46'), findsOneWidget);
      expect(find.text(Vo2MaxCopy.unit), findsOneWidget);
      expect(find.text(Vo2MaxCopy.goodFor(34)), findsOneWidget);
      expect(find.text('FOR MEN 30\u201339'), findsOneWidget);
      expect(find.text(Vo2MaxCopy.youLabel(46)), findsOneWidget);
      expect(find.text('Good'), findsOneWidget);
      expect(find.text(Vo2MaxCopy.chartCaption), findsOneWidget);
      expect(find.text(Vo2MaxCopy.runsCount(4)), findsOneWidget);
      expect(find.text('NOV 1'), findsOneWidget);
      expect(find.text('NOV 30'), findsOneWidget);
      expect(find.text(Vo2MaxCopy.dotsCaption), findsOneWidget);
      expect(find.text(Vo2MaxCopy.legendNew), findsOneWidget);
      expect(find.text(Vo2MaxCopy.legendCarried), findsOneWidget);
      expect(find.text('good for your age'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.statusThirtyDays), findsOneWidget);
      for (final label in Vo2MaxCopy.switcher) {
        expect(find.text(label), findsOneWidget);
      }
    });

    testWidgets('${mode.name}: the runs row opens the sources sheet', (
      tester,
    ) async {
      await _pump(tester, Vo2MaxFixture.value(), mode: mode);

      await tester.tap(find.text(Vo2MaxCopy.chartCaption));
      await tester.pumpAndSettle();

      expect(find.text(Vo2MaxCopy.sourcesTitle), findsOneWidget);
      expect(find.text('Run \u00b7 30 Nov'), findsOneWidget);
      expect(find.text('Brisk walk \u00b7 22 Nov'), findsOneWidget);
      expect(find.text('46.4'), findsOneWidget);
      expect(find.text(Vo2MaxCopy.heartRateAgainstPace), findsOneWidget);
      expect(find.text(Vo2MaxCopy.paceNeedsGps), findsOneWidget);

      await tester.tap(find.text(Vo2MaxCopy.gotIt));
      await tester.pumpAndSettle();

      expect(find.text(Vo2MaxCopy.sourcesTitle), findsNothing);
    });

    testWidgets('${mode.name}: no estimate draws the dashed number and the '
        'way to get one', (tester) async {
      await _pump(tester, Vo2MaxFixture.noEstimate(), mode: mode);

      expect(find.text(Vo2MaxCopy.noEstimateChip), findsOneWidget);
      expect(find.text(Vo2MaxCopy.afterARun), findsOneWidget);
      expect(find.text(Vo2MaxCopy.carryPhoneForPace), findsOneWidget);
      expect(find.text('one run will do'), findsOneWidget);
      expect(find.text(Vo2MaxCopy.youLabel(46)), findsNothing);
      expect(find.text('Good'), findsOneWidget);
    });

    testWidgets('${mode.name}: a profile that cannot place the user draws the '
        'banner', (tester) async {
      await _pump(tester, Vo2MaxFixture.needsProfile(), mode: mode);

      expect(find.text(Vo2MaxCopy.addAge), findsOneWidget);
      expect(find.text(Vo2MaxCopy.addBirthDate), findsOneWidget);
      expect(find.text(Vo2MaxCopy.addBirthDateSub), findsOneWidget);
      expect(find.text(Vo2MaxCopy.profile), findsOneWidget);
      expect(find.text(Vo2MaxCopy.goodFor(34)), findsNothing);
      expect(find.text(Vo2MaxCopy.chartCaption), findsOneWidget);
    });

    testWidgets('${mode.name}: the sources open over needs profile and close '
        'back to it', (tester) async {
      await _pump(tester, Vo2MaxFixture.needsProfile(), mode: mode);

      expect(find.text(Vo2MaxCopy.addBirthDate), findsOneWidget);

      await tester.tap(find.text(Vo2MaxCopy.chartCaption));
      await tester.pumpAndSettle();

      expect(find.text(Vo2MaxCopy.sourcesTitle), findsOneWidget);
      expect(find.text('Run \u00b7 30 Nov'), findsOneWidget);

      await tester.tap(find.text(Vo2MaxCopy.gotIt));
      await tester.pumpAndSettle();

      expect(find.text(Vo2MaxCopy.sourcesTitle), findsNothing);
      expect(find.text(Vo2MaxCopy.addBirthDate), findsOneWidget);
      expect(find.text(Vo2MaxCopy.addAge), findsOneWidget);
    });

    testWidgets('${mode.name}: ten sources fit the sheet and scroll', (
      tester,
    ) async {
      await _pump(tester, Vo2MaxFixture.manySources(), mode: mode);

      await tester.tap(find.text(Vo2MaxCopy.chartCaption));
      await tester.pumpAndSettle();

      expect(find.text(Vo2MaxCopy.sourcesTitle), findsOneWidget);
      expect(find.text('Run \u00b7 30 Nov'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.dragUntilVisible(
        find.text('Brisk walk \u00b7 3 Nov'),
        find.byType(ListView).last,
        const Offset(0, -80),
      );
      await tester.pumpAndSettle();

      expect(find.text('Brisk walk \u00b7 3 Nov'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('${mode.name}: no sources draws no sources action', (
      tester,
    ) async {
      await _pump(tester, Vo2MaxFixture.noEstimate(), mode: mode);

      expect(find.text(Vo2MaxCopy.chartCaption), findsNothing);
    });

    testWidgets('${mode.name}: a failed read draws the banner and the retry '
        'box', (tester) async {
      await _pump(tester, Vo2MaxFixture.failed(), mode: mode);

      expect(find.text(Vo2MaxCopy.unavailable), findsOneWidget);
      expect(find.text(HealthMetricsCopy.noAnswer), findsOneWidget);
      expect(find.text(Vo2MaxCopy.nothingToShow), findsOneWidget);
      expect(find.text(Vo2MaxCopy.tryAgain), findsOneWidget);
      expect(find.text(Vo2MaxCopy.cloudIsQuiet), findsOneWidget);
      expect(find.text(HealthMetricsCopy.statusSyncError), findsOneWidget);
      expect(find.text(HealthMetricsCopy.retry), findsOneWidget);
    });

    testWidgets('${mode.name}: offline draws the saved copy and its clock', (
      tester,
    ) async {
      await _pump(tester, Vo2MaxFixture.offline(), mode: mode);

      expect(find.text(HealthMetricsCopy.offlineTitle), findsOneWidget);
      expect(find.text(HealthMetricsCopy.statusOffline), findsOneWidget);
      expect(find.text('46'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.lastSeen('09:40')), findsOneWidget);
      expect(find.text(Vo2MaxCopy.chartCaption), findsNothing);
    });

    testWidgets('${mode.name}: loading draws the skeletons', (tester) async {
      await _pump(tester, Vo2MaxFixture.loading(), mode: mode);

      expect(find.text(HealthMetricsCopy.statusSyncing), findsOneWidget);
      expect(find.text(Vo2MaxCopy.caption), findsNothing);
    });
  }

  testWidgets('coming back from the profile reads the estimate again', (
    tester,
  ) async {
    final fixture = Vo2MaxFixture.needsProfile();
    fixture.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const Vo2MaxView(),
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

    await tester.tap(find.text(Vo2MaxCopy.profile).first);
    await tester.pumpAndSettle();
    Get.back<void>();
    await tester.pumpAndSettle();

    verify(() => fixture.health.fetchVo2Max(any())).called(1);
  });
}
