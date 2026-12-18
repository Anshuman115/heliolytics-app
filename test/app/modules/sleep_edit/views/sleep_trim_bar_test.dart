// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/sleep_times.dart';
import 'package:heliolytics/app/modules/sleep_edit/controllers/adjust_sleep_controller.dart';
import 'package:heliolytics/app/modules/sleep_edit/views/sleep_trim_bar.dart';

import '../../../core/support/component_harness.dart';
import '../sleep_edit_test_support.dart';

/// The bar's drawn width. The night's padded axis runs 706 minutes across it,
/// so one pixel is 2.2 minutes.
const double _barWidth = 320;

/// Where the strap night's two grips centre, from the bar's left edge: the bed
/// handle at 17 % of the axis and the wake handle at 83 %, each inside the
/// width less the 20 px grip.
const double _bedX = 61;
const double _wakeX = 259;

/// Midway down the 168 px bar.
const double _midY = 84;

void main() {
  setUpAll(loadOpenPencilFonts);
  setUpAll(registerSleepEditFallbacks);

  late MockSleepService sleep;
  late MockNotesService notes;
  late MockMetricSeriesService series;

  setUp(() {
    sleep = MockSleepService();
    notes = MockNotesService();
    series = MockMetricSeriesService();
    when(() => notes.fetchDay(any())).thenAnswer((_) async => sleepEditNotes());
    when(
      () => series.fetchHeartRateForDay(any()),
    ).thenAnswer((_) async => const <HeartRateSample>[]);
  });

  Future<AdjustSleepController> pumpBar(
    WidgetTester tester, {
    SleepTimes? session,
  }) async {
    when(
      () => sleep.fetchTimes(sleepEditId),
    ).thenAnswer((_) async => session ?? nightTimes());
    final controller = AdjustSleepController(
      sleepId: sleepEditId,
      sleep: sleep,
      notes: notes,
      series: series,
    );
    await controller.load();
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          Center(
            child: SizedBox(
              width: _barWidth,
              child: SleepTrimBar(controller: controller),
            ),
          ),
        ),
      ),
    );
    return controller;
  }

  Offset at(WidgetTester tester, double x, [double y = _midY]) =>
      tester.getTopLeft(find.byType(SleepTrimBar)) + Offset(x, y);

  test('the strap night puts the grips where the tests aim', () async {
    when(
      () => sleep.fetchTimes(sleepEditId),
    ).thenAnswer((_) async => nightTimes());
    final controller = AdjustSleepController(
      sleepId: sleepEditId,
      sleep: sleep,
      notes: notes,
      series: series,
    );
    await controller.load();

    final span = controller.axisEndMin! - controller.axisStartMin!;
    expect(span, 706);
    expect(
      (controller.startMin - controller.axisStartMin!) / span,
      closeTo(0.17, 0.001),
    );
    expect(
      (controller.endMin - controller.axisStartMin!) / span,
      closeTo(0.83, 0.001),
    );
  });

  testWidgets('dragging the bed grip moves the bed by the padded axis span in '
      'five minute steps', (tester) async {
    final controller = await pumpBar(tester);

    await tester.dragFrom(at(tester, _bedX), const Offset(40, 0));
    await tester.pump();

    // 40 px of a 320 px bar over 706 minutes is 88 minutes: 17.6 steps, 18.
    expect(controller.startMin, 22 * 60 + 58 + 90);
    expect((controller.startMin - controller.strapStartMin!) % 5, 0);
    expect(controller.endMin, controller.strapEndMin);
  });

  testWidgets('a bed drag across midnight keeps one running axis', (
    tester,
  ) async {
    final controller = await pumpBar(tester);

    await tester.dragFrom(at(tester, _bedX), const Offset(40, 0));
    await tester.pump();

    expect(controller.startMin, greaterThan(24 * 60));
    expect(controller.startClockMin, 28);
    expect(controller.durationMin, controller.endMin - controller.startMin);
    expect(controller.invalid, isFalse);
  });

  testWidgets('a wake drag back across midnight lands on the evening clock', (
    tester,
  ) async {
    final controller = await pumpBar(tester);
    expect(controller.endMin, greaterThan(24 * 60));

    await tester.dragFrom(at(tester, _wakeX), const Offset(-190, 0));
    await tester.pump();

    // -190 px is -419 minutes: 83.8 steps, 84.
    expect(controller.endMin, 6 * 60 + 44 + 24 * 60 - 420);
    expect(controller.endMin, lessThan(24 * 60));
    expect(controller.endClockMin, 23 * 60 + 44);
    expect(controller.startMin, controller.strapStartMin);
  });

  testWidgets('a drag past the strap times stops at the strap', (tester) async {
    final controller = await pumpBar(tester);

    await tester.dragFrom(at(tester, _wakeX), const Offset(40, 0));
    await tester.pump();

    expect(controller.endMin, controller.strapEndMin);
    expect(controller.edited, isFalse);

    await tester.dragFrom(at(tester, _bedX), const Offset(-40, 0));
    await tester.pump();

    expect(controller.startMin, controller.strapStartMin);
    expect(controller.edited, isFalse);
  });

  testWidgets('dragging the bed grip over the wake grip is the invalid pair', (
    tester,
  ) async {
    final controller = await pumpBar(tester);

    await tester.dragFrom(at(tester, _bedX), const Offset(250, 0));
    await tester.pump();

    expect(controller.startMin, controller.strapEndMin);
    expect(controller.invalid, isTrue);
    expect(controller.pageState, AdjustSleepPageState.invalidTimes);
  });

  testWidgets('a tap on a grip moves nothing', (tester) async {
    final controller = await pumpBar(tester);

    await tester.tapAt(at(tester, _bedX));
    await tester.tapAt(at(tester, _wakeX));
    await tester.pump();

    expect(controller.startMin, controller.strapStartMin);
    expect(controller.endMin, controller.strapEndMin);
    expect(controller.edited, isFalse);
  });

  testWidgets('a drag that starts off the grips moves nothing', (tester) async {
    final controller = await pumpBar(tester);

    await tester.dragFrom(at(tester, 160), const Offset(60, 0));
    await tester.pump();

    expect(controller.startMin, controller.strapStartMin);
    expect(controller.endMin, controller.strapEndMin);
  });

  testWidgets('the grip is grabbed from 24 px either side of its centre', (
    tester,
  ) async {
    final controller = await pumpBar(tester);

    await tester.dragFrom(at(tester, _bedX + 22), const Offset(40, 0));
    await tester.pump();

    expect(controller.startMin, 22 * 60 + 58 + 90);

    final far = await pumpBar(tester);
    await tester.dragFrom(at(tester, _bedX - 30), const Offset(40, 0));
    await tester.pump();

    expect(far.startMin, far.strapStartMin);
  });

  testWidgets('a handle off the strap grid is not snapped by a tap and keeps '
      'its own five minute steps in a drag', (tester) async {
    // 23:10 is 12 minutes after the strap's 22:58, off its five minute steps.
    final controller = await pumpBar(tester, session: trimmedNight);
    expect(controller.startMin - controller.strapStartMin!, 12);
    final centre = _bedX + 12 * (_barWidth - 20) / 706;

    await tester.tapAt(at(tester, centre));
    await tester.pump();
    expect(controller.startMin - controller.strapStartMin!, 12);

    await tester.dragFrom(at(tester, centre), const Offset(30, 0));
    await tester.pump();

    final moved = controller.startMin - controller.strapStartMin!;
    expect(moved, greaterThan(12));
    expect((moved - 12) % 5, 0);
  });

  testWidgets('dragging one grip never moves the other', (tester) async {
    final controller = await pumpBar(tester);

    await tester.dragFrom(at(tester, _wakeX), const Offset(-30, 0));
    await tester.pump();

    expect(controller.endMin, lessThan(controller.strapEndMin!));
    expect(controller.startMin, controller.strapStartMin);
  });

  testWidgets('stacked grips take the direction of the drag', (tester) async {
    final controller = await pumpBar(tester, session: napTimes);
    controller.setStart(controller.endMin);
    await tester.pump();
    expect(controller.startMin, controller.endMin);
    final span = controller.axisEndMin! - controller.axisStartMin!;
    final share = (controller.endMin - controller.axisStartMin!) / span;
    final stackedX = (_barWidth - 20) * share + 10;

    await tester.dragFrom(at(tester, stackedX), const Offset(-40, 0));
    await tester.pump();

    expect(controller.startMin, lessThan(controller.endMin));
    expect(controller.endMin, controller.strapEndMin);
  });

  testWidgets('the grips stay still while a save is in flight', (tester) async {
    final controller = await pumpBar(tester);
    controller.setStart(23 * 60 + 10);
    final pending = Completer<SleepTimes>();
    when(
      () => sleep.saveTimes(sleepEditId, any()),
    ).thenAnswer((_) => pending.future);
    final save = controller.save();
    await tester.pump();
    expect(controller.saving.value, isTrue);

    await tester.dragFrom(
      at(tester, _bedX + 12 * (_barWidth - 20) / 706),
      const Offset(60, 0),
    );
    await tester.pump();
    expect(controller.startMin, 23 * 60 + 10);

    pending.complete(trimmedNight);
    await save;
    await tester.pump();
    expect(controller.saving.value, isFalse);
  });
}
