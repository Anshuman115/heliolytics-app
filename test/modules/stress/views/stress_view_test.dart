// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/stress/controllers/stress_controller.dart';
import 'package:heliolytics/modules/stress/views/stress_loading.dart';
import 'package:heliolytics/modules/stress/views/stress_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../stress_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  StressFixture fixture, {
  TdMode mode = TdMode.light,
  TdDayState dayState = TdDayState.on,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themeWithoutMaterial(mode, dayState, const StressView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('calm shows the low hero, chart and both zone splits', (
      tester,
    ) async {
      await _pump(tester, StressFixture.calm(), mode: mode);

      expect(find.text('Stress'), findsOneWidget);
      expect(find.text('Mon 30 Nov \u00b7 84%'), findsOneWidget);
      expect(find.text('STRESS'), findsOneWidget);
      expect(find.text('LATEST \u00b7 22:40'), findsOneWidget);
      expect(find.text('32'), findsOneWidget);
      expect(find.text('Low'), findsNWidgets(3));
      expect(find.text('Medium'), findsNWidgets(2));
      expect(find.text('High'), findsNWidgets(2));
      expect(find.byIcon(TdIcons.waves), findsOneWidget);
      expect(find.byIcon(TdIcons.flame), findsNothing);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('40'), findsOneWidget);
      expect(find.text('80'), findsOneWidget);
      expect(find.text('100'), findsOneWidget);
      expect(find.text('TODAY'), findsOneWidget);
      expect(find.text('calm day'), findsOneWidget);
      expect(find.text('During sleep'), findsOneWidget);
      expect(find.text('See trends'), findsOneWidget);
      expect(find.text('92%'), findsOneWidget);
      expect(find.text('8%'), findsOneWidget);
      expect(find.text('0%'), findsOneWidget);
      expect(find.text('Stress during sleep.'), findsOneWidget);
      expect(find.text('Whole day'), findsOneWidget);
      expect(find.text('5h'), findsOneWidget);
      expect(find.text('214m'), findsOneWidget);
      expect(find.text('96m'), findsOneWidget);
      expect(find.text('12m'), findsOneWidget);
      expect(find.text('Includes sleep and activities.'), findsOneWidget);
    });

    testWidgets('a calm day without a served note draws no note', (
      tester,
    ) async {
      await _pump(tester, StressFixture.calm(note: null), mode: mode);

      expect(find.text('32'), findsOneWidget);
      expect(find.text('calm day'), findsNothing);
      expect(find.text('ease off'), findsNothing);
    });

    testWidgets('high shows the high hero and its day note', (tester) async {
      await _pump(tester, StressFixture.high(), mode: mode);

      expect(find.text('85'), findsOneWidget);
      expect(find.text('High'), findsNWidgets(3));
      expect(find.text('Low'), findsNWidgets(2));
      expect(find.text('Medium'), findsNWidgets(2));
      expect(find.byIcon(TdIcons.flame), findsOneWidget);
      expect(find.byIcon(TdIcons.waves), findsNothing);
      expect(find.text('ease off'), findsOneWidget);
      expect(find.text('58%'), findsOneWidget);
      expect(find.text('34%'), findsOneWidget);
      expect(find.text('8%'), findsOneWidget);
      expect(find.text('82m'), findsOneWidget);
      expect(find.text('188m'), findsOneWidget);
      expect(find.text('96m'), findsOneWidget);
      expect(find.text('6h'), findsOneWidget);
    });

    testWidgets('medium shows the medium hero and no day note', (tester) async {
      await _pump(tester, StressFixture.medium(), mode: mode);

      expect(find.text('55'), findsOneWidget);
      expect(find.text('Medium'), findsNWidgets(3));
      expect(find.byIcon(TdIcons.waves), findsOneWidget);
      expect(find.byIcon(TdIcons.flame), findsNothing);
      expect(find.text('calm day'), findsNothing);
      expect(find.text('ease off'), findsNothing);
      expect(find.text('no sleep split'), findsNothing);
      expect(find.text('70%'), findsOneWidget);
      expect(find.text('26%'), findsOneWidget);
      expect(find.text('4%'), findsOneWidget);
      expect(find.text('150m'), findsOneWidget);
      expect(find.text('160m'), findsOneWidget);
      expect(find.text('30m'), findsOneWidget);
      expect(find.text('6h'), findsOneWidget);
    });

    testWidgets('a day without sleep stress names the missing split', (
      tester,
    ) async {
      await _pump(tester, StressFixture.noSleepStress(), mode: mode);

      expect(find.text('no sleep split'), findsOneWidget);
      expect(find.text('calm day'), findsNothing);
      expect(find.text('No sleep readings'), findsOneWidget);
      expect(find.text('See trends'), findsNothing);
      expect(find.text('Stress during sleep.'), findsNothing);
      expect(find.text('5h'), findsOneWidget);
    });

    testWidgets('one reading hides the chart and counts the zones', (
      tester,
    ) async {
      await _pump(tester, StressFixture.oneSample(), mode: mode);

      expect(find.text('Chart needs 2 readings'), findsOneWidget);
      expect(find.text('1 reading'), findsOneWidget);
      expect(find.text('No sleep readings'), findsOneWidget);
      expect(find.text('See trends'), findsNothing);
      expect(find.text('\u2014'), findsNWidgets(2));
      expect(find.text('00'), findsNothing);
      expect(find.text('06'), findsNothing);
    });

    testWidgets('loading shows the skeleton under the header', (tester) async {
      await _pump(tester, StressFixture.loading(), mode: mode);

      expect(find.text('Stress'), findsOneWidget);
      expect(find.text('Mon 30 Nov \u00b7 84%'), findsOneWidget);
      expect(find.byType(StressLoading), findsOneWidget);
      expect(find.text('Could not load'), findsNothing);
      expect(find.text('No stress data'), findsNothing);
    });

    testWidgets('the failed load shows the retry card and Retry reloads', (
      tester,
    ) async {
      final fixture = StressFixture.failed();
      await _pump(tester, fixture, mode: mode, dayState: TdDayState.off);

      expect(find.text('Stress'), findsOneWidget);
      expect(find.text('Could not load'), findsOneWidget);
      expect(find.text("Stress data didn't arrive."), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      verify(() => fixture.trends.stressDay(stressDayKey)).called(2);
    });

    testWidgets('a day with nothing shows the sync card and Sync now loads', (
      tester,
    ) async {
      final fixture = StressFixture.noData();
      await _pump(tester, fixture, mode: mode);

      expect(find.text('No stress data'), findsOneWidget);
      expect(find.text('Nothing recorded on 30 Nov.'), findsOneWidget);
      expect(find.text('Sync now'), findsOneWidget);

      await tester.tap(find.text('Sync now'));
      await tester.pumpAndSettle();

      verify(() => fixture.sync.manualSync()).called(1);
      verify(() => fixture.trends.stressDay(stressDayKey)).called(2);
    });
  }

  for (final value in [0, 9, 39, 40, 49, 79, 80, 99, 100]) {
    testWidgets('the hero row fits 360 dp at $value', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 780);
      addTearDown(tester.view.reset);
      StressFixture.latest(value).put();
      await tester.pumpWidget(
        MaterialApp(
          home: themeWithoutMaterial(
            TdMode.light,
            TdDayState.on,
            const StressView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('$value'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the info button opens the scale sheet and Got it closes it', (
    tester,
  ) async {
    await _pump(tester, StressFixture.calm());

    expect(find.text('Stress scale'), findsNothing);

    await tester.tap(find.byIcon(TdIcons.info));
    await tester.pumpAndSettle();

    expect(find.text('Stress scale'), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('Stress scale')),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text('Lower is calmer.'), findsOneWidget);
    expect(find.text('0-40'), findsOneWidget);
    expect(find.text('40-80'), findsOneWidget);
    expect(find.text('80-100'), findsOneWidget);
    expect(find.text('Got it'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    expect(find.text('Stress scale'), findsNothing);
    expect(find.text('TODAY'), findsOneWidget);
  });

  testWidgets('the scrim closes the sheet', (tester) async {
    await _pump(tester, StressFixture.calm());

    await tester.tap(find.byIcon(TdIcons.info));
    await tester.pumpAndSettle();
    expect(find.text('Stress scale'), findsOneWidget);

    await tester.tapAt(const Offset(180, 100));
    await tester.pumpAndSettle();

    expect(find.text('Stress scale'), findsNothing);
  });

  testWidgets('Sync now is busy at once and ignores a second tap', (
    tester,
  ) async {
    final fixture = StressFixture.noData();
    await _pump(tester, fixture);
    final running = Completer<SyncRunOutcome>();
    when(() => fixture.sync.manualSync()).thenAnswer((_) => running.future);

    await tester.tap(find.text('Sync now'));
    await tester.pump();
    await tester.tap(find.text('Syncing'));
    await tester.pump();

    verify(() => fixture.sync.manualSync()).called(1);
    running.complete(const SyncFailed('Strap not found'));
    await tester.pumpAndSettle();
    expect(find.text('Strap not found'), findsOneWidget);
  });

  testWidgets('a note that arrives after the page is drawn shows', (
    tester,
  ) async {
    await _pump(tester, StressFixture.calm(note: null));
    expect(find.text('calm day'), findsNothing);

    Get.find<StressController>().dayNotes.value = stressNotes('calm day');
    await tester.pump();

    expect(find.text('calm day'), findsOneWidget);
  });
}
