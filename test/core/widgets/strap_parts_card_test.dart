// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/strap_parts_card.dart';
import 'package:heliolytics/data/models/strap_readiness.dart';

import '../support/component_harness.dart';

const StrapReadiness _full = StrapReadiness(
  dayKey: '2026-12-24',
  score: 87,
  sleepHrvMs: 61,
  sleepRhrBpm: 53,
  components: StrapReadinessComponents(
    hrv: 78,
    skinTemp: 99,
    restingHr: 90,
    breathing: 100,
  ),
);

const StrapReadiness _partly = StrapReadiness(
  dayKey: '2026-12-24',
  score: 87,
  components: StrapReadinessComponents(hrv: 78),
);

void main() {
  setUpAll(loadOpenPencilFonts);

  Future<void> pump(
    WidgetTester tester,
    StrapReadiness readiness,
    TdMode mode,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 1200);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: themed(
            mode,
            TdDayState.on,
            SingleChildScrollView(
              child: StrapPartsCard(readiness: readiness),
            ),
          ),
        ),
      ),
    );
  }

  List<double?> bars(WidgetTester tester) => [
    for (final bar in tester.widgetList<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    ))
      bar.value,
  ];

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: four parts at 2x on 360 dp', (
      tester,
    ) async {
      await pump(tester, _full, mode);

      expect(find.text('CONTRIBUTORS'), findsOneWidget);
      expect(find.text('87'), findsNothing);
      expect(find.text('Sleep HRV 61 ms · RHR 53'), findsOneWidget);
      expect(bars(tester), [0.78, 0.99, 0.9, 1.0]);
      expect(tester.takeException(), isNull);
    });

    testWidgets('${mode.name}: a part the strap left out shows a dash', (
      tester,
    ) async {
      await pump(tester, _partly, mode);

      expect(find.text('—'), findsNWidgets(3));
      expect(bars(tester), [0.78, 0.0, 0.0, 0.0]);
      expect(find.textContaining('RHR '), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
