import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/setup/controllers/first_sync_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));
  tearDown(resetGetx);

  testWidgets('start runs the setup sync once and shows its message', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.firstSyncController();
    Get.put(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    unawaited(controller.start());
    await tester.pumpAndSettle();

    expect(controller.starting.value, isTrue);
    verify(() => services.sync.startSetupSync()).called(1);
    expect(Get.currentRoute, Routes.home);
    expect(find.text('Upload complete'), findsOneWidget);

    Get.closeAllSnackbars();
    await tester.pumpAndSettle();
  });

  testWidgets('a link drop during the first sync opens the interrupted page', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final gate = Completer<SyncRunOutcome>();
    when(() => services.sync.startSetupSync()).thenAnswer((_) => gate.future);
    final controller = FirstSyncController(sync: services.sync);
    Get.put(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    unawaited(controller.start());
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.home);

    gate.complete(
      const SyncFailed(
        'Strap disconnected during sync. Reconnect and retry.',
        cause: SyncFailureCause.linkDropped,
      ),
    );
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.syncInterrupted);
    expect(find.text('interrupted'), findsOneWidget);
  });

  testWidgets('Save a data dump first opens the dump from setup', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.firstSyncController();
    Get.put(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    controller.openDataDump();
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.dataDump);
    expect(Get.arguments, DataDumpOrigin.setup);
    verifyNever(() => services.sync.startSetupSync());
  });

  testWidgets('the dump option is closed once syncing has started', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.firstSyncController()..starting.value = true;
    Get.put(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    controller.openDataDump();
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.setupFirstSync);
  });

  testWidgets('a second tap while starting runs nothing more', (tester) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final gate = Completer<SyncRunOutcome>();
    when(() => services.sync.startSetupSync()).thenAnswer((_) => gate.future);
    final controller = FirstSyncController(sync: services.sync);
    Get.put(controller);
    await tester.pumpWidget(_app());
    await tester.pumpAndSettle();

    unawaited(controller.start());
    await tester.pump();
    expect(controller.starting.value, isTrue);

    unawaited(controller.start());
    await tester.pump();

    verify(() => services.sync.startSetupSync()).called(1);

    gate.complete(const SyncAccepted());
    await tester.pumpAndSettle();
    expect(find.text('Upload complete'), findsOneWidget);
    expect(controller.starting.value, isTrue);

    Get.closeAllSnackbars();
    await tester.pumpAndSettle();
  });
}

Widget _app() => GetMaterialApp(
  getPages: [
    GetPage(name: Routes.setupFirstSync, page: () => const Text('first sync')),
    GetPage(name: Routes.home, page: () => const Text('home')),
    GetPage(name: Routes.dataDump, page: () => const Text('data dump')),
    GetPage(
      name: Routes.syncInterrupted,
      page: () => const Text('interrupted'),
    ),
  ],
  initialRoute: Routes.setupFirstSync,
);
