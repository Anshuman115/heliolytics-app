// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/regularity_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/regularity_view.dart';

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
  RegularityFixture fixture, {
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
        child: themed(mode, TdDayState.on, const RegularityView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: a scored day draws the index and the nights', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.index(), mode: mode);

      expect(find.text(RegularityCopy.indexCaption), findsOneWidget);
      expect(find.text('84'), findsOneWidget);
      expect(find.text(RegularityCopy.unit), findsOneWidget);
      expect(find.text(RegularityCopy.chipRegular), findsWidgets);
      expect(find.text(RegularityCopy.chartCaption), findsOneWidget);
      expect(find.text(RegularityCopy.legendUsual), findsOneWidget);
      expect(find.text(RegularityCopy.asleepBy('23:05')), findsOneWidget);
      expect(find.text(RegularityCopy.upAt('06:50')), findsOneWidget);
      expect(find.text(RegularityCopy.dotsCaption), findsOneWidget);
      expect(find.text(RegularityCopy.bandFair), findsOneWidget);
      expect(find.text(RegularityCopy.bandIrregular), findsOneWidget);
      for (final hour in RegularityCopy.axisHours) {
        expect(find.text(hour), findsOneWidget);
      }
      expect(find.text('steady bedtimes'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.statusThirtyDays), findsOneWidget);
    });

    testWidgets('${mode.name}: an irregular week names the moved bedtime', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.irregular(), mode: mode);

      expect(find.text('41'), findsOneWidget);
      expect(find.text(RegularityCopy.chipIrregular), findsWidgets);
      expect(find.byIcon(TdIcons.shuffle), findsOneWidget);
      expect(find.text('bedtime moved 3h'), findsOneWidget);
    });

    testWidgets('${mode.name}: three nights draws the learning card', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.notEnoughNights(), mode: mode);

      expect(find.text('84'), findsNothing);
      expect(find.text(RegularityCopy.nightsCount(3, 5)), findsOneWidget);
      expect(find.text(RegularityCopy.needsNights(5)), findsOneWidget);
      expect(find.byIcon(TdIcons.moon), findsWidgets);
      expect(find.text(HealthMetricsCopy.statusLearning), findsOneWidget);
    });

    testWidgets('${mode.name}: a failed read shows the notice and a retry', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.failed(), mode: mode);

      expect(find.text(RegularityCopy.unavailable), findsOneWidget);
      expect(find.text(HealthMetricsCopy.noAnswer), findsOneWidget);
      expect(find.text(HealthMetricsCopy.nothingToShow), findsOneWidget);
      expect(find.text(RegularityCopy.indexCaption), findsNothing);
    });

    testWidgets('${mode.name}: the saved copy keeps the frame and dims it', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.offline(), mode: mode);

      expect(find.text(HealthMetricsCopy.offlineTitle), findsOneWidget);
      expect(find.text(HealthMetricsCopy.showingSync('09:40')), findsOneWidget);
      expect(find.text('84'), findsOneWidget);
      expect(find.byType(Opacity), findsWidgets);
    });

    testWidgets('${mode.name}: a pending read draws the skeletons', (
      tester,
    ) async {
      await _pump(tester, RegularityFixture.loading(), mode: mode);

      expect(find.text(HealthMetricsCopy.statusSyncing), findsOneWidget);
      expect(find.text('84'), findsNothing);
      expect(find.text(RegularityCopy.indexCaption), findsNothing);
    });
  }
}
