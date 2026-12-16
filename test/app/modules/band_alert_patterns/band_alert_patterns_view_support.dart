// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/vibration_pattern.dart';
import 'package:heliolytics/app/modules/band_alert_patterns/controllers/band_alert_patterns_controller.dart';
import 'package:heliolytics/app/modules/band_alert_patterns/views/band_alert_patterns_view.dart';

import '../../../app/core/support/component_harness.dart';
import 'band_alert_patterns_test_support.dart';

/// Pumps one pattern page over [fixture] at the OpenPencil frame size, with the
/// controller already loaded, then applies [edit] so the page draws one
/// OpenPencil state.
Future<BandAlertPatternsController> pumpPattern(
  WidgetTester tester,
  PatternFixture fixture, {
  void Function(BandAlertPatternsController controller)? edit,
  TdMode mode = TdMode.light,
  TdDayState dayState = TdDayState.on,
}) async {
  final controller = fixture.putSync();
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, dayState, const BandAlertPatternsView()),
      ),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
  if (edit != null) edit(controller);
  await tester.pump();
  return controller;
}

/// The edited Y5 pattern: 200/400 and 120/600.
void editWhatsApp(BandAlertPatternsController controller) {
  controller
    ..setStep(0, '200')
    ..setStep(1, '400')
    ..addPair()
    ..setStep(2, '120')
    ..setStep(3, '600');
}

/// The invalid Y5 pattern: a 12000 ms step.
void invalidWhatsApp(BandAlertPatternsController controller) {
  controller.addPair();
  controller
    ..setStep(2, '12000')
    ..setStep(3, '100');
}

/// The edited Y6 pattern: 200/200, 400/1000 and 200/400.
void editCall(BandAlertPatternsController controller) {
  controller
    ..setStep(0, '200')
    ..setStep(2, '400')
    ..setStep(3, '1000')
    ..addPair()
    ..setStep(4, '200')
    ..setStep(5, '400');
}

/// The invalid Y6 pattern: a 20000 ms step.
void invalidCall(BandAlertPatternsController controller) {
  controller.setStep(3, '20000');
}

/// The Y5 default pattern, for a fixture that needs it by value.
VibrationPattern whatsAppDefault() => VibrationSlot.appAlerts.defaultPattern;

/// The Y6 default pattern, for a fixture that needs it by value.
VibrationPattern callDefault() => VibrationSlot.incomingCall.defaultPattern;
