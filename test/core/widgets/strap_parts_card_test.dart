// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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
    TdMode mode, {
    double width = 360,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 1200);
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
      expect(find.text('78/100'), findsOneWidget);
      expect(
        find.text('Strap measured · HRV 61 ms · RHR 53 bpm'),
        findsOneWidget,
      );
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
      expect(find.textContaining('measured'), findsNothing);
      expect(find.bySemanticsLabel('Skin temp, not recorded'), findsOneWidget);
      expect(find.bySemanticsLabel('HRV, score 78 out of 100'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('no label breaks inside a word at 2x on a 320 dp page', (
    tester,
  ) async {
    // The page's side padding leaves the card 288 dp.
    await pump(tester, _full, TdMode.light, width: 288);

    for (final label in ['HRV', 'Skin temp', 'Resting HR', 'Breathing']) {
      final text = tester.renderObject<RenderParagraph>(find.text(label));
      expect(
        text.size.width,
        greaterThanOrEqualTo(text.getMinIntrinsicWidth(double.infinity)),
        reason: label,
      );
    }
    expect(
      tester.getRect(find.text('100/100')).top,
      greaterThanOrEqualTo(tester.getRect(find.text('Breathing')).bottom),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('a bar moves only between two known scores of one day', (
    tester,
  ) async {
    await pump(tester, _partly, TdMode.light);
    await pump(tester, _full, TdMode.light);
    expect(bars(tester), [0.78, 0.99, 0.9, 1.0]);

    await pump(
      tester,
      const StrapReadiness(
        dayKey: '2026-12-24',
        score: 60,
        components: StrapReadinessComponents(
          hrv: 38,
          skinTemp: 99,
          restingHr: 90,
          breathing: 100,
        ),
      ),
      TdMode.light,
    );
    await tester.pump(const Duration(milliseconds: 60));
    expect(bars(tester).first, inExclusiveRange(0.38, 0.78));
    await tester.pump(const Duration(milliseconds: 200));
    expect(bars(tester).first, 0.38);
  });
}
