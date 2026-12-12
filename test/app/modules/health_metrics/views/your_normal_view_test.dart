// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/your_normal_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/your_normal_view.dart';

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
  YourNormalFixture fixture, {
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
        child: themed(mode, TdDayState.on, const YourNormalView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: four bands inside draw the ranges card', (
      tester,
    ) async {
      await _pump(tester, YourNormalFixture.ranges(), mode: mode);

      expect(find.text(YourNormalCopy.title), findsWidgets);
      expect(find.text('4'), findsOneWidget);
      expect(find.text('/100'), findsNothing);
      expect(find.text(YourNormalCopy.ofSignals(4)), findsOneWidget);
      expect(find.text(YourNormalCopy.chipAllNormal), findsOneWidget);
      expect(find.text(YourNormalCopy.rangesCaption), findsOneWidget);
      expect(find.text(YourNormalCopy.legendToday), findsOneWidget);
      for (final name in const ['HRV', 'Resting HR', 'Breath', 'Temp']) {
        expect(find.text(name), findsOneWidget);
      }
      expect(find.text('52 ms'), findsOneWidget);
      expect(find.text('54 bpm'), findsOneWidget);
      expect(find.text('14.2 rpm'), findsOneWidget);
      expect(find.text('+0.1 \u00b0C'), findsOneWidget);
      expect(find.text(YourNormalCopy.dotsCaption), findsOneWidget);
      expect(find.text(YourNormalCopy.legendCounted), findsOneWidget);
      expect(find.text(YourNormalCopy.legendPartial), findsOneWidget);
    });

    testWidgets('${mode.name}: nine nights draws the learning ranges', (
      tester,
    ) async {
      await _pump(tester, YourNormalFixture.buildingBaseline(), mode: mode);

      expect(find.text(YourNormalCopy.chipLearning), findsOneWidget);
      expect(find.text(YourNormalCopy.captionBuilding), findsWidgets);
      expect(find.text(YourNormalCopy.rangesBuildingCaption), findsOneWidget);
      expect(find.text(YourNormalCopy.rangeAfter(14)), findsWidgets);
      expect(find.text(YourNormalCopy.dotsBuildingCaption), findsWidgets);
    });

    testWidgets('${mode.name}: a tapped band opens its month', (tester) async {
      await _pump(tester, YourNormalFixture.rangeExpanded(), mode: mode);

      expect(find.text(YourNormalCopy.figureLow), findsOneWidget);
      expect(find.text(YourNormalCopy.figureMiddle), findsOneWidget);
      expect(find.text(YourNormalCopy.figureHigh), findsOneWidget);
      expect(find.textContaining('Was '), findsOneWidget);
    });

    testWidgets('${mode.name}: a failed read shows the notice and a retry', (
      tester,
    ) async {
      await _pump(tester, YourNormalFixture.failed(), mode: mode);

      expect(find.text(YourNormalCopy.unavailable), findsOneWidget);
      expect(find.text(HealthMetricsCopy.nothingToShow), findsOneWidget);
      expect(find.text(YourNormalCopy.rangesCaption), findsNothing);
    });

    testWidgets('${mode.name}: the saved copy dims the bands', (tester) async {
      await _pump(tester, YourNormalFixture.offline(), mode: mode);

      expect(find.text(HealthMetricsCopy.offlineTitle), findsOneWidget);
      expect(find.text(YourNormalCopy.savedCaption('09:40')), findsOneWidget);
      expect(find.text('4'), findsOneWidget);
      expect(find.byType(Opacity), findsWidgets);
    });

    testWidgets('${mode.name}: a failed chart read shows its retry', (
      tester,
    ) async {
      final fixture = YourNormalFixture.trendFails();
      fixture.put();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox.fromSize(
            size: const Size(360, 760),
            child: themed(mode, TdDayState.on, const YourNormalView()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();

      expect(find.text(YourNormalCopy.chartUnavailable), findsOneWidget);
      expect(find.text(YourNormalCopy.chartRetry), findsOneWidget);
    });

    testWidgets('${mode.name}: a pending read draws the skeleton', (
      tester,
    ) async {
      await _pump(tester, YourNormalFixture.loading(), mode: mode);

      expect(find.text(YourNormalCopy.rangesCaption), findsNothing);
      expect(find.text('4'), findsNothing);
    });
  }
}
