// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/strap_firmware.dart';
import 'package:heliolytics/app/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/app/modules/manage_strap/controllers/manage_strap_controller.dart';
import 'package:heliolytics/app/modules/manage_strap/views/manage_strap_view.dart';

import '../../../../app/core/support/screen_harness.dart';
import '../manage_strap_test_support.dart';

/// Registers the controller, then runs [steps] once the page has loaded.
Widget _screen(
  ManageStrapHarness harness, [
  FutureOr<void> Function(ManageStrapController controller)? steps,
]) {
  final controller = harness.put();
  if (steps != null) {
    unawaited(controller.loaded.then((_) => steps(controller)));
  }
  return const ManageStrapView();
}

Future<void> _offer(ManageStrapController controller) =>
    controller.checkFirmware();

void main() {
  setUpAll(registerManageStrapFallbacks);
  screenCaptureTests('strap/manage-strap', {
    'details': () => _screen(ManageStrapHarness()),
    'up-to-date': () => _screen(
      ManageStrapHarness(
        firmware: const StrapFirmware(installedVersion: 'v2.1.8'),
      ),
      _offer,
    ),
    'update-available': () => _screen(ManageStrapHarness(), _offer),
    'charge-first': () =>
        _screen(ManageStrapHarness(level: 15, savedLevel: 15), _offer),
    'firmware-checking': () => _screen(
      ManageStrapHarness()..checkGate = Completer<void>(),
      (controller) => controller.checkFirmware(),
    ),
    'installing': () => _screen(
      ManageStrapHarness()..installGate = Completer<void>(),
      (controller) async {
        await _offer(controller);
        unawaited(controller.installUpdate());
      },
    ),
    'done': () => _screen(ManageStrapHarness(), (controller) async {
      await _offer(controller);
      await controller.installUpdate();
    }),
    'failed': () {
      final harness = ManageStrapHarness();
      when(
        () => harness.firmwareSvc.install(),
      ).thenAnswer((_) async => throw StateError('link dropped'));
      return _screen(harness, (controller) async {
        await _offer(controller);
        await controller.installUpdate();
      });
    },
    'offline': () {
      final harness = ManageStrapHarness(
        firmware: StrapFirmware(
          installedVersion: openPencilFirmware.installedVersion,
          lastCheckedAt: manageNow.subtract(const Duration(days: 1)),
        ),
      );
      harness.connectivity.offline.value = true;
      return _screen(harness);
    },
    'strap-away': () => _screen(
      ManageStrapHarness(
        connected: false,
        syncedAt: manageNow.subtract(const Duration(hours: 2)),
      ),
    ),
    'rename': () => _screen(ManageStrapHarness(), (controller) {
      controller.openRename();
      controller.updateRenameDraft('Wrist strap');
    }),
    // The Saving button spins; OpenPencil's frame is the still spinner.
    'rename-saving': () {
      final screen = _screen(
        ManageStrapHarness()..saveGate = Completer<void>(),
        (controller) {
          controller.openRename();
          unawaited(controller.saveRename());
        },
      );
      return Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: screen,
        ),
      );
    },
    'rename-failed': () {
      final harness = ManageStrapHarness();
      when(
        () => harness.auth.saveName(any()),
      ).thenAnswer((_) async => throw StateError('no'));
      return _screen(harness, (controller) async {
        controller.openRename();
        controller.updateRenameDraft('Wrist strap');
        await controller.saveRename();
      });
    },
    'renamed': () => _screen(ManageStrapHarness(), (controller) async {
      controller.openRename();
      await controller.saveRename();
    }),
    'pair-another': () {
      final harness = ManageStrapHarness();
      return _screen(harness, (controller) async {
        await controller.startPair();
        harness.scanHits.add(const [
          BandScanHit(id: 'AA:BB', name: 'Helio strap ..B71C', rssi: -52),
          BandScanHit(id: 'CC:DD', name: 'Helio strap ..09DE', rssi: -81),
        ]);
      });
    },
    'forget-confirm': () =>
        _screen(ManageStrapHarness(), (controller) => controller.openForget()),
  });
}
