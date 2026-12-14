import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/app/modules/band_alert_patterns/controllers/band_alert_patterns_controller.dart';

mixin _ServiceLifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class MockBandAlertsService extends Mock
    with _ServiceLifecycle
    implements BandAlertsService {}

class MockBandSessionService extends Mock
    with _ServiceLifecycle
    implements BandSessionService {}

class MockVibrationPatternService extends Mock
    implements VibrationPatternService {}

class MockAppPatterns extends Mock implements BandAlertsAppPatterns {}

class MockCallPattern extends Mock implements BandAlertsCallPattern {}

/// One Pattern page fixture: mocked services with live values and the
/// controller under test.
class PatternFixture {
  PatternFixture({
    this.slot = PatternSlot.whatsApp,
    VibrationPattern? stored,
    BandSessionSnapshot link = const BandSessionSnapshot(),
  }) : stored =
           stored ??
           (slot == PatternSlot.call
               ? VibrationSlot.incomingCall.defaultPattern
               : VibrationSlot.appAlerts.defaultPattern),
       snapshotRx = Rx<BandSessionSnapshot>(link) {
    when(() => alerts.appPatterns).thenReturn(appPatterns);
    when(() => alerts.callPattern).thenReturn(callPattern);
    when(
      () => appPatterns.ensureLoaded(),
    ).thenAnswer((_) => loadGate?.future ?? Future<void>.value());
    when(
      () => callPattern.ensureLoaded(),
    ).thenAnswer((_) => loadGate?.future ?? Future<void>.value());
    when(() => appPatterns.patternFor(any())).thenAnswer((_) => this.stored);
    when(() => callPattern.current).thenReturn(this.stored);
    when(
      () => appPatterns.setPattern(any(), any()),
    ).thenAnswer((_) => saveGate?.future ?? Future<void>.value());
    when(
      () => callPattern.setPattern(any()),
    ).thenAnswer((_) => saveGate?.future ?? Future<void>.value());
    when(() => band.snapshot).thenReturn(snapshotRx);
    when(() => band.connectPhase).thenReturn(phaseRx);
    when(() => band.withLink<void>(any(), any())).thenAnswer((
      invocation,
    ) async {
      final body =
          invocation.positionalArguments[1] as Future<void> Function(BandLink);
      final gate = testGate;
      if (gate != null) await gate.future;
      await body(MockBandLink());
    });
    when(
      () => patterns.buzz(
        any(),
        slot: any(named: 'slot'),
        pattern: any(named: 'pattern'),
      ),
    ).thenAnswer(
      (_) => buzzFails
          ? Future<void>.error(StateError('x'))
          : (testBuzzGate?.future ?? Future<void>.value()),
    );
  }

  final PatternSlot slot;
  VibrationPattern stored;
  final MockBandAlertsService alerts = MockBandAlertsService();
  final MockBandSessionService band = MockBandSessionService();
  final MockVibrationPatternService patterns = MockVibrationPatternService();
  final MockAppPatterns appPatterns = MockAppPatterns();
  final MockCallPattern callPattern = MockCallPattern();
  final Rx<BandSessionSnapshot> snapshotRx;
  final Rx<BandConnectPhase?> phaseRx = Rx<BandConnectPhase?>(null);

  /// The open load, until a test completes it.
  Completer<void>? loadGate;

  /// The open save, until a test completes it.
  Completer<void>? saveGate;

  /// The open link wait, until a test completes it.
  Completer<void>? testGate;

  /// The open buzz send, until a test completes it.
  Completer<void>? testBuzzGate;

  /// When true the buzz send fails at once.
  bool buzzFails = false;

  /// Registers the services only, for a test that opens the page through
  /// its binding.
  void putServicesOnly() {
    Get.put<BandAlertsService>(alerts);
    Get.put<BandSessionService>(band);
  }

  /// Registers the controller and lets its first load finish.
  Future<BandAlertPatternsController> put() async {
    final controller = putSync();
    await pumpEventQueue();
    return controller;
  }

  /// Registers the controller without waiting for its first load. A widget
  /// test pumps the frame while the load settles instead.
  BandAlertPatternsController putSync() {
    final controller = BandAlertPatternsController(
      slot: slot,
      alerts: alerts,
      band: band,
      patterns: patterns,
    );
    Get.put(controller);
    return controller;
  }
}

/// A stub link: the buzz mock never reads it.
class MockBandLink extends Mock implements BandLink {}

/// The matcher fallbacks for the pattern calls: a pattern, a slot and a link.
void registerPatternFallbacks() {
  registerFallbackValue(VibrationSlot.appAlerts.defaultPattern);
  registerFallbackValue(VibrationSlot.appAlerts);
  registerFallbackValue(BandSessionOp.motorProof);
  registerFallbackValue(MockBandLink());
}
