// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/services/sync/pending_upload.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/upload_queue/controllers/upload_queue_controller.dart';
import 'package:heliolytics/modules/upload_queue/views/upload_queue_copy.dart';
import 'package:heliolytics/modules/upload_queue/views/upload_queue_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_settings.dart';
import '../../../support/test_server.dart';
import '../upload_queue_test_support.dart';

Future<UploadQueueFixture> _pump(
  WidgetTester tester,
  UploadQueueFixture fixture, {
  TdMode mode = TdMode.light,
  int? sentNights,
}) async {
  final controller = fixture.put();
  if (sentNights != null) controller.sentNights.value = sentNights;
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const UploadQueueView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('a refusal is never drawn with nothing waiting', (tester) async {
    final fixture = await _pump(tester, UploadQueueFixture(summary: waiting));
    Get.find<UploadQueueController>().refusal.value = 'Wait for the sync.';
    await tester.pump();
    expect(find.text('Wait for the sync.'), findsOneWidget);

    fixture.summaryRx.value = PendingUploadSummary.none;
    await tester.pump();
    expect(find.text('Wait for the sync.'), findsNothing);
  });

  for (final mode in TdMode.values) {
    group('Upload queue, ${mode.name}', () {
      testWidgets('loading draws the shapes and the counting note', (
        tester,
      ) async {
        await _pump(
          tester,
          UploadQueueFixture(summary: waiting)..restoreGate = Completer<void>(),
          mode: mode,
        );

        expect(find.text('UPLOAD QUEUE'), findsOneWidget);
        expect(find.text('counting uploads'), findsOneWidget);
        expect(find.text('uploads'), findsNothing);
        expect(find.text('Upload now'), findsNothing);
      });

      testWidgets('empty draws the caught up hero and both switches', (
        tester,
      ) async {
        await _pump(tester, UploadQueueFixture(), mode: mode);

        expect(find.text('0'), findsOneWidget);
        expect(find.text('uploads'), findsOneWidget);
        expect(find.text('waiting'), findsOneWidget);
        expect(find.text('All uploaded'), findsOneWidget);
        expect(find.text('LAST 7 NIGHTS'), findsNothing);
        expect(find.text('Wi-Fi only'), findsOneWidget);
        expect(find.text('Saves mobile data'), findsOneWidget);
        expect(find.text('Upload after sync'), findsOneWidget);
        expect(find.text('Sends when a sync ends'), findsOneWidget);
        expect(find.text('all caught up'), findsOneWidget);
        expect(find.byType(TdToggle), findsNWidgets(2));
        expect(find.text('Upload now'), findsNothing);
      });

      testWidgets('three waiting draws the uploads, the button and the switch', (
        tester,
      ) async {
        await _pump(tester, UploadQueueFixture(summary: waiting), mode: mode);

        expect(find.text('3'), findsOneWidget);
        expect(find.text('uploads'), findsOneWidget);
        expect(find.text('waiting'), findsOneWidget);
        expect(find.text('5.3 MB on phone'), findsOneWidget);
        expect(find.text('Oldest Fri 27'), findsOneWidget);
        expect(find.text('Saved Sun 29 Nov'), findsOneWidget);
        expect(find.text('Saved Sat 28 Nov'), findsOneWidget);
        expect(find.text('Saved Fri 27 Nov'), findsOneWidget);
        expect(find.text('Sleep \u00b7 HR \u00b7 steps'), findsNothing);
        expect(find.text('LAST 7 NIGHTS'), findsNothing);
        expect(find.text('1.8 MB'), findsOneWidget);
        expect(find.text('2.1 MB'), findsOneWidget);
        expect(find.text('1.4 MB'), findsOneWidget);
        expect(find.text('Upload now'), findsOneWidget);
        expect(find.text('Wi-Fi only'), findsOneWidget);
        expect(find.byType(TdToggle), findsOneWidget);
        expect(find.text('Upload after sync'), findsNothing);
        expect(find.text('safe on phone'), findsOneWidget);
      });

      testWidgets('uploading draws the sending and waiting parts', (
        tester,
      ) async {
        await _pump(
          tester,
          UploadQueueFixture(summary: sending, run: uploadingRun),
          mode: mode,
        );

        expect(find.text('2'), findsOneWidget);
        expect(find.text('left'), findsOneWidget);
        expect(find.text('Uploading'), findsOneWidget);
        expect(find.text('3.4 of 5.3 MB'), findsOneWidget);
        expect(find.text('Saved Sat 28 Nov'), findsOneWidget);
        expect(find.text('Saved Sun 29 Nov'), findsOneWidget);
        expect(find.text('Sending'), findsOneWidget);
        expect(find.text('Waiting'), findsOneWidget);
        expect(find.text('1.1 MB'), findsOneWidget);
        expect(find.text('800.0 KB'), findsOneWidget);
        expect(find.byType(TdDot), findsNothing);
        expect(find.text('almost there'), findsOneWidget);
        expect(find.text('Upload now'), findsNothing);
        expect(find.byType(TdToggle), findsNothing);
      });

      testWidgets('uploading below 60 per cent has no note', (tester) async {
        await _pump(
          tester,
          UploadQueueFixture(
            summary: const PendingUploadSummary(
              parts: 2,
              bytes: 5300000,
              sentBytes: 1000000,
              totalBytes: 5300000,
            ),
            run: uploadingRun,
          ),
          mode: mode,
        );

        expect(find.text('Uploading'), findsOneWidget);
        expect(find.text('almost there'), findsNothing);
      });

      testWidgets('failed draws the banner, the parts and the retry', (
        tester,
      ) async {
        await _pump(
          tester,
          UploadQueueFixture(summary: waiting, run: failedRun),
          mode: mode,
        );

        expect(find.text('Upload failed'), findsOneWidget);
        expect(find.text('Cloud rejected \u00b7 1 of 3'), findsOneWidget);
        expect(find.text('1 failed'), findsOneWidget);
        expect(find.text('5.3 MB kept'), findsOneWidget);
        expect(find.text('Couldn\u2019t send'), findsNothing);
        expect(find.text('Retry'), findsOneWidget);
        expect(find.text('Retry upload'), findsOneWidget);
        expect(find.text('nothing is lost'), findsOneWidget);
        expect(find.byType(TdToggle), findsNothing);
      });

      testWidgets('offline draws the banner and a disabled upload button', (
        tester,
      ) async {
        final fixture = UploadQueueFixture(summary: waiting);
        fixture.connectivity.markSavedCopy(DateTime.utc(2026, 11, 30));
        await _pump(tester, fixture, mode: mode);

        expect(find.text('You\u2019re offline'), findsOneWidget);
        expect(find.text('Sends when back online'), findsOneWidget);
        expect(find.text('No network'), findsOneWidget);
        expect(find.text('5.3 MB kept'), findsOneWidget);
        expect(find.text('Upload now'), findsOneWidget);
        expect(find.text('will send later'), findsOneWidget);
        expect(find.byType(TdToggle), findsNothing);
      });

      testWidgets('Wi-Fi only draws the banner, the size and the switch', (
        tester,
      ) async {
        await _pump(
          tester,
          UploadQueueFixture(
            summary: waiting,
            connection: ConnectivityResult.mobile,
          ),
          mode: mode,
        );

        expect(find.text('Waiting for Wi-Fi'), findsOneWidget);
        expect(find.text('Wi-Fi only is on'), findsOneWidget);
        expect(find.text('Wi-Fi only'), findsNWidgets(2));
        expect(find.text('5.3 MB'), findsOneWidget);
        expect(find.text('home soon'), findsOneWidget);
        expect(find.byType(TdToggle), findsOneWidget);
        expect(find.text('Use data'), findsOneWidget);
        expect(find.text('Use mobile data once'), findsOneWidget);
        expect(find.text('Upload now'), findsNothing);
      });

      testWidgets('sent draws the toast over the caught up hero', (
        tester,
      ) async {
        await _pump(tester, UploadQueueFixture(), mode: mode, sentNights: 3);

        expect(find.text('3 uploads sent'), findsOneWidget);
        expect(find.text('Just now'), findsOneWidget);
        expect(find.text('All uploaded'), findsOneWidget);
        expect(find.text('LAST 7 NIGHTS'), findsNothing);
        expect(find.byType(TdToggle), findsNothing);
        expect(find.text('all caught up'), findsNothing);
      });
    });
  }

  testWidgets('page values equal the pending upload values', (tester) async {
    final summary = PendingUploadSummary(
      parts: 2,
      bytes: 2345678,
      totalBytes: 2345678,
      oldestAt: DateTime.utc(2026, 11, 26, 6, 30),
    );
    await _pump(
      tester,
      UploadQueueFixture(summary: summary),
      mode: TdMode.light,
    );

    expect(find.text('2'), findsOneWidget);
    expect(find.text('uploads'), findsOneWidget);
    expect(find.text('waiting'), findsOneWidget);
    expect(find.text('2.3 MB on phone'), findsOneWidget);
    expect(find.text('Oldest Thu 26'), findsOneWidget);
    expect(find.text('5.3 MB on phone'), findsNothing);
    expect(find.text('Oldest Fri 27'), findsNothing);
  });

  testWidgets('one waiting part reads 1 upload and lists only that part', (
    tester,
  ) async {
    final summary = PendingUploadSummary(
      parts: 1,
      items: [
        PendingPartSummary(
          bytes: 100000,
          savedAt: DateTime.utc(2026, 12, 17, 6),
        ),
      ],
      bytes: 100000,
      totalBytes: 100000,
      oldestAt: DateTime.utc(2026, 12, 17, 6),
    );
    await _pump(tester, UploadQueueFixture(summary: summary));

    expect(find.text('1'), findsOneWidget);
    expect(find.text('upload'), findsOneWidget);
    expect(find.text('uploads'), findsNothing);
    expect(find.text('waiting'), findsOneWidget);
    expect(find.text('100.0 KB on phone'), findsOneWidget);
    expect(find.text('Oldest Thu 17'), findsOneWidget);
    expect(find.text('Saved Thu 17 Dec'), findsOneWidget);
    expect(find.text('100.0 KB'), findsOneWidget);
    expect(find.text('Saved Sun 29 Nov'), findsNothing);
    expect(find.text('Sleep \u00b7 HR \u00b7 steps'), findsNothing);
    expect(find.text('LAST 7 NIGHTS'), findsNothing);
  });

  testWidgets('a part saved without a time is labelled Saved upload', (
    tester,
  ) async {
    final summary = const PendingUploadSummary(
      parts: 1,
      items: [PendingPartSummary(bytes: 100000)],
      bytes: 100000,
      totalBytes: 100000,
    );
    await _pump(tester, UploadQueueFixture(summary: summary));

    expect(find.text('Saved upload'), findsOneWidget);
    expect(find.text('100.0 KB'), findsOneWidget);
  });

  group('blocked uploads', () {
    testWidgets('blocked only is not caught up and offers no upload', (
      tester,
    ) async {
      await _pump(tester, UploadQueueFixture(summary: blockedOnly));

      expect(find.text('1'), findsOneWidget);
      expect(find.text('upload'), findsOneWidget);
      expect(find.text('blocked'), findsOneWidget);
      expect(find.text('Not sent'), findsOneWidget);
      expect(find.text('44.2 KB kept'), findsOneWidget);
      expect(find.text('1 upload blocked'), findsOneWidget);
      expect(
        find.textContaining('already holds a different upload'),
        findsOneWidget,
      );
      expect(find.textContaining('Sync again'), findsOneWidget);
      expect(find.text('kept on phone'), findsOneWidget);
      expect(find.text('All uploaded'), findsNothing);
      expect(find.text('all caught up'), findsNothing);
      expect(find.text('0.0 MB'), findsNothing);
      expect(find.text('Upload now'), findsNothing);
      expect(find.text('Retry upload'), findsNothing);
      expect(find.text('Retry'), findsNothing);
      expect(find.byType(TdToggle), findsNWidgets(2));
    });

    testWidgets('another account reads differently from a 409', (tester) async {
      await _pump(tester, UploadQueueFixture(summary: blockedOtherAccount));

      expect(find.text('2'), findsOneWidget);
      expect(find.text('uploads'), findsOneWidget);
      expect(find.text('2 uploads blocked'), findsOneWidget);
      expect(find.textContaining('another Cloud account'), findsOneWidget);
      expect(find.textContaining('different upload'), findsNothing);
      expect(find.text('44.2 KB kept'), findsOneWidget);
      expect(find.text('Upload now'), findsNothing);
    });

    testWidgets('a code the server names is shown as its own cause', (
      tester,
    ) async {
      await _pump(
        tester,
        UploadQueueFixture(
          summary: const PendingUploadSummary(
            blockedParts: 1,
            blockedBytes: 512,
            blockedCode: 'bad_session',
          ),
        ),
      );

      expect(find.textContaining('refused it (bad_session)'), findsOneWidget);
      expect(find.text('512 B kept'), findsOneWidget);
    });

    testWidgets('blocked beside waiting keeps the send and shows the block', (
      tester,
    ) async {
      final fixture = UploadQueueFixture(summary: waitingAndBlocked);
      await _pump(tester, fixture);

      expect(find.text('3'), findsOneWidget);
      expect(find.text('waiting'), findsOneWidget);
      expect(find.text('5.3 MB on phone'), findsOneWidget);
      expect(find.text('1 upload blocked'), findsOneWidget);
      expect(
        find.textContaining('44.2 KB stays on this phone'),
        findsOneWidget,
      );
      expect(find.text('Upload now'), findsOneWidget);
      expect(find.text('All uploaded'), findsNothing);

      await tester.ensureVisible(find.text('Upload now'));
      await tester.tap(find.text('Upload now'));
      await tester.pump();

      expect(fixture.retries, 1);
    });

    testWidgets('what the others sent shows beside the block that stays', (
      tester,
    ) async {
      final fixture = UploadQueueFixture(summary: waitingAndBlocked);
      fixture.retryOutcome = () {
        fixture.summaryRx.value = blockedOnly;
        return const SyncAccepted();
      };
      await _pump(tester, fixture);

      await tester.ensureVisible(find.text('Upload now'));
      await tester.tap(find.text('Upload now'));
      await tester.pumpAndSettle();

      expect(find.text('3 uploads sent'), findsOneWidget);
      expect(find.text('1 upload blocked'), findsOneWidget);
      expect(find.text('Not sent'), findsOneWidget);
      expect(find.text('All uploaded'), findsNothing);
      expect(find.text('Upload now'), findsNothing);
    });

    testWidgets('nothing blocked and nothing waiting is still caught up', (
      tester,
    ) async {
      await _pump(tester, UploadQueueFixture());

      expect(find.text('All uploaded'), findsOneWidget);
      expect(find.textContaining('blocked'), findsNothing);
      expect(find.text('Not sent'), findsNothing);
    });
  });

  testWidgets('Upload now sends the waiting upload through the retry', (
    tester,
  ) async {
    final fixture = UploadQueueFixture(summary: waiting);
    await _pump(tester, fixture);

    await tester.tap(find.text('Upload now'));
    await tester.pump();

    expect(fixture.retries, 1);
  });

  group('taps', () {
    testWidgets(
      'Upload now sends once and a second tap while busy does nothing',
      (tester) async {
        final fixture = UploadQueueFixture(summary: waiting)
          ..emptyOnRetry()
          ..retryGate = Completer<void>();
        await _pump(tester, fixture);

        await tester.tap(find.text('Upload now'));
        await tester.tap(find.text('Upload now'));
        await tester.pump();

        expect(fixture.retries, 1);

        fixture.retryGate!.complete();
        await tester.pumpAndSettle();

        expect(fixture.retries, 1);
        expect(find.text('3 uploads sent'), findsOneWidget);
      },
    );

    testWidgets(
      'the failed banner Retry and the Retry upload button share one send',
      (tester) async {
        final fixture = UploadQueueFixture(summary: waiting, run: failedRun)
          ..emptyOnRetry()
          ..retryGate = Completer<void>();
        await _pump(tester, fixture);

        await tester.tap(find.text('Retry'));
        await tester.tap(find.text('Retry upload'));
        await tester.tap(find.text('Retry'));
        await tester.pump();

        expect(fixture.retries, 1);

        fixture.retryGate!.complete();
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'the offline banner Retry sends once and the button stays off',
      (tester) async {
        final fixture = UploadQueueFixture(summary: waiting)
          ..emptyOnRetry()
          ..retryGate = Completer<void>();
        fixture.connectivity.markSavedCopy(DateTime.utc(2026, 11, 30));
        await _pump(tester, fixture);

        await tester.tap(find.text('Upload now'));
        await tester.pump();
        expect(fixture.retries, 0);

        await tester.tap(find.text('Retry'));
        await tester.tap(find.text('Retry'));
        await tester.pump();

        expect(fixture.retries, 1);

        fixture.retryGate!.complete();
        await tester.pumpAndSettle();
      },
    );

    testWidgets('Use mobile data once sends once; Wi-Fi only stays on', (
      tester,
    ) async {
      final fixture = UploadQueueFixture(
        summary: waiting,
        connection: ConnectivityResult.mobile,
      )..emptyOnRetry();
      await _pump(tester, fixture);

      await tester.tap(find.text('Use mobile data once'));
      await tester.pumpAndSettle();

      expect(fixture.onceRetries, 1);
      expect(fixture.preferences.wifiOnly.value, isTrue);
      expect(find.text('3 uploads sent'), findsOneWidget);
    });

    testWidgets('the Use data banner action sends once over mobile data', (
      tester,
    ) async {
      final fixture = UploadQueueFixture(
        summary: waiting,
        connection: ConnectivityResult.mobile,
      )..emptyOnRetry();
      await _pump(tester, fixture);

      await tester.tap(find.text('Use data'));
      await tester.pumpAndSettle();

      expect(fixture.onceRetries, 1);
    });

    testWidgets('the Wi-Fi only switch is saved', (tester) async {
      final fixture = UploadQueueFixture(summary: waiting);
      await _pump(tester, fixture);

      await tester.tap(find.byType(TdToggle));
      await tester.pumpAndSettle();

      expect(fixture.preferences.wifiOnly.value, isFalse);
    });

    testWidgets('the upload after sync switch is saved', (tester) async {
      final fixture = UploadQueueFixture();
      await _pump(tester, fixture);

      await tester.tap(find.byType(TdToggle).at(1));
      await tester.pumpAndSettle();

      expect(fixture.preferences.afterSync.value, isFalse);
    });

    testWidgets('a choice that is not saved says so until a save works', (
      tester,
    ) async {
      final platform = RecordingSettingsPlatform();
      final fixture = UploadQueueFixture(
        store: await openRecordingSettings(platform),
      );
      await _pump(tester, fixture);

      platform.failWrites = true;
      await tester.tap(find.byType(TdToggle).at(1));
      await tester.pumpAndSettle();
      expect(find.text(UploadQueueCopy.choiceNotSaved), findsOneWidget);
      expect(find.text(UploadQueueCopy.afterSyncSub), findsNothing);
      expect(tester.widget<TdToggle>(find.byType(TdToggle).at(1)).value, isTrue);

      platform.failWrites = false;
      await tester.tap(find.byType(TdToggle).at(1));
      await tester.pumpAndSettle();
      expect(find.text(UploadQueueCopy.choiceNotSaved), findsNothing);
      expect(
        tester.widget<TdToggle>(find.byType(TdToggle).at(1)).value,
        isFalse,
      );
    });

    testWidgets('a refused sign-in offers Sign in and no send', (tester) async {
      final fixture = UploadQueueFixture(summary: waiting, run: failedRun);
      fixture.server.expire(testToken);
      await _pump(tester, fixture);

      expect(find.text(UploadQueueCopy.signedOutTitle), findsOneWidget);
      expect(find.text(UploadQueueCopy.signIn), findsOneWidget);
      expect(find.text(UploadQueueCopy.uploadNow), findsNothing);
      expect(find.text(UploadQueueCopy.retryUpload), findsNothing);
      expect(find.text('5.3 MB kept'), findsOneWidget);
    });

    testWidgets('no automatic send is promised while it is off', (
      tester,
    ) async {
      final fixture = UploadQueueFixture(
        summary: waiting,
        uploadAfterSync: false,
      );
      await _pump(tester, fixture);
      expect(find.text(UploadQueueCopy.manualTitle), findsOneWidget);
      expect(find.text(UploadQueueCopy.manualSub), findsOneWidget);

      fixture.connectivity.markSavedCopy(DateTime.utc(2026, 11, 30));
      await tester.pumpAndSettle();
      expect(find.text(UploadQueueCopy.offlineManualSub), findsOneWidget);
      expect(find.text(UploadQueueCopy.offlineSub), findsNothing);
      expect(find.text(UploadQueueCopy.noteOffline), findsNothing);
    });

    testWidgets('a send that is refused shows why and can be sent again', (
      tester,
    ) async {
      final fixture = UploadQueueFixture(summary: waiting);
      fixture.retryOutcome = () => const SyncFailed('A sync is running.');
      await _pump(tester, fixture);

      await tester.tap(find.text('Upload now'));
      await tester.pumpAndSettle();
      expect(find.text('A sync is running.'), findsOneWidget);

      fixture.emptyOnRetry();
      await tester.tap(find.text('Upload now'));
      await tester.pumpAndSettle();
      expect(find.text('A sync is running.'), findsNothing);
      expect(find.text('3 uploads sent'), findsOneWidget);
    });

    testWidgets('a tap on the toast shows the caught up page', (tester) async {
      await _pump(tester, UploadQueueFixture(), sentNights: 3);

      await tester.tap(find.text('3 uploads sent'));
      await tester.pumpAndSettle();

      expect(find.text('3 uploads sent'), findsNothing);
      expect(find.text('all caught up'), findsOneWidget);
    });
  });
}
