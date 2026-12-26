// ignore_for_file: deprecated_member_use

import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/strap_firmware.dart';
import 'package:heliolytics/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/modules/manage_strap/controllers/manage_strap_controller.dart';
import 'package:heliolytics/modules/manage_strap/views/manage_strap_copy.dart';
import 'package:heliolytics/modules/manage_strap/views/manage_strap_view.dart';
import 'package:heliolytics/routes/release_hidden.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../manage_strap_test_support.dart';

Future<ManageStrapController> _pump(
  WidgetTester tester,
  ManageStrapHarness harness, {
  TdMode mode = TdMode.light,
}) async {
  final controller = harness.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themeWithoutMaterial(
          mode,
          TdDayState.on,
          const ManageStrapView(),
        ),
      ),
    ),
  );
  await controller.loaded;
  await tester.pump();
  return controller;
}

Future<void> _tap(WidgetTester tester, String text) async {
  await tester.ensureVisible(find.text(text).first);
  await tester.pump();
  await tester.tap(find.text(text).first);
  await tester.pump();
  await tester.pump();
}

StrapFirmware _firmware({DateTime? lastCheckedAt}) => StrapFirmware(
  installedVersion: openPencilFirmware.installedVersion,
  availableVersion: openPencilFirmware.availableVersion,
  downloadBytes: openPencilFirmware.downloadBytes,
  installMinutes: openPencilFirmware.installMinutes,
  releaseNote: openPencilFirmware.releaseNote,
  installPct: openPencilFirmware.installPct,
  lastCheckedAt: lastCheckedAt,
);

/// Opens an update offer: loads the page, taps Check and lets it finish.
Future<ManageStrapController> _offer(
  WidgetTester tester,
  ManageStrapHarness harness,
) async {
  final controller = await _pump(tester, harness);
  await _tap(tester, 'Check');
  await tester.pump();
  return controller;
}

void main() {
  setUpAll(() async {
    await loadOpenPencilFonts();
    registerManageStrapFallbacks();
  });
  tearDown(() {
    debugSetRelease(false);
    resetGetx();
  });

  group('details', () {
    testWidgets('a build outside debug draws no firmware row or check', (
      tester,
    ) async {
      debugSetRelease(true);
      await _pump(tester, ManageStrapHarness());

      expect(find.text('Address'), findsOneWidget);
      expect(find.text('Firmware'), findsNothing);
      expect(find.text('Check'), findsNothing);
    });

    testWidgets('shows the strap, its rows and the two actions', (
      tester,
    ) async {
      await _pump(tester, ManageStrapHarness());

      for (final text in const [
        'Manage strap',
        'YOUR STRAP',
        'Helio strap',
        '..A3F2',
        'Connected',
        'Synced 12m ago',
        'Name',
        'Helio strap ..A3F2',
        'Address',
        'C8:0F:10:5E:A3:F2',
        'Firmware',
        'v2.1.8',
        'Check',
        'Pair another',
        'Forget',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('draws nothing for the pairing date, nothing stores it', (
      tester,
    ) async {
      await _pump(tester, ManageStrapHarness());

      expect(find.text('Paired'), findsNothing);
      expect(find.textContaining('PAIRED'), findsNothing);
      expect(find.textContaining('yours since'), findsNothing);
    });

    testWidgets('the address row copies the address', (tester) async {
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String?;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await _pump(tester, ManageStrapHarness());

      await _tap(tester, 'C8:0F:10:5E:A3:F2');

      expect(copied, 'C8:0F:10:5E:A3:F2');
    });

    testWidgets('Check runs one firmware check', (tester) async {
      final harness = ManageStrapHarness()..checkGate = Completer<void>();
      await _pump(tester, harness);

      await _tap(tester, 'Check');

      expect(harness.checkCalls, [manageNow]);
      harness.checkGate!.complete();
      await tester.pump();
    });
  });

  group('firmware states', () {
    testWidgets('up to date', (tester) async {
      final harness = ManageStrapHarness(
        firmware: const StrapFirmware(installedVersion: 'v2.1.8'),
      );
      await _offer(tester, harness);

      for (final text in const [
        'FIRMWARE',
        'Latest',
        'Up to date',
        'v2.1.8 \u00b7 checked just now',
        'Check again',
        'nothing new',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('Check again checks once more', (tester) async {
      final harness = ManageStrapHarness(
        firmware: const StrapFirmware(installedVersion: 'v2.1.8'),
      );
      await _offer(tester, harness);

      await _tap(tester, 'Check again');

      expect(harness.checkCalls, hasLength(2));
    });

    testWidgets('update available', (tester) async {
      await _offer(tester, ManageStrapHarness());

      for (final text in const [
        'New',
        'v2.2.0',
        '3.4 MB \u00b7 about 4 min \u00b7 Better sleep detection',
        'Battery 30%+',
        '84%',
        'Strap close',
        'Near',
        'Internet',
        'On',
        'Update now',
        'Later',
        'fresh firmware',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('Later closes the offer', (tester) async {
      final controller = await _offer(tester, ManageStrapHarness());

      await _tap(tester, 'Later');

      expect(controller.state, ManageStrapState.details);
    });

    testWidgets('charge first below 30 percent', (tester) async {
      await _offer(tester, ManageStrapHarness(level: 15, savedLevel: 15));

      for (final text in const [
        'Charge to update',
        'Needs 30% \u00b7 now 15%',
        'Battery 15%',
        '3.4 MB \u00b7 Better sleep detection',
        '15%',
        'charge first',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(find.text('Remind'), findsNothing);
    });

    testWidgets('Update now is disabled below 30 percent', (tester) async {
      final harness = ManageStrapHarness(level: 15, savedLevel: 15);
      await _offer(tester, harness);

      await _tap(tester, 'Update now');

      expect(harness.installCalls, 0);
    });

    testWidgets('checking', (tester) async {
      final harness = ManageStrapHarness()..checkGate = Completer<void>();
      await _pump(tester, harness);
      await _tap(tester, 'Check');

      for (final text in const [
        'Checking for updates',
        'v2.1.8',
        'Battery 30%+',
        'one moment',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      harness.checkGate!.complete();
      await tester.pump();
    });

    testWidgets('installing shows the progress and ignores a second tap', (
      tester,
    ) async {
      final harness = ManageStrapHarness()..installGate = Completer<void>();
      await _offer(tester, harness);

      await _tap(tester, 'Update now');

      for (final text in const [
        'INSTALLING',
        '58%',
        'Download',
        '3.4 MB',
        'Install',
        'Restart',
        'Next',
        "Don't close the app",
        'keep it close',
      ]) {
        expect(find.text(text), findsWidgets, reason: text);
      }
      expect(find.text('Update now'), findsNothing);
      expect(harness.installCalls, 1);
      harness.installGate!.complete();
      await tester.pump();
    });

    testWidgets('done', (tester) async {
      final harness = ManageStrapHarness()..installGate = Completer<void>();
      await _offer(tester, harness);
      await _tap(tester, 'Update now');
      harness.installGate!.complete();
      await tester.pump();
      await tester.pump();

      for (final text in const [
        'UPDATED',
        'v2.2.0',
        'Restarted just now',
        'Firmware updated',
      ]) {
        expect(find.text(text), findsWidgets, reason: text);
      }
    });

    testWidgets('failed, then Try again installs once more', (tester) async {
      final harness = ManageStrapHarness();
      when(() => harness.firmwareSvc.install()).thenAnswer((_) async {
        harness.installCalls++;
        throw StateError('link dropped');
      });
      await _offer(tester, harness);
      await _tap(tester, 'Update now');
      await tester.pump();

      for (final text in const [
        'Update failed',
        '58%',
        'Retry',
        'Still on v2.1.8',
        'Strap works as before',
        'Try again',
        'Later',
        'strap is fine',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }

      await _tap(tester, 'Try again');

      expect(harness.installCalls, 2);
    });

    testWidgets('offline, with the last check', (tester) async {
      final harness = ManageStrapHarness(
        firmware: _firmware(
          lastCheckedAt: manageNow.subtract(const Duration(days: 1)),
        ),
      );
      harness.connectivity.offline.value = true;
      await _pump(tester, harness);

      for (final text in const [
        "You're offline",
        "Can't check for updates",
        'Retry',
        'Check paused',
        'Last checked yesterday',
        'Off',
        'Check now',
        'offline',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('offline Retry asks for one check', (tester) async {
      final harness = ManageStrapHarness()..checkGate = Completer<void>();
      harness.connectivity.offline.value = true;
      await _pump(tester, harness);

      await _tap(tester, 'Retry');

      expect(harness.checkCalls, hasLength(1));
      harness.checkGate!.complete();
      await tester.pump();
    });

    testWidgets('strap away, Scan looks for the strap once', (tester) async {
      final harness = ManageStrapHarness(connected: false);
      await _pump(tester, harness);

      for (final text in const [
        'Strap not connected',
        'Updates need it nearby',
        'Scan',
        'Not connected',
        'Seen 12m ago',
        'out of range',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }

      await _tap(tester, 'Scan');

      expect(harness.connects, 1);
    });
  });

  group('rename', () {
    testWidgets('the sheet opens with the name and a counter', (tester) async {
      await _pump(tester, ManageStrapHarness());

      await _tap(tester, 'Helio strap ..A3F2');

      expect(
        DefaultTextStyle.of(
          tester.element(find.text('Rename strap')),
        ).style.decoration,
        anyOf(isNull, TextDecoration.none),
      );
      for (final text in const [
        'Rename strap',
        'Only you see this name',
        '11/24',
        'Cancel',
        'Save',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('Cancel closes the sheet', (tester) async {
      final controller = await _pump(tester, ManageStrapHarness());
      await _tap(tester, 'Helio strap ..A3F2');

      await _tap(tester, 'Cancel');

      expect(controller.renameOpen.value, isFalse);
      expect(find.text('Rename strap'), findsNothing);
    });

    testWidgets('Save sends the draft once, a second tap is ignored', (
      tester,
    ) async {
      final harness = ManageStrapHarness()..saveGate = Completer<void>();
      await _pump(tester, harness);
      await _tap(tester, 'Helio strap ..A3F2');
      await tester.enterText(find.byType(EditableText), 'Wrist strap');
      await tester.pump();

      await _tap(tester, 'Save');
      expect(find.text('Saving'), findsOneWidget);
      expect(find.text('Saving to your account'), findsOneWidget);
      await _tap(tester, 'Saving');

      expect(harness.savedNames, ['Wrist strap']);
      harness.saveGate!.complete();
      await tester.pump();
    });

    testWidgets('neither Back nor the scrim leaves a rename that is saving', (
      tester,
    ) async {
      final harness = ManageStrapHarness()..saveGate = Completer<void>();
      final controller = await _pump(tester, harness);
      await _tap(tester, 'Helio strap ..A3F2');
      await tester.enterText(find.byType(EditableText), 'Wrist strap');
      await tester.pump();
      await _tap(tester, 'Save');

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.tapAt(const Offset(180, 40));
      await tester.pump(const Duration(milliseconds: 200));
      expect(controller.renameOpen.value, isTrue);
      expect(find.text('Saving'), findsOneWidget);

      harness.saveGate!.complete();
      await tester.pump();
    });

    testWidgets('a saved name closes the sheet and shows Renamed', (
      tester,
    ) async {
      final harness = ManageStrapHarness();
      await _pump(tester, harness);
      await _tap(tester, 'Helio strap ..A3F2');
      await tester.enterText(find.byType(EditableText), 'Wrist strap');
      await tester.pump();

      await _tap(tester, 'Save');

      expect(find.text('Renamed'), findsOneWidget);
      expect(find.text('Wrist strap'), findsWidgets);
      expect(find.text('Rename strap'), findsNothing);
    });

    testWidgets('a failed save keeps the sheet and Retry sends it again', (
      tester,
    ) async {
      final harness = ManageStrapHarness();
      var calls = 0;
      when(() => harness.auth.saveName(any())).thenAnswer((_) async {
        calls++;
        throw StateError('no');
      });
      await _pump(tester, harness);
      await _tap(tester, 'Helio strap ..A3F2');

      await _tap(tester, 'Save');

      expect(find.text("Couldn't save. Try again."), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      await _tap(tester, 'Retry');
      expect(calls, 2);
    });
  });

  group('forget', () {
    testWidgets('the sheet lists what happens', (tester) async {
      await _pump(tester, ManageStrapHarness());

      await _tap(tester, 'Forget');

      for (final text in const [
        'Forget strap?',
        'Key leaves this phone',
        'Health data stays',
        'Zepp link stays',
        'Cancel',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
    });

    testWidgets('Cancel closes the sheet and forgets nothing', (tester) async {
      final harness = ManageStrapHarness();
      await _pump(tester, harness);
      await _tap(tester, 'Forget');

      await _tap(tester, 'Cancel');

      expect(find.text('Forget strap?'), findsNothing);
      expect(harness.forgetCalls, 0);
    });

    testWidgets('Forget twice forgets once, then closes the sheet', (
      tester,
    ) async {
      final harness = ManageStrapHarness()..forgetGate = Completer<void>();
      await _pump(tester, harness);
      await _tap(tester, 'Forget');
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Forget').last);
      await tester.tap(find.text('Forget').last);
      await tester.pump();
      expect(harness.forgetCalls, 1);
      harness.forgetGate!.complete();
      await tester.pump();
      await tester.pump();

      expect(harness.events, ['forget']);
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.text(ManageStrapCopy.forgetting), findsOneWidget);
    });

    testWidgets('a failed forget keeps the sheet', (tester) async {
      final harness = ManageStrapHarness(forgetFails: true);
      await _pump(tester, harness);
      await _tap(tester, 'Forget');

      await tester.tap(find.text('Forget').last);
      await tester.pump();
      await tester.pump();

      expect(find.text('Forget strap?'), findsOneWidget);
      expect(harness.events, isEmpty);
    });
  });

  group('pair another', () {
    testWidgets('lists straps found and pairs one once', (tester) async {
      final harness = ManageStrapHarness()
        ..pairGate = Completer<void>()
        ..scanGate = Completer<void>();
      await _pump(tester, harness);
      await _tap(tester, 'Pair another');
      harness.scanHits.add(const [
        BandScanHit(id: 'AA:BB', name: 'Helio strap ..B71C', rssi: -52),
        BandScanHit(id: 'CC:DD', name: 'Helio strap ..09DE', rssi: -81),
      ]);
      await tester.pump();
      await tester.pump();

      for (final text in const [
        'Looking nearby',
        'Helio strap ..B71C',
        'Near \u00b7 -52 dBm',
        'Helio strap ..09DE',
        'Far \u00b7 -81 dBm',
        'Replaces ..A3F2',
        'Stop scanning',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }

      await tester.tap(find.text('Pair').first);
      await tester.tap(find.text('Pair').first);
      await tester.pump();

      expect(harness.pairCalls, hasLength(1));
      expect(harness.pairCalls.single.mac, 'AA:BB');
      harness.pairGate!.complete();
      await tester.pump();
      await tester.pump();
    });

    testWidgets('Stop scanning closes the sheet', (tester) async {
      final harness = ManageStrapHarness()..scanGate = Completer<void>();
      await _pump(tester, harness);
      await _tap(tester, 'Pair another');

      await _tap(tester, 'Stop scanning');
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));

      expect(find.text('Looking nearby'), findsNothing);
      expect(harness.scanStops, 1);
    });

    testWidgets('the leaving pair sheet keeps its last words', (tester) async {
      final harness = ManageStrapHarness()..scanGate = Completer<void>();
      await _pump(tester, harness);
      await _tap(tester, 'Pair another');
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('Stop scanning'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));

      expect(find.text('Stop scanning'), findsOneWidget);
      expect(find.text(ManageStrapCopy.lookingNearby), findsOneWidget);
      expect(find.text('Scan again'), findsNothing);
      expect(find.text(ManageStrapCopy.noStraps), findsNothing);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.text('Stop scanning'), findsNothing);

      // Opened again, the sheet follows the scan as before.
      harness.scanGate = null;
      await _tap(tester, 'Pair another');
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('Scan again'), findsOneWidget);
    });
  });

  testWidgets('renders in dark', (tester) async {
    await _pump(tester, ManageStrapHarness(), mode: TdMode.dark);

    expect(find.text('Helio strap'), findsOneWidget);
  });

  testWidgets('a failed connect names the cause on the banner', (tester) async {
    final harness = ManageStrapHarness(connected: false);
    when(
      () => harness.band.open(any()),
    ).thenThrow(const BandUnavailable('Turn Bluetooth on'));
    await _pump(tester, harness);

    await _tap(tester, 'Scan');

    expect(find.text('Turn Bluetooth on'), findsOneWidget);
  });

  testWidgets('a strap out of range can still be forgotten', (tester) async {
    await _pump(tester, ManageStrapHarness(connected: false));

    await _tap(tester, 'Forget');

    expect(find.text('Forget strap?'), findsOneWidget);
  });

  testWidgets('pairing lists only straps and offers a new scan', (
    tester,
  ) async {
    final harness = ManageStrapHarness()..scanGate = Completer<void>();
    await _pump(tester, harness);
    await _tap(tester, 'Pair another');
    harness.scanHits.add(const [
      BandScanHit(id: 'EE:FF', name: 'Galaxy Watch', rssi: -50),
    ]);
    await tester.pump();
    harness.scanGate!.complete();
    await tester.pump();
    await tester.pump();

    expect(find.text('Galaxy Watch'), findsNothing);
    expect(find.text('No straps found.'), findsOneWidget);
    await _tap(tester, 'Scan again');
    expect(harness.scanStarts, 2);
  });

  testWidgets('a failed forget says so and keeps the sheet', (tester) async {
    await _pump(tester, ManageStrapHarness(forgetFails: true));
    await _tap(tester, 'Forget');

    await tester.tap(find.text('Forget').last);
    await tester.pump();
    await tester.pump();

    expect(
      find.text("Couldn't forget the strap. Try again."),
      findsOneWidget,
    );
    expect(find.text('Forget strap?'), findsOneWidget);
  });
}
