// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_banner.dart';
import 'package:heliolytics/core/widgets/components/td_button.dart';
import 'package:heliolytics/core/widgets/components/td_hand_note.dart';
import 'package:heliolytics/core/widgets/components/td_toast.dart';
import 'package:heliolytics/core/widgets/components/td_toggle.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_settings_service.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/modules/strap/views/strap_copy.dart';
import 'package:heliolytics/modules/strap/views/strap_settings_cards.dart';
import 'package:heliolytics/modules/strap/views/strap_spo2_card.dart';
import 'package:heliolytics/modules/strap/views/strap_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../strap_test_support.dart';

Future<StrapController> _pump(
  WidgetTester tester,
  StrapFixture fixture, {
  TdMode mode = TdMode.light,
  Size size = const Size(360, 810),
  void Function(StrapFixture fixture)? seed,
}) async {
  final controller = await fixture.putAndLoad();
  seed?.call(fixture);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: size,
        child: themed(mode, TdDayState.on, const StrapView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

StrapFixture _connected() => StrapFixture(
  initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
  healthState: healthReady(reported: 85, choice: 85),
);

/// A stopped run needs one live progress value first, or the controller has
/// no last progress to show in the banner.
void _seedSyncError(StrapFixture fixture) {
  fixture.runRx.value = running(progress: 41);
  fixture.runRx.value = const SyncRunSnapshot(
    outcome: SyncFailed(
      'Cloud rejected the sync.',
      failureType: ApiFailureType.clientError,
    ),
    progressPct: 41,
  );
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('connected shows the level, sync and agreeing settings', (
      tester,
    ) async {
      await _pump(tester, _connected(), mode: mode);

      expect(find.text('Strap'), findsOneWidget);
      expect(find.text('HELIO ..A3F2'), findsOneWidget);
      expect(find.text('BATTERY'), findsOneWidget);
      expect(find.text('84'), findsOneWidget);
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Synced 12m ago'), findsOneWidget);
      expect(find.text('Sync now'), findsOneWidget);
      expect(find.text('Upload'), findsOneWidget);
      expect(find.text('Scan'), findsOneWidget);
      expect(find.text('All-day SpO2'), findsOneWidget);
      expect(find.text('Low SpO2 alert'), findsOneWidget);
      expect(find.text('85%'), findsOneWidget);
      expect(find.text('Strap agrees \u00b7 85%'), findsOneWidget);
      expect(find.text('Read again'), findsOneWidget);
      expect(find.text('Find device'), findsOneWidget);
      expect(find.text('Sync details'), findsOneWidget);
      expect(find.text('Wake buzz'), findsOneWidget);
      expect(find.text('in range'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
      expect(find.byIcon(TdIcons.chevronLeft), findsOneWidget);
      expect(find.byIcon(TdIcons.bluetooth), findsOneWidget);
      expect(find.byIcon(TdIcons.droplet), findsOneWidget);
      expect(find.byIcon(TdIcons.upload), findsOneWidget);
      expect(find.byIcon(TdIcons.search), findsOneWidget);
      expect(find.byIcon(TdIcons.rotateCw), findsOneWidget);
      expect(find.byIcon(TdIcons.zap), findsOneWidget);
      expect(find.byIcon(TdIcons.refreshCw), findsOneWidget);
      expect(find.text('Off'), findsOneWidget);
      expect(find.text('80'), findsOneWidget);
      expect(find.text('85'), findsOneWidget);
      expect(find.text('90'), findsOneWidget);
      expect(find.byType(TdHandNote), findsOneWidget);
      final note = tester.widget<TdHandNote>(find.byType(TdHandNote));
      expect(note.size, TdHandNoteSize.h2);
      expect(tester.widget<TdToggle>(find.byType(TdToggle)).value, isTrue);
    });

    testWidgets('ready to connect shows the saved level and an unread card', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          bandState: unlinked,
          initialBattery: 92,
          healthState: healthPhase(StrapHealthConfigPhase.idle),
        ),
        mode: mode,
        size: const Size(360, 810),
      );

      expect(find.text('Ready to connect'), findsOneWidget);
      expect(find.text('92'), findsOneWidget);
      expect(find.text('Never synced'), findsOneWidget);
      expect(find.text('Connect'), findsOneWidget);
      expect(find.text('Settings not read yet'), findsOneWidget);
      expect(find.byIcon(TdIcons.info), findsOneWidget);
      expect(find.text('first sync?'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
      expect(find.text('Sync progress'), findsOneWidget);
      expect(find.text('Strap disconnected'), findsNothing);
    });

    testWidgets(
      'a failed connection attempt shows the out of range banner, a dash and the cached card',
      (tester) async {
        await _pump(
          tester,
          StrapFixture(
            bandState: unreachableBand,
            initialBattery: 84,
            initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
            healthState: healthReady(reported: 85, choice: 85),
          ),
          mode: mode,
          size: const Size(360, 800),
        );

        expect(find.text('Strap disconnected'), findsOneWidget);
        expect(find.text('Out of range'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('\u2014'), findsOneWidget);
        expect(find.text('Disconnected'), findsOneWidget);
        expect(find.text('Synced 2d ago'), findsOneWidget);
        expect(find.text('Reconnect'), findsOneWidget);
        expect(find.text('Strap agrees \u00b7 85%'), findsOneWidget);
        expect(find.text('out of range'), findsOneWidget);
        expect(find.text('Sync progress'), findsOneWidget);
        expect(find.text(StrapCopy.reReads), findsNothing);
        expect(find.text('84'), findsNothing);
      },
    );

    testWidgets('a missing permission is named and can be given', (
      tester,
    ) async {
      final fixture = StrapFixture(
        bandState: unlinked,
        healthState: healthReady(reported: 85, choice: 85),
      )..nearby = SetupPermissionStatus.blocked;
      when(() => fixture.permissions.openSettings()).thenAnswer((_) async {});
      await _pump(tester, fixture, mode: mode, size: const Size(360, 800));

      expect(find.text('Permission needed'), findsOneWidget);
      expect(find.text('Bluetooth is off'), findsNothing);
      await tester.tap(find.text('Open settings'));
      await tester.pump();
      verify(() => fixture.permissions.openSettings()).called(1);
    });

    testWidgets('Bluetooth off explains the radio and offers Turn on', (
      tester,
    ) async {
      final fixture = StrapFixture(
        bandState: unlinked,
        initialBattery: 84,
        initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
        healthState: healthReady(reported: 85, choice: 85),
      )..bluetooth = BandRadioState.off;
      final controller = await _pump(
        tester,
        fixture,
        mode: mode,
        size: const Size(360, 800),
      );

      expect(controller.state, StrapPageState.bluetoothOff);
      expect(find.text('Bluetooth is off'), findsOneWidget);
      expect(find.text('Turn on Bluetooth to sync.'), findsOneWidget);
      expect(find.text('Bluetooth off'), findsOneWidget);
      expect(find.text('Synced 2d ago'), findsOneWidget);
      expect(find.text('Turn on'), findsOneWidget);
      expect(find.text('Retry'), findsNothing);
      expect(find.text('Sync progress'), findsOneWidget);
      expect(find.text('bluetooth off'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsNothing);
      expect(
        tester.widget<TdBanner>(find.byType(TdBanner)).actionLabel,
        isNull,
      );
      final turnOn = tester.widget<TdButton>(
        find.widgetWithText(TdButton, 'Turn on'),
      );
      expect(turnOn.icon, TdIcons.bluetooth);

      clearInteractions(fixture.band);
      clearInteractions(fixture.sync);
      await tester.tap(find.text('Turn on'));
      await tester.pump();

      verify(() => fixture.sync.turnBluetoothOnAndSync()).called(1);
      verifyNever(() => fixture.band.turnBluetoothOn());
      verifyNever(() => fixture.sync.manualSync());
    });

    testWidgets('disconnected before any attempt is not out of range', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          bandState: unlinked,
          initialBattery: 84,
          initialLastSyncAt: strapNow.subtract(const Duration(minutes: 30)),
          healthState: healthReady(reported: 85, choice: 85),
        ),
        mode: mode,
        size: const Size(360, 800),
      );

      expect(find.text('Strap disconnected'), findsNothing);
      expect(find.text('Out of range'), findsNothing);
      expect(find.text('out of range'), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(find.text('Disconnected'), findsOneWidget);
      expect(find.text('Reconnect'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
    });

    testWidgets(
      'the SpO2 card shows the not-read state, not a selected value, until read',
      (tester) async {
        final controller = await _pump(
          tester,
          StrapFixture(
            bandState: unlinked,
            initialLastSyncAt: strapNow.subtract(const Duration(minutes: 30)),
            healthState: const StrapHealthConfigState(),
          ),
          mode: mode,
          size: const Size(360, 800),
        );

        expect(find.text('Settings not read yet'), findsOneWidget);
        expect(find.byType(TdToggle), findsNothing);
        // The switch slot and the threshold both say so.
        expect(find.text('Not read yet'), findsNWidgets(2));
        expect(find.text('85%'), findsNothing);
        expect(controller.lowAlertSelected, isNull);
      },
    );

    testWidgets('the all-day switch is live once the strap reported', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          initialLastSyncAt: strapNow.subtract(const Duration(minutes: 30)),
          healthState: healthReady(reported: 85, choice: 85),
        ),
        mode: mode,
        size: const Size(360, 800),
      );

      expect(
        tester.widget<TdToggle>(find.byType(TdToggle)).onChanged,
        isNotNull,
      );
      expect(find.text('Settings not read yet'), findsNothing);
    });

    testWidgets('connecting dims the actions and names the busy state', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          bandState: const BandSessionSnapshot(
            linkState: BandLinkState.connecting,
          ),
          initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
          healthState: healthReady(reported: 85, choice: 85),
        ),
        mode: mode,
        size: const Size(360, 800),
      );

      expect(find.text('Connecting'), findsNWidgets(2));
      expect(find.text('Synced 3h ago'), findsOneWidget);
      expect(find.text('finding strap'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
      final buttons = tester
          .widgetList<TdButton>(find.byType(TdButton))
          .toList();
      expect(
        buttons
            .where((button) => button.disabled)
            .map((button) => button.label),
        containsAll(<String>['Connecting', 'Upload', 'Scan']),
      );
      expect(
        buttons
            .where((button) => !button.disabled)
            .map((button) => button.label),
        containsAll(<String>['Read again', 'Find device']),
      );
    });

    testWidgets('syncing draws the progress row and a disabled sync button', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          runState: running(
            progress: 61,
            startedAt: strapNow.subtract(const Duration(minutes: 6)),
          ),
          initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
          healthState: healthReady(reported: 85, choice: 85),
        ),
        mode: mode,
        size: const Size(360, 890),
      );

      expect(find.text('Syncing 61%'), findsOneWidget);
      expect(find.text('Synced 12m ago'), findsOneWidget);
      expect(find.text('61% pulled'), findsOneWidget);
      expect(find.text('\u2248 4 min'), findsOneWidget);
      expect(find.text('pulling 61%'), findsOneWidget);
      expect(find.text('Sync details'), findsOneWidget);
      expect(find.text('Wake buzz'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
      final buttons = tester
          .widgetList<TdButton>(find.byType(TdButton))
          .toList();
      expect(
        buttons
            .where((button) => button.disabled)
            .map((button) => button.label),
        containsAll(<String>['Syncing', 'Upload', 'Scan']),
      );
    });

    testWidgets('sync error shows the banner and the cloud note', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          runState: running(progress: 41),
          initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
          healthState: healthReady(reported: 85, choice: 85),
        ),
        mode: mode,
        size: const Size(360, 870),
        seed: _seedSyncError,
      );

      expect(find.text('Sync stopped'), findsOneWidget);
      expect(find.text('Cloud rejected \u00b7 41%'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Sync error'), findsOneWidget);
      expect(find.text('Retry sync'), findsOneWidget);
      expect(find.text('Cloud rejected the sync.'), findsOneWidget);
      expect(find.text('Synced 2d ago'), findsOneWidget);
      expect(find.text('cloud said no'), findsOneWidget);
      expect(find.text('Sync details'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsNothing);
    });

    testWidgets('upload complete shows the toast and the fresh sync time', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          runState: stopped(const SyncAccepted()),
          initialLastSyncAt: strapNow,
          healthState: healthReady(reported: 85, choice: 85),
        ),
        mode: mode,
        size: const Size(360, 860),
      );

      expect(find.text('Upload complete'), findsOneWidget);
      expect(find.text('Synced just now'), findsOneWidget);
      expect(find.text('all uploaded'), findsOneWidget);
      expect(find.text('Connected'), findsOneWidget);
      expect(find.byType(TdToast), findsOneWidget);
      expect(
        tester.widget<TdToast>(find.byType(TdToast)).size,
        TdToastSize.compact,
      );
      expect(find.text(StrapCopy.reReads), findsOneWidget);
    });

    testWidgets('upload failed names the server busy error', (tester) async {
      await _pump(
        tester,
        StrapFixture(
          runState: stopped(
            const SyncFailed(
              'Upload failed',
              hasPendingUpload: true,
              canRetryUpload: true,
              failureType: ApiFailureType.serverBusy,
            ),
          ),
          initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
          healthState: healthReady(reported: 85, choice: 85),
        ),
        mode: mode,
        size: const Size(360, 860),
      );

      expect(find.text('Upload failed \u00b7 server busy'), findsOneWidget);
      expect(find.text('Synced 3h ago'), findsOneWidget);
      expect(find.text('server busy'), findsOneWidget);
      expect(find.byIcon(TdIcons.triangleAlert), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
    });

    testWidgets('key required asks for a key before syncing', (tester) async {
      await _pump(
        tester,
        StrapFixture(
          initialHasKey: false,
          initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
          healthState: healthReady(reported: 85, choice: 85),
        ),
        mode: mode,
        size: const Size(360, 840),
      );

      expect(find.text('Auth key required'), findsOneWidget);
      expect(find.text('32-hex key unlocks sync'), findsOneWidget);
      expect(find.text('Add'), findsOneWidget);
      expect(find.text('Key needed'), findsOneWidget);
      expect(find.text('Add key'), findsOneWidget);
      expect(find.text('key, then sync'), findsOneWidget);
      expect(find.text('Sync progress'), findsOneWidget);
      expect(find.byIcon(TdIcons.keyRound), findsNWidgets(2));
      expect(find.text(StrapCopy.reReads), findsNothing);
    });

    testWidgets('status unavailable draws the dash and the unknown caption', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          initialIdentityFails: true,
          initialBattery: null,
          healthState: healthPhase(StrapHealthConfigPhase.idle),
        ),
        mode: mode,
        size: const Size(360, 800),
      );

      expect(find.text('Status unavailable'), findsOneWidget);
      expect(find.text('Could not read the strap'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Sync unknown'), findsOneWidget);
      expect(find.text('No status'), findsOneWidget);
      expect(find.text('Strap settings unknown'), findsOneWidget);
      expect(find.text('Sync details'), findsOneWidget);
      expect(find.text('\u2014'), findsOneWidget);
      expect(find.text('no status'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsNothing);
    });

    testWidgets('spo2 loading draws the card skeleton', (tester) async {
      await _pump(
        tester,
        StrapFixture(
          healthState: healthPhase(StrapHealthConfigPhase.loading),
          initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        ),
        mode: mode,
      );

      expect(find.text('reading settings'), findsOneWidget);
      expect(find.text('All-day SpO2'), findsOneWidget);
      expect(find.text('Low SpO2 alert'), findsOneWidget);
      expect(find.text('85%'), findsOneWidget);
      expect(find.byType(TdToggle), findsNothing);
      expect(find.text('Off'), findsNothing);
      expect(find.text('Strap agrees \u00b7 85%'), findsNothing);
      expect(find.text('Sync now'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
    });

    testWidgets('applying fades the chosen value and names the write', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          healthState: healthPhase(StrapHealthConfigPhase.applying),
          initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
        ),
        mode: mode,
      );

      expect(find.text('Applying 85\u2026'), findsOneWidget);
      expect(find.text('applying\u2026'), findsOneWidget);
      expect(find.byIcon(TdIcons.loader), findsOneWidget);
      expect(find.byType(TdToggle), findsOneWidget);
      expect(find.text('Off'), findsOneWidget);
      expect(find.text('85'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
    });

    testWidgets('strap unknown says the strap reported nothing', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
          healthState: healthReady(reported: null, choice: 85),
        ),
        mode: mode,
      );

      expect(find.text('not set'), findsOneWidget);
      expect(find.text('Strap reports nothing'), findsOneWidget);
      expect(find.byIcon(TdIcons.info), findsOneWidget);
      expect(find.text('strap says nothing'), findsOneWidget);
      expect(find.text('85%'), findsNothing);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
    });

    testWidgets('mismatch puts both values in the caption', (tester) async {
      await _pump(
        tester,
        StrapFixture(
          initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
          healthState: healthReady(reported: 90, choice: 85),
        ),
        mode: mode,
      );

      expect(find.text('You 85 \u00b7 strap 90'), findsOneWidget);
      expect(find.text('two truths'), findsOneWidget);
      expect(find.byIcon(TdIcons.triangleAlert), findsOneWidget);
      expect(find.text('85%'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
    });

    testWidgets('spo2 error draws the dash and the failed read', (
      tester,
    ) async {
      await _pump(
        tester,
        StrapFixture(
          healthState: healthPhase(StrapHealthConfigPhase.error),
          initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
        ),
        mode: mode,
      );

      expect(find.text('\u2014'), findsOneWidget);
      expect(find.text('Could not read settings'), findsOneWidget);
      expect(find.byIcon(TdIcons.triangleAlert), findsOneWidget);
      expect(find.text('read failed'), findsOneWidget);
      expect(find.text('85%'), findsNothing);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
    });

    testWidgets('battery unknown names the unread level', (tester) async {
      await _pump(
        tester,
        StrapFixture(
          initialBattery: null,
          initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
          healthState: healthReady(reported: 85, choice: 85),
        ),
        mode: mode,
        size: const Size(360, 760),
      );

      expect(find.text('Unknown'), findsOneWidget);
      expect(find.text('84'), findsNothing);
      expect(find.text('Connected'), findsOneWidget);
      expect(find.text('Synced 12m ago'), findsOneWidget);
      expect(find.text('battery not reported'), findsOneWidget);
      expect(find.text('Sync now'), findsOneWidget);
      expect(find.text(StrapCopy.reReads), findsOneWidget);
    });
  }

  testWidgets(
    'no level read yet draws the word at its own size, inside the card',
    (tester) async {
      // The first frame of a connected strap: the settings are being read and
      // no saved level has been read, so the hero is not the battery-unknown
      // page state.
      await _pump(
        tester,
        StrapFixture(
          initialBattery: null,
          initialLastSyncAt: strapNow.subtract(const Duration(minutes: 1)),
          healthState: healthPhase(StrapHealthConfigPhase.loading),
        ),
        size: const Size(393, 852),
      );

      expect(find.text('Unknown'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the all-day toggle saves the flipped choice', (tester) async {
    final fixture = _connected();
    await _pump(tester, fixture);

    await tester.tap(find.byType(TdToggle));
    await tester.pump();

    verify(() => fixture.health.setAllDay(false)).called(1);
  });

  testWidgets('an untouched segment tap is ignored', (tester) async {
    final fixture = _connected();
    await _pump(tester, fixture);

    await tester.tap(find.text('85'));
    await tester.pump();

    verifyNever(() => fixture.health.setLowAlert(85));
  });

  testWidgets('the low-alert segment saves the tapped choice', (tester) async {
    final fixture = _connected();
    await _pump(tester, fixture);

    await tester.tap(find.text('90'));
    await tester.pump();

    verify(() => fixture.health.setLowAlert(90)).called(1);
  });

  testWidgets('read again asks the health service', (tester) async {
    final fixture = _connected();
    await _pump(tester, fixture);
    clearInteractions(fixture.health);

    await tester.tap(find.text('Read again'));
    await tester.pump();

    verify(() => fixture.health.load()).called(1);
    expect(find.text('Up to date'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('Read again'), findsOneWidget);
  });

  Future<void> pumpClockPage(
    WidgetTester tester,
    StrapFixture fixture,
    DateTime Function() now,
  ) async {
    final controller = await fixture.putAndLoad(now: now);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 810);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.fromSize(
          size: const Size(360, 810),
          child: themed(TdMode.light, TdDayState.on, const StrapView()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(controller.syncedAgo, const Duration(minutes: 19));
  }

  testWidgets('the sync age moves on while the page stays open', (
    tester,
  ) async {
    var now = strapNow;
    final fixture = StrapFixture(
      initialLastSyncAt: strapNow.subtract(const Duration(minutes: 19)),
      healthState: healthReady(reported: 85, choice: 85),
    );
    await pumpClockPage(tester, fixture, () => now);
    expect(find.text('Synced 19m ago'), findsOneWidget);

    now = strapNow.add(const Duration(hours: 2));
    await tester.pump(const Duration(minutes: 1));

    expect(find.text('Synced 2h ago'), findsOneWidget);
    expect(find.text('Synced 19m ago'), findsNothing);
  });

  testWidgets('coming back to the app reads the sync time again', (
    tester,
  ) async {
    var now = strapNow;
    final fixture = StrapFixture(
      initialLastSyncAt: strapNow.subtract(const Duration(minutes: 19)),
      healthState: healthReady(reported: 85, choice: 85),
    );
    await pumpClockPage(tester, fixture, () => now);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = strapNow.add(const Duration(hours: 2));
    fixture.lastSyncDoneRx.value = now.subtract(const Duration(minutes: 7));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Synced 7m ago'), findsOneWidget);
  });

  testWidgets('a strap that was not reached says out of range', (tester) async {
    await _pump(
      tester,
      StrapFixture(
        bandState: unreachableBand,
        runState: stopped(const SyncFailed('Could not connect.')),
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 19)),
        healthState: healthPhase(StrapHealthConfigPhase.idle),
      ),
      size: const Size(360, 800),
    );

    expect(find.text('Strap disconnected'), findsOneWidget);
    expect(find.text('Out of range'), findsOneWidget);
    expect(find.text('out of range'), findsOneWidget);
    expect(find.text('Sync failed'), findsNothing);
    expect(find.text('Export did not finish.'), findsNothing);
    expect(find.text('No new export yet.'), findsNothing);
    expect(find.text('Sync error'), findsNothing);
  });

  testWidgets('live HR holding the strap says to stop live HR', (tester) async {
    await _pump(
      tester,
      StrapFixture(
        runState: stopped(
          const SyncFailed(
            'Stop live HR before syncing',
            cause: SyncFailureCause.bandBusy,
            heldBy: BandSessionOp.liveHr,
          ),
        ),
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 19)),
        healthState: healthReady(reported: 85, choice: 85),
      ),
      size: const Size(360, 800),
    );

    expect(find.text('Strap unavailable'), findsOneWidget);
    expect(find.text('Stop live HR before syncing'), findsOneWidget);
    expect(find.text('Collection already running.'), findsNothing);
    expect(find.text('Wait for collection to finish.'), findsNothing);
  });

  testWidgets('the reconnect action starts a sync', (tester) async {
    final fixture = StrapFixture(
      bandState: unlinked,
      initialLastSyncAt: strapNow.subtract(const Duration(days: 2)),
      healthState: healthReady(reported: 85, choice: 85),
    );
    await _pump(tester, fixture, size: const Size(360, 800));
    clearInteractions(fixture.sync);

    await tester.tap(find.text('Reconnect'));
    await tester.pump();

    verify(() => fixture.sync.manualSync()).called(1);
  });

  testWidgets('the status banner retry reloads the stored status', (
    tester,
  ) async {
    final fixture = StrapFixture(
      initialIdentityFails: true,
      initialBattery: null,
      healthState: healthPhase(StrapHealthConfigPhase.idle),
    );
    await _pump(tester, fixture, size: const Size(360, 800));
    clearInteractions(fixture.auth);
    clearInteractions(fixture.notes);

    await tester.tap(find.text('Retry'));
    await tester.pump();

    verify(() => fixture.auth.hasKey()).called(1);
  });

  testWidgets('Upload is off with nothing waiting', (tester) async {
    await _pump(tester, _connected());

    await tester.tap(find.text('Upload'));
    await tester.pumpAndSettle();

    expect(
      tester
          .widget<TdButton>(find.widgetWithText(TdButton, 'Upload'))
          .onPressed,
      isNull,
    );
  });

  testWidgets('a failed settings write shows its cause', (tester) async {
    await _pump(
      tester,
      StrapFixture(
        healthState: const StrapHealthConfigState(
          phase: StrapHealthConfigPhase.error,
          error: 'Could not save the health setting.',
        ),
      ),
    );

    expect(find.text('Could not save the health setting.'), findsOneWidget);
  });

  testWidgets('a reading reported off gets a card that turns it on', (
    tester,
  ) async {
    final fixture = _connected()
      ..readings[StrapHealthSetting.stress] = const StrapHealthOff()
      ..readings[StrapHealthSetting.detailedSleep] = const StrapHealthOff()
      ..readings[StrapHealthSetting.sleepBreathing] = const StrapHealthOn();
    final controller = await _pump(tester, fixture);

    expect(find.byType(TdBanner), findsNWidgets(2));
    expect(find.text('Stress is not being recorded'), findsOneWidget);
    expect(controller.state, StrapPageState.connected);

    await tester.tap(find.text(StrapCopy.turnOn).last);
    await tester.pump();
    verify(
      () => fixture.settings.setSwitch(StrapHealthSetting.stress, true),
    ).called(1);

    fixture.readings[StrapHealthSetting.stress] = const StrapHealthOn();
    await tester.pumpAndSettle();
    expect(find.text('Stress is not being recorded'), findsNothing);
  });

  testWidgets('nothing reported draws no card and no sharing row', (
    tester,
  ) async {
    await _pump(tester, _connected());

    expect(find.byType(TdBanner), findsNothing);
    expect(find.text(StrapCopy.shareHeartRate), findsNothing);
    expect(find.text(StrapCopy.workoutDetection), findsOneWidget);
    expect(find.text(StrapCopy.notSetHere), findsOneWidget);
  });

  testWidgets('a reading that is off has an orange tile on a green page', (
    tester,
  ) async {
    for (final mode in TdMode.values) {
      await _pump(
        tester,
        _connected()
          ..readings[StrapHealthSetting.stress] = const StrapHealthOff(),
        mode: mode,
      );
      final card = find.byType(StrapReadingOffCard);
      final tile = tester.widget<Container>(
        find
            .ancestor(
              of: find.descendant(
                of: card,
                matching: find.byIcon(TdIcons.triangleAlert),
              ),
              matching: find.byType(Container),
            )
            .first,
      );

      expect(
        (tile.decoration! as BoxDecoration).color,
        TdColors.of(mode, TdDayState.off).ac,
        reason: '$mode',
      );
      expect(
        tester.element(card).td.ac,
        TdColors.of(mode, TdDayState.on).ac,
        reason: '$mode',
      );
      await tester.pumpWidget(const SizedBox());
      resetGetx();
    }
  });

  testWidgets('the sharing switch writes once and shows a refusal', (
    tester,
  ) async {
    final fixture = _connected()
      ..readings[StrapHealthSetting.broadcast] = const StrapHealthOff();
    when(
      () => fixture.settings.setSwitch(StrapHealthSetting.broadcast, true),
    ).thenThrow(const StrapHealthSettingsFailure('The strap is busy.'));
    await _pump(tester, fixture);
    final toggle = find.byWidgetPredicate(
      (widget) =>
          widget is TdToggle && widget.label == StrapCopy.shareHeartRate,
    );

    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    verify(
      () => fixture.settings.setSwitch(StrapHealthSetting.broadcast, true),
    ).called(1);
    expect(tester.widget<TdToggle>(toggle).value, isFalse);
    expect(find.text('The strap is busy.'), findsOneWidget);
  });

  testWidgets('many SpO2 choices and large text stay usable at 360 dp', (
    tester,
  ) async {
    final fixture = _connected()
      ..choices[StrapHealthSetting.lowSpo2Alert] = [
        for (var value = 80; value <= 95; value++) value,
      ]
      ..readings[StrapHealthSetting.stress] = const StrapHealthOff()
      ..readings[StrapHealthSetting.broadcast] = const StrapHealthOn();
    final controller = await fixture.putAndLoad();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 810);
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    // The added and changed cards alone: the page's battery hero does not fit
    // this scale.
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          SingleChildScrollView(
            padding: const EdgeInsets.all(TdSize.sp16),
            child: Column(
              children: [
                StrapReadingOffCard(
                  controller: controller,
                  setting: StrapHealthSetting.stress,
                ),
                StrapSpo2Card(
                  controller: controller,
                  locked: false,
                  lowAlertChoices: controller.lowAlertChoices,
                ),
                StrapSettingRows(controller: controller),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('95'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('95'));
    await tester.pump();

    verify(() => fixture.health.setLowAlert(95)).called(1);
  });
}
