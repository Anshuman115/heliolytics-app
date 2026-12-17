// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/services/sync/pending_upload.dart';
import 'package:heliolytics/app/modules/upload_queue/views/upload_queue_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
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
        expect(find.text('counting nights'), findsOneWidget);
        expect(find.text('nights'), findsNothing);
        expect(find.text('Upload now'), findsNothing);
      });

      testWidgets('empty draws the caught up hero and both switches', (
        tester,
      ) async {
        await _pump(tester, UploadQueueFixture(), mode: mode);

        expect(find.text('0'), findsOneWidget);
        expect(find.text('nights'), findsOneWidget);
        expect(find.text('waiting'), findsOneWidget);
        expect(find.text('All uploaded'), findsOneWidget);
        expect(find.text('LAST 7 NIGHTS'), findsNothing);
        expect(find.text('Wi-Fi only'), findsOneWidget);
        expect(find.text('Saves mobile data'), findsOneWidget);
        expect(find.text('Upload after sync'), findsOneWidget);
        expect(find.text('Sends each night'), findsOneWidget);
        expect(find.text('all caught up'), findsOneWidget);
        expect(find.byType(TdToggle), findsNWidgets(2));
        expect(find.text('Upload now'), findsNothing);
      });

      testWidgets('three waiting draws the nights, the button and the switch', (
        tester,
      ) async {
        await _pump(tester, UploadQueueFixture(summary: waiting), mode: mode);

        expect(find.text('3'), findsOneWidget);
        expect(find.text('nights'), findsOneWidget);
        expect(find.text('waiting'), findsOneWidget);
        expect(find.text('5.3 MB on phone'), findsOneWidget);
        expect(find.text('Oldest Fri 27'), findsOneWidget);
        expect(find.text('Sun 29 Nov'), findsOneWidget);
        expect(find.text('Sat 28 Nov'), findsOneWidget);
        expect(find.text('Fri 27 Nov'), findsOneWidget);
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
        expect(find.text('Sat 28 Nov'), findsOneWidget);
        expect(find.text('Sun 29 Nov'), findsOneWidget);
        expect(find.text('Sending'), findsOneWidget);
        expect(find.text('Waiting'), findsOneWidget);
        expect(find.text('1.1 MB'), findsOneWidget);
        expect(find.text('0.8 MB'), findsOneWidget);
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
        expect(find.text('Mobile data is off'), findsOneWidget);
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

        expect(find.text('3 nights uploaded'), findsOneWidget);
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
    expect(find.text('nights'), findsOneWidget);
    expect(find.text('waiting'), findsOneWidget);
    expect(find.text('2.3 MB on phone'), findsOneWidget);
    expect(find.text('Oldest Thu 26'), findsOneWidget);
    expect(find.text('5.3 MB on phone'), findsNothing);
    expect(find.text('Oldest Fri 27'), findsNothing);
  });

  testWidgets('one waiting part reads 1 night and lists only that part', (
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
    expect(find.text('night'), findsOneWidget);
    expect(find.text('nights'), findsNothing);
    expect(find.text('waiting'), findsOneWidget);
    expect(find.text('0.1 MB on phone'), findsOneWidget);
    expect(find.text('Oldest Thu 17'), findsOneWidget);
    expect(find.text('Thu 17 Dec'), findsOneWidget);
    expect(find.text('0.1 MB'), findsOneWidget);
    expect(find.text('Sun 29 Nov'), findsNothing);
    expect(find.text('Sleep \u00b7 HR \u00b7 steps'), findsNothing);
    expect(find.text('LAST 7 NIGHTS'), findsNothing);
  });

  testWidgets('a part saved without a time is labelled Saved upload', (
    tester,
  ) async {
    final summary = PendingUploadSummary(
      parts: 1,
      items: const [PendingPartSummary(bytes: 100000)],
      bytes: 100000,
      totalBytes: 100000,
    );
    await _pump(tester, UploadQueueFixture(summary: summary));

    expect(find.text('Saved upload'), findsOneWidget);
    expect(find.text('0.1 MB'), findsOneWidget);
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
        expect(find.text('3 nights uploaded'), findsOneWidget);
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
      expect(find.text('3 nights uploaded'), findsOneWidget);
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

    testWidgets('a tap on the toast shows the caught up page', (tester) async {
      await _pump(tester, UploadQueueFixture(), sentNights: 3);

      await tester.tap(find.text('3 nights uploaded'));
      await tester.pumpAndSettle();

      expect(find.text('3 nights uploaded'), findsNothing);
      expect(find.text('all caught up'), findsOneWidget);
    });
  });
}
