// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/vibration_pattern_draft.dart';
import 'package:heliolytics/app/modules/band_alert_patterns/controllers/band_alert_patterns_controller.dart';
import 'package:heliolytics/app/modules/band_alert_patterns/views/band_alert_patterns_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../band_alert_patterns_test_support.dart';
import '../band_alert_patterns_view_support.dart';


/// Writes the stored pattern into the draft so the capture draws the state
/// the edit asks for, whatever the async load does during the settle.
void _seed(BandAlertPatternsController controller) {
  controller.draft.value = VibrationPatternDraft.fromPattern(controller.stored);
}

Widget _whatsApp(void Function(BandAlertPatternsController c)? edit) {
  final fixture = PatternFixture()..loadGate = Completer<void>();
  final controller = fixture.putSync();
  _seed(controller);
  if (edit != null) edit(controller);
  return const BandAlertPatternsView();
}

Widget _call(void Function(BandAlertPatternsController c) edit) {
  final fixture = PatternFixture(slot: PatternSlot.call, stored: callDefault())
    ..loadGate = Completer<void>();
  final controller = fixture.putSync();
  _seed(controller);
  edit(controller);
  return const BandAlertPatternsView();
}

Widget _testing() {
  final fixture = PatternFixture()
    ..testBuzzGate = Completer<void>()
    ..loadGate = Completer<void>();
  final controller = fixture.putSync();
  _seed(controller);
  controller.test();
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: const BandAlertPatternsView(),
    ),
  );
}

Widget _testError() {
  final fixture = PatternFixture()
    ..buzzFails = true
    ..loadGate = Completer<void>();
  final controller = fixture.putSync();
  _seed(controller);
  controller.test();
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: const BandAlertPatternsView(),
    ),
  );
}

Widget _saved() {
  final fixture = PatternFixture()..loadGate = Completer<void>();
  final controller = fixture.putSync();
  _seed(controller);
  controller.save();
  return const BandAlertPatternsView();
}

Widget _callTesting() {
  final fixture = PatternFixture(slot: PatternSlot.call, stored: callDefault())
    ..testBuzzGate = Completer<void>()
    ..loadGate = Completer<void>();
  final controller = fixture.putSync();
  _seed(controller);
  controller.test();
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: const BandAlertPatternsView(),
    ),
  );
}

Widget _callTestError() {
  final fixture = PatternFixture(slot: PatternSlot.call, stored: callDefault())
    ..buzzFails = true
    ..loadGate = Completer<void>();
  final controller = fixture.putSync();
  _seed(controller);
  controller.test();
  return Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: const BandAlertPatternsView(),
    ),
  );
}

Widget _callSaved() {
  final fixture = PatternFixture(slot: PatternSlot.call, stored: callDefault())
    ..loadGate = Completer<void>();
  final controller = fixture.putSync();
  _seed(controller);
  controller.save();
  return const BandAlertPatternsView();
}

void main() {
  setUpAll(registerPatternFallbacks);
  screenCaptureTests('strap/y5-whatsapp-pattern', {
    '00-default-300-600': () => _whatsApp(null),
    '01-edited': () => _whatsApp(editWhatsApp),
    '02-invalid': () => _whatsApp(invalidWhatsApp),
    '03-testing': _testing,
    '04-test-error': _testError,
    '05-saved': _saved,
  });

  screenCaptureTests('strap/y6-call-pattern', {
    '00-default-300-200-600-2000': () => _call((_) {}),
    '01-edited': () => _call(editCall),
    '02-invalid': () => _call(invalidCall),
    '03-testing': _callTesting,
    '04-test-error': _callTestError,
    '05-saved': _callSaved,
  });
}
