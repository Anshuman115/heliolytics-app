// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/modules/data_dump/controllers/data_dump_controller.dart';
import 'package:heliolytics/modules/data_dump/views/data_dump_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../support/getx_test_helpers.dart';
import '../support/data_dump_test_support.dart';

void main() {
  late MockStrapDumpService service;
  var shares = 0;

  setUp(() {
    service = MockStrapDumpService();
    shares = 0;
    when(() => service.stop()).thenReturn(null);
  });
  tearDown(resetGetx);

  DataDumpController put({DataDumpOrigin origin = DataDumpOrigin.setup}) {
    final controller = DataDumpController(
      dump: service,
      origin: origin,
      share: (_) async {
        shares++;
        return const ShareResult('', ShareResultStatus.success);
      },
    );
    Get.put(controller);
    return controller;
  }

  Future<void> pump(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const DataDumpView(),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('ready from setup: the wizard header, Start dump and Skip', (
    tester,
  ) async {
    put();
    await pump(tester);

    expect(find.text('STEP 7 OF 7'), findsOneWidget);
    expect(find.text('Save a'), findsOneWidget);
    expect(find.text('data dump'), findsOneWidget);
    expect(
      find.text('A private copy of everything the strap holds.'),
      findsOneWidget,
    );
    expect(find.text('Phone'), findsOneWidget);
    expect(find.text('uploads'), findsOneWidget);
    expect(
      find.text('It never uploads and never moves your sync.'),
      findsOneWidget,
    );
    expect(find.text('WHAT IT KEEPS'), findsOneWidget);
    expect(find.text('for the record'), findsOneWidget);
    expect(find.text('Start dump'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);
  });

  testWidgets('ready from Settings: the back bar and no Skip', (tester) async {
    put(origin: DataDumpOrigin.settings);
    await pump(tester);

    expect(find.text('Data dump'), findsOneWidget);
    expect(find.text('STEP 7 OF 7'), findsNothing);
    expect(find.text('Skip'), findsNothing);
    expect(find.text('Start dump'), findsOneWidget);
  });

  testWidgets('Start dump runs the dump and saving shows its progress', (
    tester,
  ) async {
    final gate = Completer<DumpResult>();
    late void Function(DumpProgress) report;
    when(() => service.run(onProgress: any(named: 'onProgress'))).thenAnswer((
      invocation,
    ) {
      report =
          invocation.namedArguments[#onProgress] as void Function(DumpProgress);
      return gate.future;
    });
    put();
    await pump(tester);

    await tester.tap(find.text('Start dump'));
    await tester.pump();
    report(
      const DumpProgress(
        typesDone: 23,
        typesTotal: 48,
        bytes: 41000000,
        code: '0x07',
        page: 12,
      ),
    );
    await tester.pump();

    expect(find.text('Saving'), findsOneWidget);
    expect(find.text('your dump'), findsOneWidget);
    expect(find.text('Reading type 0x07, page 12.'), findsOneWidget);
    expect(find.text('23'), findsOneWidget);
    expect(find.text('of 48 types'), findsOneWidget);
    expect(find.text('41'), findsOneWidget);
    expect(find.text('MB so far'), findsOneWidget);
    expect(find.text('Keep the strap close and the app open.'), findsOneWidget);
    expect(find.text('Saving dump…'), findsOneWidget);
    expect(find.text('Stop'), findsOneWidget);
    expect(find.text('Skip'), findsNothing);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);

    await tester.tap(find.text('Stop'));
    await tester.pump();
    expect(find.text('Stopping…'), findsOneWidget);
    verify(() => service.stop()).called(1);

    gate.complete(dumpResult());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'saved: types, size, the cut short list, Export and Continue setup',
    (tester) async {
      when(() => service.run(onProgress: any(named: 'onProgress'))).thenAnswer(
        (_) async => dumpResult(
          cut: ['0x07', '0x2C'],
          complete: 46,
          typesOffered: 50,
        ),
      );
      put();
      await pump(tester);

      await tester.tap(find.text('Start dump'));
      await tester.pumpAndSettle();

      expect(find.text('Dump'), findsOneWidget);
      expect(find.text('saved'), findsOneWidget);
      expect(find.text('Kept on this phone only.'), findsOneWidget);
      expect(find.text('48'), findsOneWidget);
      expect(find.text('of 50 offered'), findsOneWidget);
      expect(find.text('61'), findsOneWidget);
      expect(find.text('MB raw'), findsOneWidget);
      expect(find.text('4.1'), findsOneWidget);
      expect(find.text('MB zipped'), findsOneWidget);
      expect(
        find.text('Cut short: 0x07 and 0x2C. Their bytes are kept.'),
        findsOneWidget,
      );
      expect(find.text('WHAT IT KEPT'), findsOneWidget);
      expect(find.text('all yours'), findsOneWidget);
      expect(find.text('Export'), findsOneWidget);
      expect(find.text('Continue setup'), findsOneWidget);

      await tester.tap(find.text('Export'));
      await tester.pumpAndSettle();
      expect(shares, 1);
    },
  );

  testWidgets('saved with an unreadable advertised list says types', (
    tester,
  ) async {
    when(
      () => service.run(onProgress: any(named: 'onProgress')),
    ).thenAnswer((_) async => dumpResult());
    put();
    await pump(tester);

    await tester.tap(find.text('Start dump'));
    await tester.pumpAndSettle();

    expect(find.text('types'), findsOneWidget);
    expect(find.textContaining('offered'), findsNothing);
  });

  testWidgets('saved from Settings has no Continue setup', (tester) async {
    when(
      () => service.run(onProgress: any(named: 'onProgress')),
    ).thenAnswer((_) async => dumpResult());
    put(origin: DataDumpOrigin.settings);
    await pump(tester);

    await tester.tap(find.text('Start dump'));
    await tester.pumpAndSettle();

    expect(find.text('Export'), findsOneWidget);
    expect(find.text('Continue setup'), findsNothing);
  });

  testWidgets(
    'stopped by a drop: the type, what is kept, Try again and Export',
    (tester) async {
      when(() => service.run(onProgress: any(named: 'onProgress'))).thenAnswer(
        (_) async => dumpResult(
          complete: 23,
          totalBytes: 41000000,
          zipBytes: 2600000,
          typesOffered: 35,
          stop: const DumpStop(DumpStopReason.disconnected, atType: '0x2C'),
        ),
      );
      put();
      await pump(tester);

      await tester.tap(find.text('Start dump'));
      await tester.pumpAndSettle();

      expect(find.text('stopped'), findsOneWidget);
      expect(find.text('The strap disconnected at type 0x2C.'), findsOneWidget);
      expect(find.text('23'), findsOneWidget);
      expect(find.text('of 35 offered'), findsOneWidget);
      expect(find.text('41'), findsOneWidget);
      expect(find.text('MB raw'), findsOneWidget);
      expect(find.text('2.6'), findsOneWidget);
      expect(find.text('MB zipped'), findsOneWidget);
      expect(
        find.text('What was read is kept. Try again near the phone.'),
        findsOneWidget,
      );
      expect(find.text('close by'), findsOneWidget);
      expect(find.text('Try again'), findsOneWidget);
      expect(find.text('Export what was saved'), findsOneWidget);
    },
  );

  testWidgets('stopped on a busy strap: no zip, so no Export', (tester) async {
    when(() => service.run(onProgress: any(named: 'onProgress'))).thenAnswer(
      (_) => Future.error(const BandUnavailable('Strap busy (sync)')),
    );
    put();
    await pump(tester);

    await tester.tap(find.text('Start dump'));
    await tester.pumpAndSettle();

    expect(find.text('The strap is busy with another job.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Export what was saved'), findsNothing);
  });

  testWidgets('a share failure replaces the hint line and keeps Export', (
    tester,
  ) async {
    when(
      () => service.run(onProgress: any(named: 'onProgress')),
    ).thenAnswer((_) async => dumpResult());
    final controller = DataDumpController(
      dump: service,
      origin: DataDumpOrigin.setup,
      share: (_) async => throw StateError('no share target'),
    );
    Get.put(controller);
    await pump(tester);
    await tester.tap(find.text('Start dump'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Export'));
    await tester.pumpAndSettle();

    expect(
      find.text('The share sheet did not open. Try Export again.'),
      findsOneWidget,
    );
    expect(find.text('Export'), findsOneWidget);
  });

  testWidgets('Skip and Continue setup go back to First sync', (tester) async {
    when(
      () => service.run(onProgress: any(named: 'onProgress')),
    ).thenAnswer((_) async => dumpResult());
    Get.put(DataDumpController(dump: service, origin: DataDumpOrigin.setup));
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.setupFirstSync,
        getPages: [
          GetPage<void>(
            name: Routes.setupFirstSync,
            page: () => const Text('first sync page'),
          ),
          GetPage<void>(
            name: Routes.dataDump,
            page: () => const DataDumpView(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    unawaited(Get.toNamed<void>(Routes.dataDump));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.setupFirstSync);

    unawaited(Get.toNamed<void>(Routes.dataDump));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Start dump'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue setup'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.setupFirstSync);
  });

  testWidgets('Android back during a run stops it and stays', (tester) async {
    final gate = Completer<DumpResult>();
    when(
      () => service.run(onProgress: any(named: 'onProgress')),
    ).thenAnswer((_) => gate.future);
    put();
    await pump(tester);
    await tester.tap(find.text('Start dump'));
    await tester.pump();

    await tester.binding.handlePopRoute();
    await tester.pump();

    verify(() => service.stop()).called(1);
    expect(find.text('Stopping\u2026'), findsOneWidget);

    gate.complete(dumpResult());
    await tester.pumpAndSettle();
  });
}
