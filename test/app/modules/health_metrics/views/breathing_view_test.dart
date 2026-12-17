// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/breathing_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/breathing_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/breathing_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<BreathingController> _pump(
  WidgetTester tester,
  BreathingFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themeWithoutMaterial(mode, TdDayState.on, const BreathingView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: in band draws the rate, the band and nights', (
      tester,
    ) async {
      await _pump(tester, BreathingFixture.inBand(), mode: mode);

      expect(find.text(BreathingCopy.title), findsWidgets);
      expect(
        DefaultTextStyle.of(
          tester.element(find.text(BreathingCopy.title).last),
        ).style.decoration,
        anyOf(isNull, TextDecoration.none),
      );
      expect(find.text(BreathingCopy.lastNightCaption), findsOneWidget);
      expect(find.text('33 events'), findsOneWidget);
      expect(find.text('4.2'), findsOneWidget);
      expect(find.text(BreathingCopy.unit), findsOneWidget);
      expect(find.text(BreathingCopy.inBandChip), findsOneWidget);
      expect(find.text('a quiet night'), findsOneWidget);
      expect(find.text(BreathingCopy.bandCaption), findsWidgets);
      expect(find.text('2.5\u20135.5 an hour'), findsOneWidget);
      expect(find.text(BreathingCopy.scaleLow), findsOneWidget);
      expect(find.text(BreathingCopy.scaleHigh), findsOneWidget);
      expect(find.text(BreathingCopy.weekCaption), findsOneWidget);
      for (final weekday in const ['Tu', 'We', 'Th', 'Fr', 'Sa', 'Su', 'Mo']) {
        expect(find.text(weekday), findsOneWidget);
      }
    });

    testWidgets('${mode.name}: above band draws the above chip', (
      tester,
    ) async {
      await _pump(tester, BreathingFixture.aboveBand(), mode: mode);

      expect(find.text('47 events'), findsOneWidget);
      expect(find.text('7.8'), findsOneWidget);
      expect(find.text(BreathingCopy.aboveBandChip), findsOneWidget);
      expect(find.text('just one night'), findsOneWidget);
      expect(find.text(BreathingCopy.inBandChip), findsNothing);
    });

    testWidgets('${mode.name}: a night without a band claims no zone', (
      tester,
    ) async {
      await _pump(tester, BreathingFixture.noBand(), mode: mode);

      expect(find.text('0 events'), findsOneWidget);
      expect(find.text(BreathingCopy.inBandChip), findsNothing);
      expect(find.text(BreathingCopy.aboveBandChip), findsNothing);
      expect(find.text('Usual range needs 7 nights'), findsOneWidget);
      expect(find.textContaining('an hour'), findsOneWidget);
      expect(find.textContaining(BreathingCopy.dash), findsNothing);
    });

    testWidgets('${mode.name}: no data draws the pending number', (
      tester,
    ) async {
      await _pump(tester, BreathingFixture.noData(), mode: mode);

      expect(find.text(BreathingCopy.noSummary), findsOneWidget);
      expect(find.text(BreathingCopy.noDataChip), findsOneWidget);
      expect(find.text('wear it tonight'), findsOneWidget);
      expect(find.text('2.5\u20135.5 an hour'), findsOneWidget);
    });

    testWidgets('${mode.name}: the info button opens and closes the sheet', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        BreathingFixture.inBand(),
        mode: mode,
      );

      await tester.tap(find.byIcon(TdIcons.info));
      await tester.pumpAndSettle();

      expect(controller.infoOpen.value, isTrue);
      expect(find.text(BreathingCopy.whatItIs), findsOneWidget);
      expect(find.text(BreathingCopy.whatItIsBody), findsOneWidget);
      expect(find.text(BreathingCopy.bandCaption), findsWidgets);
      expect(find.text(BreathingCopy.bandFrom), findsOneWidget);
      expect(find.text(BreathingCopy.whyItMoves), findsOneWidget);
      expect(find.text(BreathingCopy.whyItMovesBody), findsOneWidget);
      expect(find.text(BreathingCopy.notDiagnosis), findsOneWidget);
      expect(find.text(BreathingCopy.below), findsOneWidget);
      expect(find.text(BreathingCopy.yourBand), findsOneWidget);
      expect(find.text(BreathingCopy.above), findsOneWidget);

      await tester.tap(find.text(BreathingCopy.gotIt));
      await tester.pumpAndSettle();

      expect(controller.infoOpen.value, isFalse);
      expect(find.text(BreathingCopy.whatItIs), findsNothing);
    });

    testWidgets('${mode.name}: loading draws the skeleton cards', (
      tester,
    ) async {
      await _pump(tester, BreathingFixture.loading(), mode: mode);

      expect(find.text(BreathingCopy.title), findsWidgets);
      expect(find.text(BreathingCopy.lastNightCaption), findsNothing);
      expect(find.text(BreathingCopy.inBandChip), findsNothing);
    });

    testWidgets('${mode.name}: failed draws the notice and status card', (
      tester,
    ) async {
      await _pump(tester, BreathingFixture.failed(), mode: mode);

      expect(find.text(BreathingCopy.couldNotLoad), findsOneWidget);
      expect(find.text(BreathingCopy.title), findsWidgets);
      expect(find.text(BreathingCopy.retry), findsOneWidget);
      expect(find.text(BreathingCopy.lastNightCaption), findsOneWidget);
      expect(find.text(BreathingCopy.dash), findsWidgets);
      expect(find.text(BreathingCopy.nothingToShow), findsOneWidget);
      expect(find.text('cloud is quiet'), findsOneWidget);
    });

    testWidgets('${mode.name}: failed offline names the connection', (
      tester,
    ) async {
      await _pump(tester, BreathingFixture.failedOffline(), mode: mode);

      expect(find.text(BreathingCopy.couldNotLoad), findsOneWidget);
      expect(find.text(BreathingCopy.checkConnection), findsOneWidget);
      expect(find.text('cloud is quiet'), findsNothing);
    });

    testWidgets('${mode.name}: offline draws the saved copy banner', (
      tester,
    ) async {
      await _pump(tester, BreathingFixture.offline(), mode: mode);

      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Saved copy \u00b7 21:02'), findsOneWidget);
      expect(find.text('4.2'), findsOneWidget);
      expect(find.text(BreathingCopy.savedCopyNote), findsOneWidget);
      expect(find.text('a quiet night'), findsNothing);
    });
  }
}
