// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/views/energy_view.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';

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
  EnergyFixture fixture, {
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
        child: themed(mode, TdDayState.on, const EnergyView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: a full day draws the curve and the signals', (
      tester,
    ) async {
      await _pump(tester, EnergyFixture.dayCurve(), mode: mode);

      expect(find.text('ENERGY \u00b7 NOW 18:20'), findsOneWidget);
      expect(find.text('\u2039 MON 30 NOV \u203A'), findsOneWidget);
      expect(find.text('62'), findsOneWidget);
      expect(find.text('/100'), findsOneWidget);
      expect(find.text('Good'), findsOneWidget);
      expect(find.byIcon(TdIcons.batteryFull), findsOneWidget);
      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('Asleep'), findsOneWidget);
      expect(find.text('Energy'), findsNWidgets(2));
      expect(find.text('Recharged'), findsOneWidget);
      expect(find.text('+54'), findsOneWidget);
      expect(find.text('Drained'), findsOneWidget);
      expect(find.text('\u221226'), findsOneWidget);
      expect(find.text('At waking'), findsOneWidget);
      expect(find.text('88'), findsOneWidget);
      expect(find.text('a good charge'), findsOneWidget);
      expect(find.text('30 days'), findsOneWidget);
    });

    testWidgets('${mode.name}: a low battery changes the chip and the note', (
      tester,
    ) async {
      await _pump(tester, EnergyFixture.low(), mode: mode);

      expect(find.text('18'), findsNWidgets(2));
      expect(find.text('Running low'), findsOneWidget);
      expect(find.byIcon(TdIcons.batteryLow), findsOneWidget);
      expect(find.text('rest early tonight'), findsOneWidget);
    });

    testWidgets('${mode.name}: the sheet lists both sides of the split', (
      tester,
    ) async {
      await _pump(tester, EnergyFixture.breakdown(), mode: mode);

      expect(find.text('Where it went'), findsOneWidget);
      expect(find.text('RECHARGED'), findsOneWidget);
      expect(find.text('+54'), findsNWidgets(2));
      expect(find.text('Sleep'), findsNWidgets(2));
      expect(find.text('+48'), findsOneWidget);
      expect(find.text('Calm rest'), findsOneWidget);
      expect(find.text('+6'), findsOneWidget);
      expect(find.text('DRAINED'), findsOneWidget);
      expect(find.text('\u221226'), findsNWidgets(2));
      expect(find.text('Movement'), findsOneWidget);
      expect(find.text('\u221214'), findsOneWidget);
      expect(find.text('Stress'), findsOneWidget);
      expect(find.text('\u22127'), findsOneWidget);
      expect(find.text('Awake'), findsOneWidget);
      expect(find.text('\u22125'), findsOneWidget);
      expect(find.text('Mostly movement'), findsOneWidget);
      expect(find.text('Got it'), findsOneWidget);

      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(find.text('Where it went'), findsNothing);
    });

    testWidgets('${mode.name}: the first night draws dashes and a learning '
        'chip', (tester) async {
      await _pump(tester, EnergyFixture.firstNight(), mode: mode);

      expect(find.text('ENERGY'), findsOneWidget);
      expect(find.text('Learning'), findsOneWidget);
      expect(find.byIcon(TdIcons.sparkles), findsOneWidget);
      expect(find.text('After your first night'), findsOneWidget);
      expect(find.text('Sleep is what fills it.'), findsOneWidget);
      expect(find.text('learning you'), findsOneWidget);
      expect(find.text('learning'), findsOneWidget);
    });

    testWidgets('${mode.name}: the failure notice offers a retry', (
      tester,
    ) async {
      final fixture = EnergyFixture.failed();
      await _pump(tester, fixture, mode: mode);

      expect(find.text('Energy unavailable'), findsOneWidget);
      expect(find.text('No answer from the cloud'), findsOneWidget);
      expect(find.text('Nothing to show'), findsOneWidget);
      expect(find.text('cloud is quiet'), findsOneWidget);
      expect(find.text('sync error'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
      verify(
        () => fixture.energy.fetchDay(healthDayKey),
      ).called(greaterThan(0));
    });

    testWidgets('${mode.name}: the saved copy says when it was saved', (
      tester,
    ) async {
      await _pump(tester, EnergyFixture.offline(), mode: mode);

      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Showing the 09:40 sync'), findsOneWidget);
      expect(find.text('ENERGY \u00b7 AT 09:40'), findsOneWidget);
      expect(find.text('last seen 09:40'), findsOneWidget);
      expect(find.text('TODAY'), findsNothing);
    });
  }

  testWidgets('the loading page draws the skeletons', (tester) async {
    await _pump(tester, EnergyFixture.loading());

    expect(find.byType(HealthMetricsHeroSkeleton), findsOneWidget);
    expect(find.byType(HealthMetricsChartSkeleton), findsOneWidget);
    expect(find.byType(HealthMetricsDotsSkeleton), findsOneWidget);
    expect(find.text('syncing'), findsOneWidget);
  });
}
