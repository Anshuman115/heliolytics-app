// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/storage/upload_preferences_storage.dart';
import 'package:heliolytics/app/data/services/sync/strap_upload_queue_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/upload_network_gate.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/modules/upload_queue/bindings/upload_queue_binding.dart';
import 'package:heliolytics/app/modules/upload_queue/views/upload_queue_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/strap/strap_test_support.dart';
import '../modules/upload_queue/upload_queue_test_support.dart';

void main() {
  tearDown(resetGetx);

  testWidgets('the route opens Upload queue over the binding services', (
    tester,
  ) async {
    final fixture = UploadQueueFixture(summary: waiting);
    Get.put<SyncOrchestratorService>(fixture.sync, permanent: true);
    Get.put<StrapUploadQueueService>(fixture.queueService, permanent: true);
    Get.put<ConnectivityState>(fixture.connectivity, permanent: true);
    Get.put<UploadPreferencesStorage>(fixture.preferences, permanent: true);
    Get.put<UploadNetworkGate>(fixture.network, permanent: true);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          GetPage<void>(
            name: Routes.uploadQueue,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.uploadQueue)
                .page,
            binding: UploadQueueBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.uploadQueue);
    await tester.pumpAndSettle();
    expect(find.byType(UploadQueueView), findsOneWidget);
    expect(find.text('Upload queue'), findsOneWidget);
    expect(find.text('safe on phone'), findsOneWidget);
  });

  testWidgets('the Queue entry on the Strap page opens it', (tester) async {
    StrapFixture(
      initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
      healthState: healthReady(reported: 85, choice: 85),
    ).put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const StrapView(),
        getPages: [
          GetPage<void>(
            name: Routes.uploadQueue,
            page: () => const Text('queue page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Queue'));
    await tester.tap(find.text('Queue'));
    await tester.pumpAndSettle();
    expect(find.text('queue page'), findsOneWidget);
  });
}
