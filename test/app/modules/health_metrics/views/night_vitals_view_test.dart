// ignore_for_file: deprecated_member_use


import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/night_vitals.dart';
import 'package:heliolytics/app/modules/health_metrics/controllers/night_vitals_controller.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_copy.dart';
import 'package:heliolytics/app/modules/health_metrics/views/night_vitals_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../health_metrics_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  NightVitalsFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put();
  await _pumpView(tester, mode);
}

Future<void> _pumpView(WidgetTester tester, TdMode mode) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const NightVitalsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('lines draws the low, the two traces and three signals', (
      tester,
    ) async {
      await _pump(tester, NightVitalsFixture.lines(), mode: mode);

      expect(find.text('Night vitals'), findsOneWidget);
      expect(find.text('LOWEST HEART RATE'), findsOneWidget);
      expect(find.text('47'), findsOneWidget);
      expect(find.text('bpm'), findsOneWidget);
      expect(find.text('Avg 54 asleep'), findsOneWidget);
      expect(find.text('Lowest at 03:40'), findsOneWidget);
      expect(find.text('settled early'), findsOneWidget);
      expect(find.text('OVER THE NIGHT'), findsOneWidget);
      expect(find.text('22:58\u201306:44'), findsOneWidget);
      expect(find.text('Heart rate \u00b7 bpm'), findsOneWidget);
      expect(find.text('Breathing \u00b7 rpm'), findsOneWidget);
      expect(find.text('22:58'), findsOneWidget);
      expect(find.text('06:44'), findsOneWidget);
      expect(find.text('Avg HR'), findsOneWidget);
      expect(find.text('54'), findsOneWidget);
      expect(find.text('Breath'), findsOneWidget);
      expect(find.text('14.2'), findsOneWidget);
      expect(find.text('HRV'), findsOneWidget);
      expect(find.text('52'), findsOneWidget);
      expect(find.byIcon(TdIcons.heart), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('no night heart rate names the strap and empties the card', (
      tester,
    ) async {
      await _pump(tester, NightVitalsFixture.noNightHr(), mode: mode);

      expect(find.text('No night heart rate'), findsOneWidget);
      expect(find.text('Strap off or loose'), findsOneWidget);
      expect(find.text('Strap'), findsOneWidget);
      expect(find.byIcon(TdIcons.watch), findsOneWidget);
      expect(find.text('No reading'), findsOneWidget);
      expect(find.text('Nothing asleep'), findsOneWidget);
      expect(find.text('strap was off'), findsOneWidget);
      expect(find.text('No heart data asleep'), findsOneWidget);
      expect(find.text('No breathing line'), findsOneWidget);
      expect(find.text('14.2'), findsNothing);
      expect(find.text('\u2014'), findsNWidgets(3));
      expect(tester.takeException(), isNull);
    });

    testWidgets(
      '${mode.name}: hrv with an empty heart rate line still draws HRV',
      (tester) async {
        final fixture = NightVitalsFixture.noNightHr();
        when(() => fixture.sleep.fetchNightVitals(any())).thenAnswer(
          (_) async => const NightVitals(dayKey: healthDayKey, hrv: 52),
        );
        when(() => fixture.notes.fetchDay(any())).thenAnswer(
          (_) async => healthNotes(null, slot: NightVitalsController.noteSlot),
        );
        final controller = NightVitalsController(
          dayKey: healthDayKey,
          sleep: fixture.sleep,
          notes: fixture.notes,
          connectivity: fixture.connectivity,
        );
        Get.put(controller);
        await controller.load();
        await _pumpView(tester, mode);

        expect(controller.hasNightHr, isFalse);
        expect(find.text('No night heart rate'), findsOneWidget);
        expect(find.text('HRV'), findsOneWidget);
        expect(find.text('52'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('loading draws the three skeletons', (tester) async {
      await _pump(tester, NightVitalsFixture.loading(), mode: mode);

      expect(find.text('Night vitals'), findsOneWidget);
      expect(find.text('47'), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('failed draws the banner, empty score and note', (
      tester,
    ) async {
      await _pump(tester, NightVitalsFixture.failed(), mode: mode);

      expect(find.text("Couldn't load"), findsOneWidget);
      expect(find.text('Night vitals'), findsNWidgets(2));
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('LOWEST HEART RATE'), findsOneWidget);
      expect(find.text('Nothing to show.'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('offline shows the saved copy and its time', (tester) async {
      await _pump(tester, NightVitalsFixture.offline(), mode: mode);

      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Saved copy \u00b7 09:02'), findsOneWidget);
      expect(find.text('saved copy'), findsOneWidget);
      expect(find.text('47'), findsOneWidget);
      expect(find.text('Lowest at 03:40'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an online server failure does not blame the connection', (
      tester,
    ) async {
      await _pump(tester, NightVitalsFixture.failed(), mode: mode);

      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsOneWidget);
      expect(find.text('check your connection'), findsNothing);
    });

    testWidgets('an offline failure blames the connection', (tester) async {
      final fixture = NightVitalsFixture.failed();
      fixture.connectivity.offline.value = true;
      await _pump(tester, fixture, mode: mode);

      expect(find.text('check your connection'), findsOneWidget);
      expect(find.text(HealthMetricsCopy.cloudIsQuiet), findsNothing);
    });
  }
}
