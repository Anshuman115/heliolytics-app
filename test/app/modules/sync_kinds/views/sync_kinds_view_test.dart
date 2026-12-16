// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/setup/controllers/sync_interrupted_controller.dart';
import 'package:heliolytics/app/modules/setup/views/sync_interrupted_view.dart';
import 'package:heliolytics/app/modules/sync_kinds/views/sync_kinds_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../../strap/strap_test_support.dart' show running;
import '../sync_kinds_test_support.dart';

Future<void> _loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<SyncKindsFixture> _pump(
  WidgetTester tester,
  SyncKindsFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const SyncKindsView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return fixture;
}

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    group('Sync details, ${mode.name}', () {
      testWidgets('lists the sixteen kinds in OpenPencil order', (tester) async {
        await _pump(tester, SyncKindsFixture(), mode: mode);

        for (final kind in SyncKind.values) {
          expect(find.text(kind.label), findsOneWidget, reason: kind.label);
        }
        expect(find.text('0/16'), findsOneWidget);
        expect(find.text('\u2014'), findsNWidgets(16));
        expect(find.text('Cancel sync'), findsNothing);
      });

      testWidgets('while a kind pulls it shows its progress and the chip', (
        tester,
      ) async {
        await _pump(
          tester,
          SyncKindsFixture(
            kindsState: kindsWith(
              done: [SyncKind.activity, SyncKind.heartRate],
              pulling: SyncKind.sleep,
              rowsByKind: {SyncKind.activity: 2880},
            ),
            runState: running(progress: 61),
          ),
          mode: mode,
        );

        expect(find.text('3/16'), findsOneWidget);
        expect(find.text('sleep'), findsOneWidget);
        expect(find.text('61%'), findsOneWidget);
        expect(find.text('2,880'), findsOneWidget);
        expect(find.text('1,440'), findsOneWidget);
        expect(find.text('\u2014'), findsNWidgets(13));
      });

      testWidgets('one failed kind: banner, chip and a retry on its row', (
        tester,
      ) async {
        final fixture = await _pump(
          tester,
          SyncKindsFixture(
            kindsState: kindsWith(
              done: allKindsBut({SyncKind.breathingRate}),
              failed: [SyncKind.breathingRate],
            ),
          ),
          mode: mode,
        );

        expect(find.text('1 kind failed'), findsOneWidget);
        expect(find.text('Breathing rate \u00b7 rest synced'), findsOneWidget);
        expect(find.text('15/16'), findsOneWidget);
        expect(find.text('1 failed'), findsOneWidget);
        expect(find.text('Failed'), findsOneWidget);
        expect(find.text('Retry'), findsNWidgets(2));

        // The row's own retry and the banner's start the same one sync.
        fixture.connectGate = Completer<void>();
        await tester.tap(find.text('Retry').last);
        await tester.pump();
        await tester.tap(find.text('Retry').first);
        await tester.pump();

        verify(() => fixture.sync.connect()).called(1);
        fixture.connectGate!.complete();
        await tester.pumpAndSettle();
      });

      testWidgets('every kind done: the count and the rows, no chip', (
        tester,
      ) async {
        await _pump(
          tester,
          SyncKindsFixture(kindsState: kindsWith(done: SyncKind.values)),
          mode: mode,
        );

        expect(find.text('16/16'), findsOneWidget);
        expect(find.text('1,440'), findsNWidgets(16));
        expect(find.text('Retry'), findsNothing);
        expect(find.textContaining('failed'), findsNothing);
      });

      testWidgets('rows the server has not answered for show the size', (
        tester,
      ) async {
        final kinds = SyncKindsSnapshot([
          for (final kind in SyncKind.values)
            SyncKindEntry(
              kind: kind,
              status: SyncKindStatus.done,
              bytes: kind == SyncKind.sleep ? 42 * 1024 : 812,
            ),
        ], hasRun: true);
        await _pump(tester, SyncKindsFixture(kindsState: kinds), mode: mode);

        expect(find.text('42 KB'), findsOneWidget);
        expect(find.text('812 B'), findsNWidgets(15));
      });
    });
  }

  testWidgets('Sync interrupted offers Reconnect and runs the first sync', (
    tester,
  ) async {
    final fixture = SyncKindsFixture();
    when(
      () => fixture.sync.startSetupSync(),
    ).thenAnswer((_) async => const SyncNothingNew());
    Get.put(SyncInterruptedController(sync: fixture.sync));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        home: themed(TdMode.light, TdDayState.on, const SyncInterruptedView()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('STEP 5 OF 5'), findsOneWidget);
    expect(find.text('interrupted'), findsOneWidget);
    expect(find.text('Strap disconnected'), findsOneWidget);
    expect(find.text('Reconnect to sync 20 days.'), findsOneWidget);
    expect(find.text('Your range is saved.'), findsOneWidget);

    await tester.tap(find.text('Reconnect'));
    await tester.pump();

    verify(() => fixture.sync.startSetupSync()).called(1);
    Get.closeAllSnackbars();
    await tester.pumpAndSettle();
  });
}
