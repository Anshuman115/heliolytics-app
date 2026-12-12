// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/distance_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/distance_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/distance_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<void> _loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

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
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: the day total draws the split and its figures', (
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
      expect(find.text('7.3'), findsOneWidget);
      expect(find.text(DistanceCopy.unit), findsOneWidget);
      expect(find.text(DistanceCopy.chipRouteSteps), findsOneWidget);
      expect(find.text(DistanceCopy.chartCaption), findsOneWidget);
      expect(find.text(DistanceCopy.legendRoute), findsOneWidget);
      expect(find.text(DistanceCopy.legendSteps), findsOneWidget);
      expect(find.text(DistanceCopy.figureRoute), findsOneWidget);
      expect(find.text(DistanceCopy.figureSteps), findsOneWidget);
      expect(find.text(DistanceCopy.figureTotal), findsOneWidget);
      expect(find.text(DistanceCopy.km(5.1)), findsOneWidget);
      expect(find.text(DistanceCopy.km(2.2)), findsOneWidget);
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
      expect(find.text(DistanceCopy.routeLine(5.1)), findsOneWidget);
      expect(find.text('Outdoor Running'), findsOneWidget);
      expect(find.text(DistanceCopy.phoneGps), findsOneWidget);
      expect(find.text(DistanceCopy.figureRoute), findsNothing);
    });

    testWidgets('${mode.name}: a step-only day draws the estimate and what it '
        'reads', (tester) async {
      await _pump(tester, DistanceFixture.estimated(), mode: mode);

      expect(find.text(DistanceCopy.estimatedValue(7.3)), findsOneWidget);
      expect(find.text(DistanceCopy.chipEstimated), findsOneWidget);
      expect(find.text(DistanceCopy.legendRoute), findsNothing);
      expect(find.text(DistanceCopy.fromSteps(11240)), findsOneWidget);
      expect(find.text(DistanceCopy.strideFrom(178)), findsOneWidget);
      expect(find.text(DistanceCopy.carryPhone), findsOneWidget);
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
}
