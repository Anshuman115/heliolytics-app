// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/diagnostics/controllers/diagnostics_controller.dart';
import 'package:heliolytics/modules/diagnostics/views/diagnostics_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../diagnostics_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  DiagnosticsController controller, {
  TdMode mode = TdMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const DiagnosticsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<DiagnosticsController> _idle(
  WidgetTester tester, {
  DateTime? lastFetch,
}) async {
  return (await tester.runAsync(
    () => DiagnosticsFixture(lastFetch: lastFetch).loaded(),
  ))!;
}

void main() {
  setUpAll(() {
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(MockLink());
    registerFallbackValue(VibrationSlot.appAlerts);
    registerFallbackValue(DiagnosticsController.testPattern);
  });
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('idle shows tools, dump and session card', (tester) async {
      final controller = await _idle(
        tester,
        lastFetch: diagnosticsNow.subtract(const Duration(minutes: 12)),
      );
      await _pump(tester, controller, mode: mode);

      expect(find.text('Diagnostics'), findsOneWidget);
      expect(find.text('Test'), findsOneWidget);
      expect(find.text('3 tools'), findsOneWidget);
      expect(find.text('Buzz or dump the strap'), findsOneWidget);
      expect(find.text('Find strap'), findsOneWidget);
      expect(find.text('0x1a'), findsOneWidget);
      expect(find.text('Ready to buzz'), findsOneWidget);
      expect(find.text('Pattern'), findsOneWidget);
      expect(find.text('18'), findsOneWidget);
      expect(find.text('Ready to send'), findsOneWidget);
      expect(find.text('Raw dump'), findsOneWidget);
      expect(find.text('never'), findsOneWidget);
      expect(find.text('Fetch raw bytes for analysis.'), findsOneWidget);
      expect(find.text('Start dump'), findsOneWidget);
      expect(find.text('Strap linked'), findsOneWidget);
      expect(find.text('84%'), findsOneWidget);
      expect(find.text('Synced 12m ago · ..A3F2'), findsOneWidget);
      expect(find.text('poke with care'), findsOneWidget);
    });

    testWidgets('find error shows the banner and offline session', (
      tester,
    ) async {
      final fixture = DiagnosticsFixture(
        battery: null,
        mac: null,
        linked: false,
      );
      fixture.findFails = true;
      final controller = (await tester.runAsync(() => fixture.loaded()))!;
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.text('Find strap'));
      await tester.pumpAndSettle();

      expect(find.text('No answer'), findsOneWidget);
      expect(find.text('Find-device send failed'), findsOneWidget);
      expect(find.text('Lost'), findsOneWidget);
      expect(find.text('Send failed'), findsOneWidget);
      expect(find.text('Strap offline'), findsOneWidget);
      expect(find.text('Reconnect before testing'), findsOneWidget);
      expect(find.text('try again'), findsOneWidget);
    });

    testWidgets('the session card follows the strap connection', (
      tester,
    ) async {
      final fixture = DiagnosticsFixture(linked: false);
      final controller = (await tester.runAsync(() => fixture.loaded()))!;
      await _pump(tester, controller, mode: mode);
      expect(find.text('Strap offline'), findsOneWidget);
      expect(find.text('Reconnect before testing'), findsOneWidget);

      fixture.snapshotRx.value = const BandSessionSnapshot(
        linkState: BandLinkState.connected,
      );
      controller.batteryPercent.value = 44;
      await tester.pump();

      expect(find.text('Strap linked'), findsOneWidget);
      expect(find.text('44%'), findsOneWidget);
    });

    testWidgets('pattern error shows its banner and cards', (tester) async {
      final fixture = DiagnosticsFixture();
      when(
        () => fixture.patterns.buzz(
          any(),
          slot: any(named: 'slot'),
          pattern: any(named: 'pattern'),
        ),
      ).thenThrow(Exception('no reply'));
      final controller = (await tester.runAsync(() => fixture.loaded()))!;
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.text('Pattern'));
      await tester.pumpAndSettle();

      expect(find.text('Pattern failed'), findsOneWidget);
      expect(find.text('0x0018 may be ignored'), findsOneWidget);
      expect(find.text('No buzz'), findsOneWidget);
      expect(find.text('No reply'), findsOneWidget);
      expect(find.text('find still works'), findsOneWidget);
    });

    testWidgets('dump fetching shows progress and the log pane', (
      tester,
    ) async {
      final fixture = DiagnosticsFixture()..dumpGate = Completer();
      final controller = (await tester.runAsync(() => fixture.loaded()))!;
      await _pump(tester, controller, mode: mode);

      await tester.ensureVisible(find.text('Start dump'));
      await tester.tap(find.text('Start dump'));
      await tester.pump();
      expect(find.text('Connecting…'), findsWidgets);

      fixture.dumpProgress!(
        progress(typesDone: 60, typesTotal: 255, bytes: 21504, code: '0x3C'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(find.text('0x3C'), findsWidgets);
      expect(find.text('60 / 255'), findsWidgets);
      expect(find.text('24%'), findsOneWidget);
      expect(find.textContaining('60/255'), findsOneWidget);
      expect(find.text('Dumping'), findsOneWidget);
      expect(find.text('keep it close'), findsOneWidget);

      fixture.dumpGate!.complete(dumpResult());
      await tester.pumpAndSettle();
    });

    testWidgets('dump done shows stats, buttons and saved note', (
      tester,
    ) async {
      final fixture = DiagnosticsFixture();
      fixture.dumpGate = Completer()
        ..complete(
          dumpResult(typesRead: 214, typesOffered: 255, zipBytes: 88064),
        );
      final controller = (await tester.runAsync(() => fixture.loaded()))!;
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.text('Start dump'));
      await tester.pumpAndSettle();

      expect(find.text('214'), findsWidgets);
      expect(find.text('86 KB'), findsOneWidget);
      expect(find.text('complete'), findsOneWidget);
      expect(find.text('done'), findsOneWidget);
      expect(find.text('Share'), findsOneWidget);
      expect(find.text('Share logs'), findsOneWidget);
      expect(find.text('saved to device'), findsWidgets);
    });

    testWidgets('dump partial shows logs only and one share button', (
      tester,
    ) async {
      final fixture = DiagnosticsFixture();
      fixture.dumpGate = Completer()
        ..complete(
          dumpResult(
            typesRead: 182,
            zipBytes: 75776,
            stop: const DumpStop(DumpStopReason.userStopped, atType: '0x9F'),
          ),
        );
      final controller = (await tester.runAsync(() => fixture.loaded()))!;
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.text('Start dump'));
      await tester.pumpAndSettle();

      expect(find.text('Partial'), findsOneWidget);
      expect(find.text('182'), findsOneWidget);
      expect(find.text('74 KB'), findsOneWidget);
      expect(find.text('logs only'), findsOneWidget);
      expect(find.text('partial'), findsOneWidget);
      expect(find.text('Share logs'), findsOneWidget);
      expect(find.text('Share'), findsNothing);
      expect(find.text('partial is fine'), findsOneWidget);
    });

    testWidgets('dump error shows the reason and start over', (tester) async {
      final fixture = DiagnosticsFixture();
      final controller = (await tester.runAsync(() => fixture.loaded()))!;
      when(
        () => fixture.dump.run(onProgress: any(named: 'onProgress')),
      ).thenAnswer((_) async => throw Exception('Link dropped at 0x3C'));
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.text('Start dump'));
      await tester.pumpAndSettle();

      expect(find.text('Broke'), findsOneWidget);
      expect(find.textContaining('Link dropped at 0x3C'), findsWidgets);
      expect(find.text('Start over'), findsOneWidget);
      expect(find.text('logs kept'), findsOneWidget);
    });

    testWidgets('a second tap on Find while buzzing stops it', (tester) async {
      final fixture = DiagnosticsFixture();
      final controller = (await tester.runAsync(() => fixture.loaded()))!;
      await _pump(tester, controller, mode: mode);

      await tester.tap(find.text('Find strap'));
      await tester.pump();
      await tester.tap(find.text('Find strap'));
      await tester.pump();

      verify(() => fixture.find.start()).called(1);
      verify(() => fixture.find.stop()).called(1);

      await tester.pumpAndSettle();
      expect(find.text('Last buzz just now'), findsOneWidget);
    });

    testWidgets('a second tap on Start dump while dumping does nothing', (
      tester,
    ) async {
      final fixture = DiagnosticsFixture()..dumpGate = Completer();
      final controller = (await tester.runAsync(() => fixture.loaded()))!;
      await _pump(tester, controller, mode: mode);

      await tester.ensureVisible(find.text('Start dump'));
      await tester.tap(find.text('Start dump'));
      await tester.pump();

      // The start button is replaced by the connecting line; a second tap
      // on the card cannot reach a start control.
      expect(find.text('Start dump'), findsNothing);
      expect(find.text('Connecting…'), findsWidgets);

      verify(
        () => fixture.dump.run(onProgress: any(named: 'onProgress')),
      ).called(1);

      fixture.dumpGate!.complete(dumpResult());
      await tester.pumpAndSettle();
    });
  }

  testWidgets('the pills beside a dump run their test', (tester) async {
    final fixture = DiagnosticsFixture()..dumpGate = Completer();
    final controller = (await tester.runAsync(() => fixture.loaded()))!;
    await _pump(tester, controller);
    await tester.ensureVisible(find.text('Start dump'));
    await tester.tap(find.text('Start dump'));
    await tester.pump();
    fixture.dumpGate!.complete(dumpResult());
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Find'));
    await tester.tap(find.text('Find'));
    await tester.pump();
    await tester.pump();

    expect(fixture.findStarts, 1);
    expect(find.text('Stop'), findsOneWidget);
  });
}
