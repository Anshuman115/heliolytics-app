// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/band_alert_patterns/controllers/band_alert_patterns_controller.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../band_alert_patterns_test_support.dart';
import '../band_alert_patterns_view_support.dart';

void main() {
  setUpAll(() async {
    registerPatternFallbacks();
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  group('Y5 WhatsApp pattern', () {
    testWidgets('default shows one pair and the quiet nudge note', (
      tester,
    ) async {
      await pumpPattern(tester, PatternFixture());

      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('0.9'), findsOneWidget);
      expect(find.text('s'), findsOneWidget);
      expect(find.byIcon(TdIcons.bell), findsOneWidget);
      expect(find.text('app buzz'), findsOneWidget);
      expect(find.text('One pair · 0.9 s total'), findsOneWidget);
      expect(find.text('BUZZ TIMELINE'), findsOneWidget);
      expect(find.text('0.9 s · 1 pair'), findsOneWidget);
      expect(find.text('450'), findsOneWidget);
      expect(find.text('900 ms'), findsOneWidget);
      expect(find.text('On'), findsOneWidget);
      expect(find.text('Off'), findsOneWidget);
      expect(find.text('width = ms'), findsOneWidget);
      expect(find.text('EDITABLE PAIRS'), findsOneWidget);
      expect(find.text('10–10000 ms'), findsOneWidget);
      expect(find.text('300'), findsNWidgets(2));
      expect(find.text('600'), findsOneWidget);
      expect(find.text('Add pair'), findsOneWidget);
      expect(find.text('Test now'), findsOneWidget);
      expect(find.text('Reset'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('one quiet nudge'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.text('feel the rhythm'), findsNothing);
    });

    testWidgets('edited shows two pairs and the rhythm note', (tester) async {
      await pumpPattern(tester, PatternFixture(), edit: editWhatsApp);

      expect(find.text('1.3'), findsOneWidget);
      expect(find.text('edited'), findsOneWidget);
      expect(find.byIcon(TdIcons.pencil), findsOneWidget);
      expect(find.text('Two pairs · 1.3 s total'), findsOneWidget);
      expect(find.text('1.3 s · 2 pairs'), findsOneWidget);
      expect(find.text('660'), findsOneWidget);
      expect(find.text('1320 ms'), findsOneWidget);
      expect(find.text('200'), findsNWidgets(2));
      expect(find.text('400'), findsOneWidget);
      expect(find.text('120'), findsNWidgets(2));
      expect(find.text('600'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(4));
      expect(find.text('feel the rhythm'), findsOneWidget);
      expect(find.text('one quiet nudge'), findsNothing);
    });

    testWidgets('invalid shows Fix, the range strip and no save', (
      tester,
    ) async {
      final controller = await pumpPattern(
        tester,
        PatternFixture(),
        edit: invalidWhatsApp,
        dayState: TdDayState.off,
      );

      expect(controller.pageState, PatternPageState.invalid);
      expect(find.text('Fix'), findsOneWidget);
      expect(find.text('invalid'), findsOneWidget);
      expect(find.byIcon(TdIcons.triangleAlert), findsWidgets);
      expect(find.text('One value out of range'), findsOneWidget);
      expect(find.text("Can't save"), findsOneWidget);
      expect(find.text('6500'), findsOneWidget);
      expect(find.text('13000 ms'), findsOneWidget);
      expect(find.text('12000'), findsNWidgets(2));
      expect(find.text('100'), findsOneWidget);
      expect(find.text('10–10000 ms only'), findsOneWidget);
      expect(find.text('one quiet nudge'), findsNothing);
      expect(find.text('feel the rhythm'), findsNothing);
    });

    testWidgets('testing shows Buzzing and the playing head', (tester) async {
      final fixture = PatternFixture()..testBuzzGate = Completer<void>();
      late BandAlertPatternsController controller;
      late Future<void> call;
      await pumpPattern(
        tester,
        fixture,
        edit: (c) {
          controller = c;
          call = c.test();
        },
      );
      expect(controller.pageState, PatternPageState.testing);
      expect(find.text('Buzzing the strap now'), findsOneWidget);
      expect(find.text('playing 1 / 2'), findsOneWidget);
      expect(find.text('testing'), findsOneWidget);
      expect(find.byIcon(TdIcons.loader), findsWidgets);
      expect(find.text('Buzzing'), findsOneWidget);
      expect(find.text('Test now'), findsNothing);
      expect(find.text('feel it'), findsOneWidget);

      // Sent, and the strap still plays: the page says so until it ends.
      fixture.testBuzzGate!.complete();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Buzzing'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      await call;
      await tester.pump();
      expect(find.text('Test now'), findsOneWidget);
    });

    testWidgets('test error shows No buzz and the no reply strip', (
      tester,
    ) async {
      final fixture = PatternFixture()..testBuzzGate = Completer<void>();
      late BandAlertPatternsController controller;
      await pumpPattern(
        tester,
        fixture,
        edit: (c) async {
          controller = c;
          final call = c.test();
          fixture.testBuzzGate!.completeError(StateError('x'));
          await call;
        },
        dayState: TdDayState.off,
      );
      await tester.pump();

      expect(controller.pageState, PatternPageState.testError);
      expect(find.text('No buzz'), findsOneWidget);
      expect(find.text('error'), findsOneWidget);
      expect(find.text('Strap did not reply'), findsOneWidget);
      expect(find.text('Pattern sent, no reply'), findsOneWidget);
      expect(find.text('Test now'), findsOneWidget);
      expect(find.text('try again'), findsOneWidget);
      expect(find.text('feel it'), findsNothing);
    });

    testWidgets('saved shows the stored line and the toast', (tester) async {
      await pumpPattern(tester, PatternFixture());
      final controller = Get.find<BandAlertPatternsController>();
      await controller.save();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(controller.pageState, PatternPageState.saved);
      expect(find.text('saved'), findsOneWidget);
      expect(find.byIcon(TdIcons.check), findsWidgets);
      expect(find.text('WhatsApp pattern stored'), findsOneWidget);
      expect(find.text('Pattern saved'), findsOneWidget);
      expect(find.text('one quiet nudge'), findsNothing);
    });
  });

  group('Y6 Call pattern', () {
    testWidgets('default shows two pairs and repeats while ringing', (
      tester,
    ) async {
      await pumpPattern(
        tester,
        PatternFixture(slot: PatternSlot.call, stored: callDefault()),
      );

      expect(find.text('Calls'), findsOneWidget);
      expect(find.text('3.1'), findsOneWidget);
      expect(find.text('call buzz'), findsOneWidget);
      expect(find.byIcon(TdIcons.phone), findsOneWidget);
      expect(find.text('Two pairs · 3.1 s total'), findsOneWidget);
      expect(find.text('3.1 s · 2 pairs'), findsOneWidget);
      expect(find.text('1550'), findsOneWidget);
      expect(find.text('3100 ms'), findsOneWidget);
      expect(find.text('300'), findsNWidgets(2));
      expect(find.text('200'), findsOneWidget);
      expect(find.text('600'), findsNWidgets(2));
      expect(find.text('2000'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(4));
      expect(find.text('repeats while ringing'), findsOneWidget);
      expect(find.text('a shorter ring'), findsNothing);
    });

    testWidgets('a shorter edited pattern shows a shorter ring', (
      tester,
    ) async {
      await pumpPattern(
        tester,
        PatternFixture(slot: PatternSlot.call, stored: callDefault()),
        edit: editCall,
      );

      expect(find.text('2.4'), findsOneWidget);
      expect(find.text('edited'), findsOneWidget);
      expect(find.text('Three pairs · 2.4 s total'), findsOneWidget);
      expect(find.text('2.4 s · 3 pairs'), findsOneWidget);
      expect(find.text('1200'), findsOneWidget);
      expect(find.text('2400 ms'), findsOneWidget);
      expect(find.text('a shorter ring'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(6));
    });

    testWidgets('a longer edited pattern shows a longer ring', (tester) async {
      await pumpPattern(
        tester,
        PatternFixture(slot: PatternSlot.call, stored: callDefault()),
        edit: (controller) => controller.setStep(3, '3000'),
      );

      expect(find.text('edited'), findsOneWidget);
      expect(find.text('a longer ring'), findsOneWidget);
      expect(find.text('a shorter ring'), findsNothing);
    });

    testWidgets('invalid shows Fix and the range strip', (tester) async {
      final controller = await pumpPattern(
        tester,
        PatternFixture(slot: PatternSlot.call, stored: callDefault()),
        edit: invalidCall,
        dayState: TdDayState.off,
      );

      expect(controller.pageState, PatternPageState.invalid);
      expect(find.text('Fix'), findsOneWidget);
      expect(find.text('One value out of range'), findsOneWidget);
      expect(find.text("Can't save"), findsOneWidget);
      expect(find.text('10550'), findsOneWidget);
      expect(find.text('21100 ms'), findsOneWidget);
      expect(find.text('20000'), findsOneWidget);
      expect(find.text('10–10000 ms only'), findsOneWidget);
      expect(find.text('repeats while ringing'), findsNothing);
    });

    testWidgets('saved shows the call stored line', (tester) async {
      await pumpPattern(
        tester,
        PatternFixture(slot: PatternSlot.call, stored: callDefault()),
      );
      final controller = Get.find<BandAlertPatternsController>();
      await controller.save();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Call pattern stored'), findsOneWidget);
      expect(find.text('Pattern saved'), findsOneWidget);
    });
  });

  group('controls', () {
    testWidgets('Test now sends the draft once while busy', (tester) async {
      final fixture = PatternFixture()..testBuzzGate = Completer<void>();
      await pumpPattern(tester, fixture);

      await tester.tap(find.text('Test now'));
      await tester.pump();
      await tester.tap(find.text('Buzzing'), warnIfMissed: false);
      await tester.pump();

      verify(
        () => fixture.patterns.buzz(
          any(),
          slot: any(named: 'slot'),
          pattern: any(named: 'pattern'),
        ),
      ).called(1);
      fixture.testBuzzGate!.complete();
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
    });

    testWidgets('Save saves once while busy', (tester) async {
      final fixture = PatternFixture()..saveGate = Completer<void>();
      final controller = await pumpPattern(
        tester,
        fixture,
        edit: (c) => c.setStep(1, '400'),
      );

      await tester.tap(find.text('Save'));
      await tester.pump();
      await tester.tap(find.text('Save'), warnIfMissed: false);
      await tester.pump();

      verify(() => fixture.appPatterns.setPattern(any(), any())).called(1);
      expect(controller.saving.value, isTrue);
      fixture.saveGate!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.pageState, PatternPageState.saved);
    });

    testWidgets('Reset returns the draft to the stored pattern', (
      tester,
    ) async {
      await pumpPattern(
        tester,
        PatternFixture(),
        edit: (c) => c.setStep(1, '400'),
      );

      await tester.tap(find.text('Reset'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('0.9'), findsOneWidget);
      expect(find.text('One pair · 0.9 s total'), findsOneWidget);
      expect(
        tester.widget<TextField>(find.byType(TextField).first).controller!.text,
        '300',
      );
    });

    testWidgets('Add pair adds a pair once and the cross removes it', (
      tester,
    ) async {
      final controller = await pumpPattern(tester, PatternFixture());

      await tester.tap(find.text('Add pair'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.pairCount, 2);
      expect(find.byType(TextField), findsNWidgets(4));

      await tester.tap(find.byIcon(TdIcons.x).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(controller.pairCount, 1);
      expect(find.byType(TextField), findsNWidgets(2));
    });

    testWidgets('typing a step updates the draft', (tester) async {
      final controller = await pumpPattern(tester, PatternFixture());

      await tester.enterText(find.byType(TextField).at(1), '400');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(controller.steps, [300, 400]);
      expect(find.text('edited'), findsOneWidget);
      expect(find.text('Two pairs · 0.7 s total'), findsNothing);
      expect(find.text('One pair · 0.7 s total'), findsOneWidget);
    });

    testWidgets('dark mode draws the same default page', (tester) async {
      await pumpPattern(tester, PatternFixture(), mode: TdMode.dark);

      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('0.9'), findsOneWidget);
      expect(find.text('one quiet nudge'), findsOneWidget);
    });
  });

  testWidgets('a failed save says so', (tester) async {
    final fixture = PatternFixture()..saveGate = Completer<void>();
    final controller = await pumpPattern(tester, fixture, edit: editWhatsApp);

    final save = controller.save();
    fixture.saveGate!.completeError(StateError('x'));
    await save;
    await tester.pump();

    expect(find.text("Couldn't save pattern"), findsOneWidget);
  });

  testWidgets('leaving an edited pattern asks first', (tester) async {
    await pumpPattern(tester, PatternFixture(), edit: editWhatsApp);

    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsOneWidget);
  });
}
