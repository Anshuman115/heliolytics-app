import 'package:heliolytics/core/widgets/td_icons.dart';
// ignore_for_file: deprecated_member_use

import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/widgets/components/td_nav.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:mocktail/mocktail.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/modules/health_metrics/controllers/distance_controller.dart';
import 'package:heliolytics/modules/health_metrics/views/distance_copy.dart';
import 'package:heliolytics/modules/health_metrics/views/distance_view.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_copy.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

class _MockShell extends Mock
    with HealthTestLifecycle
    implements ShellNavController {}

Future<void> _pump(
  WidgetTester tester,
  DistanceFixture fixture, {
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
        child: themed(mode, TdDayState.on, const DistanceView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: the day total draws the route and strap split', (
      tester,
    ) async {
      await _pump(tester, DistanceFixture.dayTotal(), mode: mode);

      expect(
        find.text(DistanceCopy.captionFor(false, 'MON 30 NOV')),
        findsOneWidget,
      );
      expect(find.text(DistanceCopy.caption), findsNothing);
      expect(
        find.text(HealthMetricsCopy.dayHeader('MON 30 NOV')),
        findsOneWidget,
      );
      expect(find.text('8.4'), findsOneWidget);
      expect(find.text('km'), findsOneWidget);
      expect(find.text(DistanceCopy.chipRouteStrap), findsOneWidget);
      expect(find.text(DistanceCopy.chartCaption), findsOneWidget);
      expect(find.text(DistanceCopy.legendRoute), findsOneWidget);
      expect(find.text(DistanceCopy.legendStrap), findsOneWidget);
      expect(find.text(DistanceCopy.figureRoute), findsOneWidget);
      expect(find.text(DistanceCopy.figureStrap), findsOneWidget);
      expect(find.text(DistanceCopy.figureTotal), findsOneWidget);
      expect(find.text(DistanceCopy.km(5.9)), findsOneWidget);
      expect(find.text(DistanceCopy.km(2.5)), findsOneWidget);
      expect(find.text(DistanceCopy.count(11240)), findsOneWidget);
      expect(find.text(DistanceCopy.dotsCaption), findsOneWidget);
      expect(find.text(DistanceCopy.legendLong), findsOneWidget);
      expect(find.text(DistanceCopy.legendUsual), findsOneWidget);
      expect(find.text(DistanceCopy.legendShort), findsOneWidget);
      expect(find.text('phone came along'), findsOneWidget);
      for (final hour in DistanceCopy.axisHours) {
        expect(find.text(hour), findsOneWidget);
      }
    });

    testWidgets('${mode.name}: a route draws its hour and its workout', (
      tester,
    ) async {
      await _pump(tester, DistanceFixture.fromRoute(), mode: mode);

      expect(find.text('07:10\u201307:52'), findsOneWidget);
      expect(find.text(DistanceCopy.routeLine(5.9)), findsOneWidget);
      expect(find.text('Outdoor Running'), findsOneWidget);
      expect(find.text(DistanceCopy.phoneGps), findsOneWidget);
      expect(find.text(DistanceCopy.legendRoute), findsOneWidget);
      expect(find.text(DistanceCopy.legendStrap), findsOneWidget);
      expect(find.text(DistanceCopy.figureRoute), findsNothing);
    });

    testWidgets('${mode.name}: a strap-only day draws the strap and what it '
        'reads', (tester) async {
      await _pump(tester, DistanceFixture.strapOnly(), mode: mode);

      expect(find.text('7.9'), findsOneWidget);
      expect(find.text(DistanceCopy.chipStrapOnly), findsOneWidget);
      expect(find.text(DistanceCopy.legendRoute), findsNothing);
      expect(find.text(DistanceCopy.legendStrap), findsOneWidget);
      expect(find.text(DistanceCopy.fromSteps(11240)), findsOneWidget);
      expect(find.text(DistanceCopy.measuredByStrap), findsOneWidget);
      expect(find.text(DistanceCopy.carryPhone), findsOneWidget);
      expect(find.text(DistanceCopy.figureRoute), findsNothing);
    });

    testWidgets('${mode.name}: the date arrows step back a day and stop at '
        'today', (tester) async {
      await _pump(
        tester,
        DistanceFixture.dayTotal(dayKey: todayDayKey()),
        mode: mode,
      );
      final controller = Get.find<DistanceController>();
      expect(controller.isToday, isTrue);

      final label = find.text(HealthMetricsCopy.dayHeader(controller.dayLabel));
      expect(label, findsOneWidget);
      final rect = tester.getRect(label);

      await tester.tapAt(Offset(rect.right - TdSize.sp8, rect.center.dy));
      await tester.pumpAndSettle();
      expect(controller.dayKey.value, todayDayKey());

      await tester.tapAt(Offset(rect.left + TdSize.sp8, rect.center.dy));
      await tester.pumpAndSettle();
      expect(controller.dayKey.value, shiftDayKey(todayDayKey(), -1));
    });

    testWidgets('${mode.name}: a failed read draws the banner and the retry '
        'box', (tester) async {
      await _pump(tester, DistanceFixture.failed(), mode: mode);

      expect(find.text(DistanceCopy.unavailable), findsOneWidget);
      expect(find.text(DistanceCopy.nothingToShow), findsOneWidget);
      expect(find.text(DistanceCopy.tryAgain), findsOneWidget);
      expect(find.text(DistanceCopy.cloudIsQuiet), findsOneWidget);
      expect(find.text(HealthMetricsCopy.statusSyncError), findsOneWidget);
    });

    testWidgets('${mode.name}: offline draws the saved copy and its clock', (
      tester,
    ) async {
      await _pump(tester, DistanceFixture.offline(), mode: mode);

      expect(find.text(DistanceCopy.savedCaption('09:40')), findsOneWidget);
      expect(find.text(HealthMetricsCopy.statusOffline), findsOneWidget);
      expect(find.text(HealthMetricsCopy.lastSeen('09:40')), findsOneWidget);
      expect(find.text('6.6'), findsOneWidget);
      expect(find.text(DistanceCopy.chipRouteStrap), findsOneWidget);
      expect(find.text(DistanceCopy.dotsCaption), findsOneWidget);
      expect(find.text(DistanceCopy.chartCaption), findsNothing);
    });

    testWidgets('${mode.name}: loading draws the skeletons', (tester) async {
      await _pump(tester, DistanceFixture.loading(), mode: mode);

      expect(find.text(HealthMetricsCopy.statusSyncing), findsOneWidget);
      expect(find.text(DistanceCopy.caption), findsNothing);
    });

    testWidgets('${mode.name}: yesterday labels itself with its date', (
      tester,
    ) async {
      final yesterday = shiftDayKey(todayDayKey(), -1);
      await _pump(
        tester,
        DistanceFixture.dayTotal(dayKey: yesterday),
        mode: mode,
      );
      final controller = Get.find<DistanceController>();

      expect(controller.isToday, isFalse);
      expect(
        find.text(DistanceCopy.captionFor(false, controller.dayLabel)),
        findsOneWidget,
      );
      expect(find.text(DistanceCopy.caption), findsNothing);
    });
  }

  testWidgets('the W and M tiles draw the days of the range', (tester) async {
    await _pump(tester, DistanceFixture.dayTotal());

    await tester.tap(find.text('W'));
    await tester.pumpAndSettle();
    expect(find.text('DISTANCE · LAST 7 DAYS'), findsOneWidget);
    expect(find.byType(MetricRangeBarsCard), findsOneWidget);

    await tester.tap(find.text('M'));
    await tester.pumpAndSettle();
    expect(find.text('DISTANCE · LAST 30 DAYS'), findsOneWidget);
    expect(find.text('6M'), findsNothing);
  });

  testWidgets('steps that answer late still reach the card', (tester) async {
    await _pump(tester, DistanceFixture.strapOnly());
    final controller = Get.find<DistanceController>();
    final steps = controller.steps.value;
    controller.steps.value = null;
    await tester.pumpAndSettle();
    final card = find.textContaining(RegExp(r'^From [\d,]+ steps$'));
    expect(find.text('From 0 steps'), findsOneWidget);

    controller.steps.value = steps;
    await tester.pumpAndSettle();
    expect(find.text('From 0 steps'), findsNothing);
    expect(card, findsOneWidget);
  });

  testWidgets('the chips open VO2 max and the Load trend for the day', (
    tester,
  ) async {
    registerFallbackValue(NavTab.today);
    final shell = _MockShell();
    when(
      () => shell.open(
        any(),
        metric: any(named: 'metric'),
        dayKey: any(named: 'dayKey'),
      ),
    ).thenAnswer((_) async {});
    Get.put<ShellNavController>(shell);
    DistanceFixture.dayTotal().put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const DistanceView(),
        getPages: [
          GetPage<void>(
            name: Routes.healthVo2Max,
            page: () => Text('vo2 ${Get.parameters[Routes.dayKeyParam]}'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(TdIcons.info), findsNothing);

    await tester.tap(find.text('Load'));
    await tester.pump();
    verify(
      () => shell.open(NavTab.trends, metric: 'load', dayKey: healthDayKey),
    ).called(1);

    await tester.tap(find.text('VO2 max'));
    await tester.pumpAndSettle();
    expect(find.text('vo2 $healthDayKey'), findsOneWidget);
  });
}
