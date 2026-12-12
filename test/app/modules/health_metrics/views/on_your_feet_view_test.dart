// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/views/on_your_feet_view.dart';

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
  OnYourFeetFixture fixture, {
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
        child: themed(mode, TdDayState.on, const OnYourFeetView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: a loaded day draws the hero and the hours', (
      tester,
    ) async {
      await _pump(tester, OnYourFeetFixture.loaded(), mode: mode);

      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('\u2039 MON 30 NOV \u203A'), findsOneWidget);
      expect(find.text('9h 40m'), findsOneWidget);
      expect(find.text('on your feet'), findsOneWidget);
      expect(find.text('BY THE HOUR'), findsOneWidget);
      expect(find.text('Run'), findsOneWidget);
      expect(find.text('Walk'), findsOneWidget);
      expect(find.text('Stand'), findsOneWidget);
      expect(find.text('Sit'), findsOneWidget);
      expect(find.text('00'), findsOneWidget);
      expect(find.text('24'), findsOneWidget);
      expect(find.text('Longest sit 2h 15m \u00b7 14:00'), findsOneWidget);
      expect(find.text('Walking'), findsOneWidget);
      expect(find.text('Standing'), findsOneWidget);
      expect(find.text('Running'), findsOneWidget);
      expect(find.text('Sitting'), findsOneWidget);
      expect(find.text('2h 10m'), findsOneWidget);
      expect(find.text('7h 18m'), findsOneWidget);
      expect(find.text('6h 05m'), findsOneWidget);
      expect(find.byIcon(TdIcons.footprints), findsOneWidget);
      expect(find.byIcon(TdIcons.armchair), findsOneWidget);
      expect(find.text('30 days'), findsOneWidget);
    });

    testWidgets('${mode.name}: a long sitting day adds the chip and note', (
      tester,
    ) async {
      await _pump(tester, OnYourFeetFixture.longSittingDay(), mode: mode);

      expect(find.text('6h 05m'), findsOneWidget);
      expect(find.text('Long sit'), findsOneWidget);
      expect(find.text('Longest sit 3h 40m \u00b7 13:00'), findsOneWidget);
      expect(find.text('0m'), findsOneWidget);
      expect(find.text('move a little'), findsOneWidget);
    });

    testWidgets('${mode.name}: an off-wrist gap names its hours', (
      tester,
    ) async {
      await _pump(tester, OnYourFeetFixture.strapOff(), mode: mode);

      expect(find.text('8h 10m'), findsOneWidget);
      expect(find.text('Off wrist 13:00-16:00'), findsOneWidget);
      expect(find.text('Long sit'), findsNothing);
      expect(find.text('5h 48m'), findsOneWidget);
      expect(find.text('5h 05m'), findsOneWidget);
    });

    testWidgets('${mode.name}: no posture draws the empty card', (
      tester,
    ) async {
      await _pump(tester, OnYourFeetFixture.noData(), mode: mode);

      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('No posture data yet'), findsOneWidget);
      expect(find.text('BY THE HOUR'), findsNothing);
      expect(find.text('Walking'), findsNothing);
    });

    testWidgets('${mode.name}: the failure notice offers a retry', (
      tester,
    ) async {
      final fixture = OnYourFeetFixture.failed();
      await _pump(tester, fixture, mode: mode);

      expect(find.text('On your feet unavailable'), findsOneWidget);
      expect(find.text('No answer from the cloud'), findsOneWidget);
      expect(find.text('Nothing to show'), findsOneWidget);
      expect(find.text('cloud is quiet'), findsOneWidget);
      expect(find.text('sync error'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pump();
    });
  }

  testWidgets('the loading page draws the placeholders', (tester) async {
    await _pump(tester, OnYourFeetFixture.loading());

    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('BY THE HOUR'), findsOneWidget);
    expect(find.text('9h 40m'), findsNothing);
    expect(find.text('Walking'), findsNothing);
    expect(find.text('30 days'), findsOneWidget);
  });
}
