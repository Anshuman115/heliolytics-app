// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/app/modules/health_metrics/views/heart_points_sources_sheet.dart';
import 'package:heliolytics/app/modules/health_metrics/views/heart_points_view.dart';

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
  HeartPointsFixture fixture, {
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
        child: themed(mode, TdDayState.on, const HeartPointsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: the week draws the total and the aim', (
      tester,
    ) async {
      await _pump(tester, HeartPointsFixture.sevenDayTotal(), mode: mode);

      expect(find.text('HEART POINTS \u00b7 LAST 7 DAYS'), findsOneWidget);
      expect(find.text('86'), findsOneWidget);
      expect(find.text('pts'), findsOneWidget);
      expect(find.text('14 to go'), findsOneWidget);
      expect(find.byIcon(TdIcons.target), findsOneWidget);
      expect(find.text('BY DAY'), findsOneWidget);
      expect(find.text('Aim 100 a week'), findsOneWidget);
      expect(find.text('86 of 100'), findsOneWidget);
      expect(find.text("Tue's 12 drop off tomorrow"), findsOneWidget);
      expect(find.text('nearly there'), findsOneWidget);
      expect(find.text('30 days'), findsOneWidget);
      expect(find.text('Heart pts'), findsOneWidget);
    });

    testWidgets('${mode.name}: no points draws the empty box and its aim', (
      tester,
    ) async {
      await _pump(tester, HeartPointsFixture.noneYet(), mode: mode);

      expect(find.text('No points in 7 days'), findsOneWidget);
      expect(find.text('Raise your heart rate to earn.'), findsOneWidget);
      expect(find.text('Aim 100'), findsOneWidget);
      expect(find.text('a brisk walk counts'), findsOneWidget);
      expect(find.text('BY DAY'), findsNothing);
    });
  }

  testWidgets('the sources sheet lists the week split and closes', (
    tester,
  ) async {
    final fixture = HeartPointsFixture.detail();
    await _pump(tester, fixture);

    expect(find.byType(HeartPointsSourcesSheet), findsOneWidget);
    expect(find.text('Sources'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('Walking'), findsOneWidget);
    expect(find.text('Yoga'), findsOneWidget);
    expect(find.text('Everyday'), findsOneWidget);
    expect(find.text('38'), findsOneWidget);
    expect(find.text('21'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('18'), findsOneWidget);
    expect(find.text('Harder minutes earn more'), findsOneWidget);
    expect(find.text('Aim for 100 every week'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    expect(find.byType(HeartPointsSourcesSheet), findsNothing);
    expect(find.text('BY DAY'), findsOneWidget);
  });

  testWidgets('tapping the week card opens the sources', (tester) async {
    await _pump(tester, HeartPointsFixture.sevenDayTotal());

    await tester.tap(find.text('BY DAY'));
    await tester.pumpAndSettle();

    expect(find.byType(HeartPointsSourcesSheet), findsOneWidget);
  });

  testWidgets('a failed request draws its notice', (tester) async {
    await _pump(tester, HeartPointsFixture.failed());

    expect(find.text('Points unavailable'), findsOneWidget);
    expect(find.text('No answer from the cloud'), findsOneWidget);
    expect(find.text('sync error'), findsOneWidget);
    expect(find.text('cloud is quiet'), findsOneWidget);
  });

  testWidgets('a saved copy draws the offline notice and its time', (
    tester,
  ) async {
    await _pump(tester, HeartPointsFixture.offline());

    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Showing the 09:40 sync'), findsOneWidget);
    expect(find.text('last seen 09:40'), findsOneWidget);
    expect(find.text('74'), findsOneWidget);
    expect(find.text('26 to go'), findsOneWidget);
    expect(find.text('BY DAY'), findsNothing);
  });

  testWidgets('a pending request draws the skeletons', (tester) async {
    await _pump(tester, HeartPointsFixture.loading());

    expect(find.byType(HealthMetricsHeroSkeleton), findsOneWidget);
    expect(find.byType(HealthMetricsChartSkeleton), findsOneWidget);
    expect(find.text('syncing'), findsOneWidget);
  });
}
