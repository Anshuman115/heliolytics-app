// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/strap_actions/controllers/strap_actions_controller.dart';
import 'package:heliolytics/app/modules/strap_actions/views/strap_actions_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../strap_actions_test_support.dart';

final Map<String, StrapActionsController> _controllers = {};

Widget _screen(
  String stem, {
  BandSessionSnapshot band = linked,
  bool backgroundLinked = true,
  Duration lastSync = const Duration(minutes: 12),
}) {
  final fixture = StrapActionsFixture(
    bandState: band,
    backgroundState: backgroundValues(linked: backgroundLinked),
    initialLastSyncAt: actionsNow.subtract(lastSync),
  );
  _controllers[stem] = fixture.put();
  return const StrapActionsView();
}

Future<void> _beforeCapture(WidgetTester tester, String stem) async {
  final controller = _controllers[stem];
  if (controller == null) return;
  switch (stem) {
    case '00-disconnect-confirm':
      controller.openDisconnectConfirm();
    case '01-restart-confirm':
      controller.openRestartConfirm();
    case '02-forget-confirm':
      controller.openForgetConfirm();
    case '07-restarting':
      controller.restarting.value = true;
    case '08-restart-failed':
      controller.restartFailed.value = true;
  }
}

void main() {
  setUpAll(() => registerFallbackValue(BandSessionOp.none));
  // The Pen frames still draw the background link (WP-24, M3).
  setUp(() => StrapActionsController.backgroundLinkShown = true);
  tearDown(() => StrapActionsController.backgroundLinkShown = false);
  screenCaptureTests('strap/strap-actions', {
    '00-disconnect-confirm': () => _screen('00-disconnect-confirm'),
    '01-restart-confirm': () => _screen('01-restart-confirm'),
    '02-forget-confirm': () => _screen('02-forget-confirm'),
    '03-reconnecting': () => _screen(
      '03-reconnecting',
      band: const BandSessionSnapshot(linkState: BandLinkState.connecting),
    ),
    '04-background-connection': () =>
        _screen('04-background-connection', backgroundLinked: false),
    '05-manage': () => _screen('05-manage'),
    '06-strap-not-connected': () => _screen(
      '06-strap-not-connected',
      band: unlinked,
      lastSync: const Duration(days: 2),
    ),
    '07-restarting': () => _screen('07-restarting'),
    '08-restart-failed': () => _screen('08-restart-failed'),
    '09-background-unsupported': () {
      final fixture = StrapActionsFixture(
        backgroundState: backgroundValues(supported: false),
        initialLastSyncAt: actionsNow.subtract(const Duration(minutes: 12)),
      );
      _controllers['09-background-unsupported'] = fixture.put();
      return const StrapActionsView();
    },
  }, beforeCapture: _beforeCapture);
}
