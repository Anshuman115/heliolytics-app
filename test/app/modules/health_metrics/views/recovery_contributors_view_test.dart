// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/recovery_contributors_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/recovery_contributors_view.dart';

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
  RecoveryContributorsFixture fixture, {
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
        child: themed(mode, TdDayState.on, const RecoveryContributorsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('nine draws the score, verdict and every contributor', (
      tester,
    ) async {
      await _pump(tester, RecoveryContributorsFixture.nine(), mode: mode);

      expect(find.text('Contributors'), findsOneWidget);
      expect(find.text('78'), findsOneWidget);
      expect(find.text('Push'), findsOneWidget);
      expect(find.text('9 of 9'), findsOneWidget);
      expect(find.text('HRV'), findsOneWidget);
      expect(find.text('Helping'), findsNWidgets(4));
      expect(find.text('Your normal'), findsNWidgets(4));
      expect(find.text('Holding back a little'), findsOneWidget);
      expect(find.text('52 ms'), findsOneWidget);
      expect(find.text('54 bpm'), findsOneWidget);
      expect(find.text('7h 46m'), findsOneWidget);
      expect(find.text('7h 12m'), findsOneWidget);
      expect(find.text('+0.1\u00b0'), findsOneWidget);
      expect(find.text('14.2 rpm'), findsOneWidget);
      expect(find.text('17.2'), findsOneWidget);
      expect(find.text('97%'), findsOneWidget);
      expect(find.text('23:34'), findsOneWidget);
      expect(find.text("yesterday's Load weighed in"), findsOneWidget);
      expect(find.byIcon(TdIcons.activity), findsOneWidget);
      expect(find.byIcon(TdIcons.arrowUpRight), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('some missing counts what is there and names the gaps', (
      tester,
    ) async {
      await _pump(
        tester,
        RecoveryContributorsFixture.someMissing(),
        mode: mode,
      );

      expect(find.text('6 of 9'), findsOneWidget);
      expect(find.text('No reading'), findsNWidgets(2));
      expect(find.text('Learning \u00b7 3 of 7'), findsOneWidget);
      expect(find.text("scored from what's there"), findsOneWidget);
      expect(find.text('9 of 9'), findsNothing);
      expect(find.text('52 ms'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a row without a served state draws no caption', (
      tester,
    ) async {
      await _pump(
        tester,
        RecoveryContributorsFixture.withoutEffect(),
        mode: mode,
      );

      expect(find.text('Helping'), findsNWidgets(3));
      expect(find.text('Your normal'), findsNWidgets(4));
      expect(tester.takeException(), isNull);
    });

    testWidgets('a contributor opens over its seven nights and usual band', (
      tester,
    ) async {
      await _pump(
        tester,
        RecoveryContributorsFixture.nine(note: 'right in your normal'),
        mode: mode,
      );
      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();

      expect(find.text('HRV'), findsOneWidget);
      expect(find.text('HRV \u00b7 LAST NIGHT'), findsOneWidget);
      expect(find.text('52'), findsOneWidget);
      expect(find.text('ms'), findsOneWidget);
      expect(find.text('Helping'), findsOneWidget);
      expect(find.text('LAST 7 NIGHTS'), findsOneWidget);
      expect(find.text('Normal 44\u201368'), findsOneWidget);
      expect(find.text('Tu'), findsOneWidget);
      expect(find.text('Mo'), findsOneWidget);
      expect(find.text('Resting HR'), findsOneWidget);
      expect(find.text('54 bpm'), findsOneWidget);
      expect(find.text('Sleep'), findsOneWidget);
      expect(find.text('86'), findsOneWidget);
      expect(find.text('right in your normal'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('every detail hero prints the list text for its row', (
      tester,
    ) async {
      await _pump(tester, RecoveryContributorsFixture.nine(), mode: mode);

      for (final (row, number, unit, effect) in [
        ("Last night's sleep", '7h 46m', '', 'Helping'),
        ('Heart settled', '23:34', '', 'Helping'),
        ('Blood oxygen', '97', '%', 'Your normal'),
        ('Skin temp', '+0.1', '\u00b0', 'Your normal'),
      ]) {
        final listText = '$number$unit';
        expect(find.text(listText), findsOneWidget, reason: row);
        expect(find.text(effect), findsWidgets, reason: row);

        await tester.tap(find.text(row));
        await tester.pumpAndSettle();

        expect(find.text(number), findsOneWidget, reason: row);
        if (unit.isNotEmpty) {
          expect(find.text(unit), findsOneWidget, reason: row);
        }
        expect(
          find.text('$number$unit'),
          unit.isEmpty ? findsOneWidget : findsNothing,
          reason: row,
        );
        expect(find.text(effect), findsOneWidget, reason: row);
        expect(tester.takeException(), isNull, reason: row);

        Get.find<RecoveryContributorsController>().closeDetail();
        await tester.pumpAndSettle();
      }
    });

    testWidgets('an online server failure does not blame the connection', (
      tester,
    ) async {
      await _pump(tester, RecoveryContributorsFixture.failed(), mode: mode);

      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsOneWidget);
      expect(find.text('check your connection'), findsNothing);
    });

    testWidgets('offline failure blames the connection', (tester) async {
      final fixture = RecoveryContributorsFixture.failed();
      fixture.connectivity.offline.value = true;
      await _pump(tester, fixture, mode: mode);

      expect(find.text('check your connection'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsNothing);
    });

    testWidgets('loading draws the two skeletons', (tester) async {
      await _pump(tester, RecoveryContributorsFixture.loading(), mode: mode);

      expect(find.text('Contributors'), findsOneWidget);
      expect(find.text('78'), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('failed draws the banner, empty score and note', (
      tester,
    ) async {
      await _pump(tester, RecoveryContributorsFixture.failed(), mode: mode);

      expect(find.text("Couldn't load"), findsOneWidget);
      expect(find.text('Contributors'), findsNWidgets(2));
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('RECOVERY'), findsOneWidget);
      expect(find.text('Nothing to show.'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsOneWidget);
      expect(find.byIcon(TdIcons.triangleAlert), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('offline shows the saved copy and its time', (tester) async {
      await _pump(tester, RecoveryContributorsFixture.offline(), mode: mode);

      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Saved copy \u00b7 09:02'), findsOneWidget);
      expect(find.text('saved copy'), findsOneWidget);
      expect(find.text('78'), findsOneWidget);
      expect(find.text('9 of 9'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a failed usual-band read hides the band but keeps the page', (
      tester,
    ) async {
      await _pump(tester, RecoveryContributorsFixture.normalFail(), mode: mode);
      await tester.tap(find.text('HRV'));
      await tester.pumpAndSettle();

      expect(find.text('HRV \u00b7 LAST NIGHT'), findsOneWidget);
      expect(find.text('Normal 44\u201368'), findsNothing);
      expect(find.text('52'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
