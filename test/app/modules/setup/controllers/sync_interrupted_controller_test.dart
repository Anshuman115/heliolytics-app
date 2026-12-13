// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/data/services/sync/sync_window.dart';
import 'package:heliolytics/app/modules/setup/controllers/sync_interrupted_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));
  tearDown(resetGetx);

  Widget app() => GetMaterialApp(
    getPages: [
      GetPage(name: Routes.syncInterrupted, page: () => const Text('stopped')),
      GetPage(name: Routes.home, page: () => const Text('home')),
    ],
    initialRoute: Routes.syncInterrupted,
  );

  test('the days are the window the first sync reaches back', () {
    final services = SetupTestServices();
    addTearDown(services.dispose);

    final controller = SyncInterruptedController(sync: services.sync);

    expect(controller.days, initialSyncBackfillDays);
  });

  testWidgets('reconnect runs the first sync once and leaves setup', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final gate = Completer<SyncRunOutcome>();
    when(() => services.sync.startSetupSync()).thenAnswer((_) => gate.future);
    final controller = SyncInterruptedController(sync: services.sync);
    Get.put(controller);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    final first = controller.reconnect();
    final second = controller.reconnect();
    await tester.pump();

    expect(identical(first, second), isTrue);
    expect(controller.reconnecting.value, isTrue);
    verify(() => services.sync.startSetupSync()).called(1);

    gate.complete(const SyncAccepted());
    await first;
    await tester.pumpAndSettle();

    expect(controller.reconnecting.value, isFalse);
    expect(Get.currentRoute, Routes.home);
    Get.closeAllSnackbars();
    await tester.pumpAndSettle();
  });

  testWidgets('a second drop keeps the page and frees the button', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    when(() => services.sync.startSetupSync()).thenAnswer(
      (_) async => const SyncFailed(
        'Strap disconnected during sync. Reconnect and retry.',
        cause: SyncFailureCause.linkDropped,
      ),
    );
    final controller = SyncInterruptedController(sync: services.sync);
    Get.put(controller);
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    await controller.reconnect();
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.syncInterrupted);
    expect(controller.reconnecting.value, isFalse);

    await controller.reconnect();
    verify(() => services.sync.startSetupSync()).called(2);
  });
}
