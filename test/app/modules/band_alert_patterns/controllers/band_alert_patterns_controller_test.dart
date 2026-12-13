import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/band_alert_patterns/controllers/band_alert_patterns_controller.dart';

import '../../../../support/getx_test_helpers.dart';
import '../band_alert_patterns_test_support.dart';

void main() {
  setUpAll(registerPatternFallbacks);
  tearDown(resetGetx);

  group('pageState', () {
    test('the stored pattern is the default state', () async {
      final controller = await PatternFixture().put();

      expect(controller.pageState, PatternPageState.defaultState);
      expect(controller.pairCount, 1);
      expect(controller.totalMs, 900);
    });

    test('a changed step is edited', () async {
      final controller = await PatternFixture().put();
      controller.setStep(1, '400');

      expect(controller.pageState, PatternPageState.edited);
      expect(controller.totalMs, 700);
    });

    test('a value out of range is invalid', () async {
      final controller = await PatternFixture().put();
      controller.setStep(0, '12000');

      expect(controller.canSave, isFalse);
      expect(controller.pageState, PatternPageState.invalid);
    });

    test('an empty step is invalid', () async {
      final controller = await PatternFixture().put();
      controller.setStep(0, '');

      expect(controller.pageState, PatternPageState.invalid);
    });

    test('testing wins over edited', () async {
      final fixture = PatternFixture()..testBuzzGate = Completer<void>();
      final controller = await fixture.put();
      controller.setStep(1, '400');

      final call = controller.test();
      expect(controller.pageState, PatternPageState.testing);

      fixture.testBuzzGate!.complete();
      await call;
    });

    test('a failed test is the test error state', () async {
      final fixture = PatternFixture()..testBuzzGate = Completer<void>();
      final controller = await fixture.put();

      final call = controller.test();
      fixture.testBuzzGate!.completeError(StateError('x'));
      await call;

      expect(controller.pageState, PatternPageState.testError);
      expect(
        controller.draft.value.pattern,
        VibrationSlot.appAlerts.defaultPattern,
      );
    });

    test('a saved pattern is the saved state until the next edit', () async {
      final controller = await PatternFixture().put();
      controller.setStep(1, '400');

      await controller.save();
      expect(controller.pageState, PatternPageState.saved);

      controller.setStep(1, '500');
      expect(controller.pageState, PatternPageState.edited);
    });

    test('the call row reads the call pattern', () async {
      final controller = await PatternFixture(
        slot: PatternSlot.call,
        stored: VibrationSlot.incomingCall.defaultPattern,
      ).put();

      expect(controller.pageState, PatternPageState.defaultState);
      expect(controller.pairCount, 2);
      expect(controller.totalMs, 3100);
    });
  });

  group('load', () {
    test('reads the stored pattern into the draft', () async {
      final saved = VibrationPattern.tryFrom(const [100, 200, 300, 400])!;
      final controller = await PatternFixture(stored: saved).put();

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.steps, [100, 200, 300, 400]);
    });

    test('reset returns to the stored pattern', () async {
      final controller = await PatternFixture().put();
      controller
        ..setStep(0, '500')
        ..addPair();

      controller.reset();

      expect(controller.pageState, PatternPageState.defaultState);
      expect(controller.pairCount, 1);
    });

    test('a stale load does not replace a newer one', () async {
      final fixture = PatternFixture()..loadGate = Completer<void>();
      final controller = await fixture.put();
      await pumpEventQueue();
      // A second load starts before the first read finishes; the first
      // generation must not write its draft over the newer one.
      final first = controller.load();
      fixture.loadGate!.complete();
      final second = controller.load();
      await Future.wait([first, second]);

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.steps, [300, 600]);
    });

    test('a failed read keeps the draft and reports failed', () async {
      final fixture = PatternFixture()
        ..loadGate = (Completer<void>()..completeError(StateError('x')));
      final controller = await fixture.put();
      await pumpEventQueue();

      expect(controller.status.value, LoadStatus.failed);
      expect(controller.steps, isEmpty);

      fixture.loadGate = null;
      await controller.load();
      expect(controller.status.value, LoadStatus.ready);
      expect(controller.steps, [300, 600]);
    });
  });

  group('save', () {
    test('the app row saves the WhatsApp pattern', () async {
      final fixture = PatternFixture();
      final controller = await fixture.put();
      controller.setStep(1, '400');

      await controller.save();

      final saved = verify(
        () => fixture.appPatterns.setPattern(captureAny(), captureAny()),
      ).captured;
      expect(saved.first, BandAlertPatternsController.whatsAppPackage);
      expect((saved.last as VibrationPattern).onOffMs, [300, 400]);
    });

    test('the call row saves the call pattern', () async {
      final fixture = PatternFixture(slot: PatternSlot.call);
      final controller = await fixture.put();
      controller.setStep(3, '1000');

      await controller.save();

      final saved =
          verify(
                () => fixture.callPattern.setPattern(captureAny()),
              ).captured.single
              as VibrationPattern;
      expect(saved.onOffMs, [300, 200, 600, 1000]);
    });

    test('a second tap while saving does not send twice', () async {
      final fixture = PatternFixture()..saveGate = Completer<void>();
      final controller = await fixture.put();
      controller.setStep(1, '400');

      final first = controller.save();
      final second = controller.save();
      fixture.saveGate!.complete();
      await Future.wait([first, second]);

      verify(() => fixture.appPatterns.setPattern(any(), any())).called(1);
    });

    test('an invalid draft is not saved', () async {
      final fixture = PatternFixture();
      final controller = await fixture.put();
      controller.setStep(0, '12000');

      await controller.save();

      verifyNever(() => fixture.appPatterns.setPattern(any(), any()));
    });

    test('a failed save keeps the stored pattern and the draft', () async {
      final fixture = PatternFixture()..saveGate = Completer<void>();
      final controller = await fixture.put();
      controller.setStep(1, '400');

      final call = controller.save();
      fixture.saveGate!.completeError(StateError('x'));
      await call;

      expect(controller.saving.value, isFalse);
      expect(controller.saved.value, isFalse);
      expect(controller.steps, [300, 400]);
      expect(controller.pageState, PatternPageState.edited);
    });
  });

  group('test', () {
    test('plays the draft on the strap on a motor proof lease', () async {
      final fixture = PatternFixture();
      final controller = await fixture.put();
      controller.setStep(1, '400');

      await controller.test();

      verify(
        () => fixture.band.withLink<void>(BandSessionOp.motorProof, any()),
      ).called(1);
      final played =
          verify(
                () => fixture.patterns.buzz(
                  any(),
                  slot: VibrationSlot.appAlerts,
                  pattern: captureAny(named: 'pattern'),
                ),
              ).captured.single
              as VibrationPattern;
      expect(played.onOffMs, [300, 400]);
      expect(controller.pageState, PatternPageState.edited);
    });

    test('the buzz pattern is the typed steps', () async {
      final controller = await PatternFixture().put();
      controller.setStep(1, '400');

      expect(controller.buzzPattern!.onOffMs, [300, 400]);
    });

    test('the call row tests on the call slot', () async {
      final fixture = PatternFixture(slot: PatternSlot.call);
      final controller = await fixture.put();

      await controller.test();

      verify(
        () => fixture.patterns.buzz(
          any(),
          slot: VibrationSlot.incomingCall,
          pattern: any(named: 'pattern'),
        ),
      ).called(1);
    });

    test('a second tap while testing does not send twice', () async {
      final fixture = PatternFixture()..testBuzzGate = Completer<void>();
      final controller = await fixture.put();

      final first = controller.test();
      final second = controller.test();
      fixture.testBuzzGate!.complete();
      await Future.wait([first, second]);

      verify(
        () => fixture.patterns.buzz(
          any(),
          slot: any(named: 'slot'),
          pattern: any(named: 'pattern'),
        ),
      ).called(1);
    });

    test('an invalid draft is not sent', () async {
      final fixture = PatternFixture();
      final controller = await fixture.put();
      controller.setStep(1, '');

      await controller.test();

      verifyNever(() => fixture.band.withLink<void>(any(), any()));
    });
  });
}
