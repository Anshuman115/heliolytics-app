import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/diagnostics_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../diagnostics_test_support.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(MockLink());
    registerFallbackValue(VibrationSlot.appAlerts);
    registerFallbackValue(DiagnosticsController.testPattern);
  });
  tearDown(resetGetx);

  group('session card', () {
    test('reads the battery, the MAC and the last sync time', () async {
      final fixture = DiagnosticsFixture(
        lastFetch: diagnosticsNow.subtract(const Duration(minutes: 12)),
      );
      final controller = await fixture.loaded();

      expect(controller.status.value, isA<Object>());
      expect(controller.batteryPercent.value, 84);
      expect(controller.macTail, 'A3F2');
      expect(controller.minutesSinceSync, 12);
    });

    test('a failed read leaves its value empty and the page usable', () async {
      final fixture = DiagnosticsFixture();
      when(() => fixture.auth.readBattery()).thenThrow(Exception('no strap'));
      final controller = await fixture.loaded();

      expect(controller.batteryPercent.value, isNull);
      expect(controller.macTail, 'A3F2');
      expect(controller.state, DiagnosticsPageState.idle);
    });

    test('a stale set of reads never replaces a newer one', () async {
      final fixture = DiagnosticsFixture();
      final oldBattery = Completer<int?>();
      when(
        () => fixture.auth.readBattery(),
      ).thenAnswer((_) => oldBattery.future);

      final first = fixture.build().loadDetails();
      when(() => fixture.auth.readBattery()).thenAnswer((_) async => 51);
      final controller = fixture.build();
      await controller.loadDetails();
      oldBattery.complete(84);
      await first;

      expect(controller.batteryPercent.value, 51);
    });
  });

  group('find test', () {
    test('idle before it runs', () async {
      final controller = await DiagnosticsFixture().loaded();

      expect(controller.findState.value, isNull);
      expect(controller.state, DiagnosticsPageState.idle);
    });

    test('connecting, buzzing and done follow the strap session', () async {
      final fixture = DiagnosticsFixture();
      final gate = Completer<void>();
      when(
        () => fixture.find.buzz(any(), onBuzzing: any(named: 'onBuzzing')),
      ).thenAnswer((invocation) async {
        final onBuzzing =
            invocation.namedArguments[#onBuzzing] as void Function();
        onBuzzing();
        await gate.future;
      });
      final controller = await fixture.loaded();

      final run = controller.buzzFind();
      await fixture.pump();
      expect(controller.findState.value, DiagnosticsPageState.findBuzzing);
      expect(controller.state, DiagnosticsPageState.findBuzzing);

      gate.complete();
      await run;
      expect(controller.findState.value, DiagnosticsPageState.findDone);
      verify(
        () => fixture.band.withLink<void>(BandSessionOp.motorProof, any()),
      ).called(1);
    });

    test('a send failure is the error state; retry sends again', () async {
      final fixture = DiagnosticsFixture();
      when(
        () => fixture.find.buzz(any(), onBuzzing: any(named: 'onBuzzing')),
      ).thenThrow(Exception('link lost'));
      final controller = await fixture.loaded();

      await controller.buzzFind();

      expect(controller.findState.value, DiagnosticsPageState.findError);
      expect(controller.state, DiagnosticsPageState.findError);

      when(
        () => fixture.find.buzz(any(), onBuzzing: any(named: 'onBuzzing')),
      ).thenAnswer((invocation) async {
        (invocation.namedArguments[#onBuzzing] as void Function())();
      });
      await controller.buzzFind();

      expect(controller.findState.value, DiagnosticsPageState.findDone);
      verify(
        () => fixture.find.buzz(any(), onBuzzing: any(named: 'onBuzzing')),
      ).called(2);
    });

    test('a second tap while one runs shares it', () async {
      final fixture = DiagnosticsFixture();
      final gate = Completer<void>();
      when(
        () => fixture.find.buzz(any(), onBuzzing: any(named: 'onBuzzing')),
      ).thenAnswer((_) => gate.future);
      final controller = await fixture.loaded();

      final first = controller.buzzFind();
      final second = controller.buzzFind();
      await fixture.pump();

      expect(identical(first, second), isTrue);
      verify(
        () => fixture.find.buzz(any(), onBuzzing: any(named: 'onBuzzing')),
      ).called(1);

      gate.complete();
      await first;
    });
  });

  group('pattern test', () {
    test('buzzing then back to no result on success', () async {
      final fixture = DiagnosticsFixture();
      final gate = Completer<void>();
      when(
        () => fixture.patterns.buzz(
          any(),
          slot: any(named: 'slot'),
          pattern: any(named: 'pattern'),
        ),
      ).thenAnswer((_) => gate.future);
      final controller = await fixture.loaded();

      final run = controller.buzzPattern();
      await fixture.pump();
      expect(
        controller.patternState.value,
        DiagnosticsPageState.patternBuzzing,
      );

      gate.complete();
      await run;
      expect(controller.patternState.value, isNull);
      final played =
          verify(
                () => fixture.patterns.buzz(
                  any(),
                  slot: VibrationSlot.appAlerts,
                  pattern: captureAny(named: 'pattern'),
                ),
              ).captured.single
              as VibrationPattern;
      expect(played, DiagnosticsController.testPattern);
    });

    test('a failure is the pattern error state', () async {
      final fixture = DiagnosticsFixture();
      when(
        () => fixture.patterns.buzz(
          any(),
          slot: any(named: 'slot'),
          pattern: any(named: 'pattern'),
        ),
      ).thenThrow(Exception('no reply'));
      final controller = await fixture.loaded();

      await controller.buzzPattern();

      expect(controller.patternState.value, DiagnosticsPageState.patternError);
      expect(controller.state, DiagnosticsPageState.patternError);
    });
  });

  group('dump', () {
    test('connecting then fetching with progress', () async {
      final fixture = DiagnosticsFixture()..dumpGate = Completer();
      final controller = await fixture.loaded();

      final run = controller.startDump();
      await fixture.pump();
      expect(controller.dumpState.value, DiagnosticsPageState.dumpConnecting);
      expect(controller.dumpBusy, isTrue);

      fixture.dumpProgress!(
        progress(typesDone: 60, typesTotal: 255, bytes: 21504, code: '0x3C'),
      );
      expect(controller.dumpState.value, DiagnosticsPageState.dumpFetching);
      expect(controller.dumpTypesDone.value, 60);
      expect(controller.dumpTypesTotal.value, 255);
      expect(controller.dumpCode.value, '0x3C');
      expect(controller.dumpLog.single.text, contains('0x3C'));

      fixture.dumpGate!.complete(dumpResult(typesOffered: 255));
      await run;
      expect(controller.dumpState.value, DiagnosticsPageState.dumpDone);
    });

    test('a clean finish is done and logs the saved file', () async {
      final controller = await DiagnosticsFixture().loaded();

      await controller.startDump();

      expect(controller.dumpState.value, DiagnosticsPageState.dumpDone);
      expect(controller.dumpLog.last.text, 'saved to device');
    });

    test('a stop with types read is partial and keeps the zip', () async {
      final fixture = DiagnosticsFixture();
      fixture.dumpGate = Completer()
        ..complete(
          dumpResult(
            typesRead: 182,
            stop: const DumpStop(DumpStopReason.userStopped, atType: '0x9F'),
          ),
        );
      final controller = await fixture.loaded();

      await controller.startDump();

      expect(controller.dumpState.value, DiagnosticsPageState.dumpPartial);
      expect(controller.dumpResult.value, isNotNull);
      expect(controller.dumpStopReason.value, 'userStopped');
    });

    test('a stop with no type read is the error state', () async {
      final fixture = DiagnosticsFixture();
      fixture.dumpGate = Completer()
        ..complete(
          dumpResult(
            typesRead: 0,
            stop: const DumpStop(DumpStopReason.disconnected),
          ),
        );
      final controller = await fixture.loaded();

      await controller.startDump();

      expect(controller.dumpState.value, DiagnosticsPageState.dumpError);
    });

    test('a thrown error is the error state and keeps the log', () async {
      final fixture = DiagnosticsFixture();
      final controller = await fixture.loaded();
      when(
        () => fixture.dump.run(onProgress: any(named: 'onProgress')),
      ).thenAnswer((_) async {
        throw const BandUnavailable('Strap busy');
      });

      await controller.startDump();

      expect(controller.dumpState.value, DiagnosticsPageState.dumpError);
      expect(controller.dumpStopReason.value, 'Strap busy');
      expect(controller.dumpLog, isNotEmpty);
    });

    test('a second tap while one runs shares it', () async {
      final fixture = DiagnosticsFixture()..dumpGate = Completer();
      final controller = await fixture.loaded();

      final first = controller.startDump();
      final second = controller.startDump();
      await fixture.pump();

      expect(identical(first, second), isTrue);
      verify(
        () => fixture.dump.run(onProgress: any(named: 'onProgress')),
      ).called(1);

      fixture.dumpGate!.complete(dumpResult());
      await first;
    });

    test('progress from a replaced run never lands', () async {
      final fixture = DiagnosticsFixture()..dumpGate = Completer();
      final controller = await fixture.loaded();

      final first = controller.startDump();
      await fixture.pump();
      final staleProgress = fixture.dumpProgress!;

      // A finished run, then a new one; the old run's progress arrives late.
      fixture.dumpGate!.complete(dumpResult());
      await first;
      fixture.dumpGate = Completer();
      final second = controller.startDump();
      await fixture.pump();
      staleProgress(progress(typesDone: 3, typesTotal: 255, code: '0x07'));

      expect(controller.dumpTypesDone.value, isNull);
      expect(controller.dumpState.value, DiagnosticsPageState.dumpConnecting);

      fixture.dumpGate!.complete(dumpResult());
      await second;
    });

    test('stop asks the running dump to stop', () async {
      final fixture = DiagnosticsFixture()..dumpGate = Completer();
      final controller = await fixture.loaded();

      final run = controller.startDump();
      await fixture.pump();
      controller.stopDump();

      verify(() => fixture.dump.stop()).called(1);
      fixture.dumpGate!.complete(dumpResult());
      await run;
    });

    test('a second run clears the first log', () async {
      final controller = await DiagnosticsFixture().loaded();

      await controller.startDump();
      final firstLines = controller.dumpLog.length;
      await controller.startDump();

      expect(firstLines, greaterThan(0));
      expect(controller.dumpLog.length, firstLines);
    });
  });

  group('state priority', () {
    test('a dump result wins over a later find test', () async {
      final controller = await DiagnosticsFixture().loaded();

      await controller.startDump();
      await controller.buzzFind();

      expect(controller.findState.value, DiagnosticsPageState.findDone);
      expect(controller.state, DiagnosticsPageState.dumpDone);
    });
  });
}
