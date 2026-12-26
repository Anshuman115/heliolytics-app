// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/error_messages.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/data/services/sync/upload_network_gate.dart';
import 'package:heliolytics/modules/strap/views/strap_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../sync_kinds/sync_kinds_test_support.dart';
import '../strap_test_support.dart';

Future<StrapFixture> _pump(
  WidgetTester tester, {
  required SyncRunSnapshot run,
  SyncKindsSnapshot? kinds,
  TdMode mode = TdMode.light,
  Duration lastSync = const Duration(minutes: 12),
  UploadHold? hold,
}) async {
  final fixture = StrapFixture(
    runState: run,
    kindsState: kinds,
    initialLastSyncAt: strapNow.subtract(lastSync),
    healthState: healthReady(reported: 85, choice: 85),
    initialHasPendingUpload: hold != null,
    initialUploadHeld: hold != null,
  );
  when(() => fixture.sync.uploadHold).thenReturn(hold);
  await fixture.putAndLoad();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 830);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 830),
        child: themed(mode, TdDayState.on, const StrapView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

SyncRunSnapshot _failed(SyncFailureCause cause, {bool pending = false}) =>
    stopped(
      SyncFailed(
        'Sync failed',
        cause: cause,
        hasPendingUpload: pending,
        canRetryUpload: pending,
      ),
    );

void main() {
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    group('Sync by kind on the Strap page, ${mode.name}', () {
      testWidgets('preparing: no kind yet, 0 of 16, the button busy', (
        tester,
      ) async {
        await _pump(
          tester,
          mode: mode,
          run: running(phase: SyncPhase.connecting),
          kinds: kindsWith(),
        );

        expect(find.text('Preparing'), findsOneWidget);
        expect(find.text('0 of 16'), findsOneWidget);
        expect(find.text('Details'), findsOneWidget);
        expect(find.text('Syncing'), findsOneWidget);
        expect(find.text('warming up'), findsOneWidget);
        expect(find.text('Synced 12m ago'), findsOneWidget);
      });

      testWidgets('syncing names the kind and counts the one pulled', (
        tester,
      ) async {
        await _pump(
          tester,
          mode: mode,
          run: running(progress: 61),
          kinds: kindsWith(
            done: [SyncKind.activity, SyncKind.heartRate],
            pulling: SyncKind.sleep,
          ),
        );

        expect(find.text('Syncing sleep'), findsOneWidget);
        expect(find.text('3 of 16'), findsOneWidget);
        expect(find.text('pulling sleep'), findsOneWidget);
        expect(find.text('61% pulled'), findsNothing);
        expect(find.text('Sync details'), findsNothing);
      });

      testWidgets('done: every kind in, no toast, strap entries stay', (
        tester,
      ) async {
        await _pump(
          tester,
          mode: mode,
          run: stopped(const SyncAccepted()),
          kinds: kindsWith(done: SyncKind.values),
          lastSync: Duration.zero,
        );

        expect(find.text('Synced just now'), findsOneWidget);
        expect(find.text('16 kinds'), findsOneWidget);
        expect(find.text('16 of 16'), findsOneWidget);
        expect(find.text('Sync now'), findsOneWidget);
        expect(find.text('all 16 in'), findsOneWidget);
        expect(find.text('Upload complete'), findsNothing);
        // The entries must stay after a sync, or every strap setting is
        // unreachable until the app restarts.
        expect(find.text('Battery'), findsOneWidget);
        expect(find.text('HR alerts'), findsOneWidget);
      });

      testWidgets('a dropped link shows the count and retries', (tester) async {
        final fixture = await _pump(
          tester,
          mode: mode,
          run: _failed(SyncFailureCause.linkDropped),
          kinds: kindsWith(done: firstKinds(6), failed: [SyncKind.hrRecovery]),
        );

        expect(find.text('Sync stopped'), findsOneWidget);
        expect(find.text('Link dropped \u00b7 6 of 16'), findsOneWidget);
        expect(find.text('Sync error'), findsOneWidget);
        expect(find.text('6 of 16'), findsOneWidget);
        expect(find.text('It tries again by itself.'), findsOneWidget);
        expect(find.text('Retry sync'), findsOneWidget);

        clearInteractions(fixture.sync);
        await tester.tap(find.text('Retry'));
        await tester.pump();

        verify(() => fixture.sync.manualSync()).called(1);
      });

      testWidgets('kinds on the phone and no network: upload waiting', (
        tester,
      ) async {
        await _pump(
          tester,
          mode: mode,
          run: const SyncRunSnapshot(
            outcome: SyncFailed(noInternetMessage, hasPendingUpload: true),
          ),
          kinds: kindsWith(done: SyncKind.values),
          lastSync: Duration.zero,
        );

        expect(find.text('Upload waiting'), findsOneWidget);
        expect(find.text('No internet \u00b7 16 kinds ready'), findsOneWidget);
        expect(find.text('Synced just now'), findsOneWidget);
        expect(find.text('Saved on phone'), findsOneWidget);
        expect(find.text('16 of 16'), findsOneWidget);
        expect(find.text('safe on phone'), findsOneWidget);
        expect(find.text('Sync now'), findsOneWidget);
      });
    });

    testWidgets('an upload held by a choice says what it waits for, '
        '${mode.name}', (tester) async {
      for (final (hold, title) in [
        (UploadHold.waitingForWifi, 'Waiting for Wi-Fi'),
        (UploadHold.afterSyncOff, 'Upload waiting'),
      ]) {
        await _pump(tester, mode: mode, run: const SyncRunSnapshot(), hold: hold);

        expect(find.text(title), findsOneWidget);
        expect(find.textContaining('No internet'), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        resetGetx();
      }
    });

    group('Sync failures on the Strap page, ${mode.name}', () {
      const twoDays = Duration(days: 2);

      testWidgets('the link dropped before any kind', (tester) async {
        await _pump(
          tester,
          mode: mode,
          run: _failed(SyncFailureCause.linkDropped),
          kinds: kindsWith(),
          lastSync: twoDays,
        );

        expect(find.text('Sync interrupted'), findsOneWidget);
        expect(find.text('Strap lost during sync.'), findsOneWidget);
        expect(find.text('Disconnected'), findsOneWidget);
        expect(find.text('Last battery reading.'), findsOneWidget);
        expect(find.text('Reconnect'), findsOneWidget);
        expect(find.text('Details'), findsNothing);
      });

      testWidgets('a stop with no typed cause', (tester) async {
        await _pump(
          tester,
          mode: mode,
          run: _failed(SyncFailureCause.other),
          lastSync: twoDays,
        );

        expect(find.text('Sync failed'), findsOneWidget);
        expect(find.text('Export did not finish.'), findsOneWidget);
        expect(find.text('Sync error'), findsOneWidget);
        expect(find.text('No new export yet.'), findsOneWidget);
        expect(find.text('Retry'), findsOneWidget);
      });

      testWidgets('the strap settings could not be read', (tester) async {
        await _pump(
          tester,
          mode: mode,
          run: _failed(SyncFailureCause.strapSettings),
          lastSync: twoDays,
        );

        expect(find.text('Strap settings error'), findsOneWidget);
        expect(find.text('Could not read settings.'), findsOneWidget);
        expect(find.text('Settings unavailable'), findsOneWidget);
        expect(find.text('Showing last strap settings.'), findsOneWidget);
        expect(find.text('read again'), findsOneWidget);
        // The primary action and the secondary row both read again.
        expect(find.text('Read again'), findsNWidgets(2));
      });

      testWidgets('the strap running its own workout says so', (tester) async {
        await _pump(
          tester,
          mode: mode,
          run: _failed(SyncFailureCause.bandBusy),
          lastSync: twoDays,
        );

        expect(find.text('Strap unavailable'), findsOneWidget);
        expect(
          find.text('Stop the workout on the strap, then retry.'),
          findsOneWidget,
        );
        expect(find.text('Busy'), findsOneWidget);
        expect(find.text('Retry sync'), findsOneWidget);
        expect(find.text('Status'), findsNothing);
      });
    });
  }

  testWidgets('without per-kind data a run keeps the progress bar card', (
    tester,
  ) async {
    await _pump(tester, run: running(progress: 61));

    expect(find.text('Syncing 61%'), findsOneWidget);
    expect(find.text('61% pulled'), findsOneWidget);
    expect(find.text('Sync details'), findsOneWidget);
    expect(find.text('Details'), findsNothing);
  });
}
