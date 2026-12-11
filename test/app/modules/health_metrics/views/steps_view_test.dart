// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';
import 'package:heliolytics/app/modules/health_metrics/views/steps_view.dart';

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
  StepsFixture fixture, {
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
        child: themed(mode, TdDayState.on, const StepsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: a day ahead draws the bars and the usual tick', (
      tester,
    ) async {
      await _pump(tester, StepsFixture.hourlyBars(), mode: mode);

      expect(find.text('STEPS \u00b7 BY 15:10'), findsOneWidget);
      expect(find.text('\u2039 MON 30 NOV \u203A'), findsOneWidget);
      expect(find.text('7,480'), findsOneWidget);
      expect(find.text('Ahead'), findsOneWidget);
      expect(find.byIcon(TdIcons.trendingUp), findsOneWidget);
      expect(find.text('BY THE HOUR'), findsOneWidget);
      expect(find.text('Goal 10,000'), findsOneWidget);
      expect(find.text('Usual by now 6,100'), findsOneWidget);
      expect(find.text('75% of goal'), findsOneWidget);
      expect(find.text('ahead of usual'), findsOneWidget);
      expect(find.text('Met'), findsOneWidget);
      expect(find.text('Close'), findsOneWidget);
      expect(find.text('30 days'), findsOneWidget);
    });

    testWidgets('${mode.name}: a met goal names the time', (tester) async {
      await _pump(tester, StepsFixture.goalMet(), mode: mode);

      expect(find.text('11,240'), findsOneWidget);
      expect(find.text('Goal met'), findsOneWidget);
      expect(find.byIcon(TdIcons.check), findsOneWidget);
      expect(find.text('Met at 18:32'), findsOneWidget);
      expect(find.text('112% of goal'), findsOneWidget);
      expect(find.text('an easy win'), findsOneWidget);
    });

    testWidgets('${mode.name}: a day behind usual says so', (tester) async {
      await _pump(tester, StepsFixture.behindUsual(), mode: mode);

      expect(find.text('2,860'), findsOneWidget);
      expect(find.text('Behind usual'), findsOneWidget);
      expect(find.byIcon(TdIcons.trendingDown), findsOneWidget);
      expect(find.text('29% of goal'), findsOneWidget);
      expect(find.text('a short walk helps'), findsOneWidget);
    });

    testWidgets('${mode.name}: no steps draws the empty page', (tester) async {
      await _pump(tester, StepsFixture.noSteps(), mode: mode);

      expect(find.text('STEPS \u00b7 TODAY'), findsOneWidget);
      expect(find.text('No steps'), findsOneWidget);
      expect(find.byIcon(TdIcons.footprints), findsOneWidget);
      expect(find.text('No steps recorded'), findsOneWidget);
      expect(find.text('Wear the strap to count them.'), findsOneWidget);
      expect(find.text('strap off today?'), findsOneWidget);
      expect(find.text('BY THE HOUR'), findsNothing);
    });

    testWidgets('${mode.name}: the failure notice offers a retry', (
      tester,
    ) async {
      final fixture = StepsFixture.failed();
      await _pump(tester, fixture, mode: mode);

      expect(find.text('Steps unavailable'), findsOneWidget);
      expect(find.text('No answer from the cloud'), findsOneWidget);
      expect(find.text('Nothing to show'), findsOneWidget);
      expect(find.text('cloud is quiet'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
    });

    testWidgets('${mode.name}: the saved copy says when it was saved', (
      tester,
    ) async {
      await _pump(tester, StepsFixture.offline(), mode: mode);

      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Showing the 09:40 sync'), findsOneWidget);
      expect(find.text('STEPS \u00b7 AT 09:40'), findsOneWidget);
      expect(find.text('last seen 09:40'), findsOneWidget);
      expect(find.text('BY THE HOUR'), findsNothing);
    });
  }

  testWidgets('the loading page draws the skeletons', (tester) async {
    await _pump(tester, StepsFixture.loading());

    expect(find.byType(HealthMetricsHeroSkeleton), findsOneWidget);
    expect(find.byType(HealthMetricsChartSkeleton), findsOneWidget);
    expect(find.byType(HealthMetricsDotsSkeleton), findsOneWidget);
    expect(find.text('syncing'), findsOneWidget);
  });
}
