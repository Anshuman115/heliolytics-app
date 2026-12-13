// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/setup/bindings/sync_interrupted_binding.dart';
import 'package:heliolytics/app/modules/setup/views/first_sync_view.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/modules/sync_kinds/bindings/sync_kinds_binding.dart';
import 'package:heliolytics/app/modules/sync_kinds/controllers/sync_kinds_controller.dart';
import 'package:heliolytics/app/modules/sync_kinds/views/sync_kinds_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/setup/support/setup_test_services.dart';
import '../modules/strap/strap_test_support.dart';
import '../modules/sync_kinds/sync_kinds_test_support.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));
  tearDown(resetGetx);

  test('Sync by kind and Sync interrupted are named and carry bindings', () {
    expect(Routes.syncKinds, '/strap/sync');
    expect(Routes.syncInterrupted, '/setup/sync-interrupted');
    expect(
      AppPages.pages.firstWhere((p) => p.name == Routes.syncKinds).binding,
      isA<SyncKindsBinding>(),
    );
    expect(
      AppPages.pages
          .firstWhere((p) => p.name == Routes.syncInterrupted)
          .binding,
      isA<SyncInterruptedBinding>(),
    );
  });

  /// The route as the app declares it, over a mocked orchestrator the binding
  /// finds in GetX.
  GetPage<void> syncPage(MockSyncOrchestratorService sync) => GetPage<void>(
    name: Routes.syncKinds,
    page: AppPages.pages.firstWhere((p) => p.name == Routes.syncKinds).page,
    binding: SyncKindsBinding(),
  );

  MockSyncOrchestratorService orchestrator(SyncKindsSnapshot kinds) {
    final sync = MockSyncOrchestratorService();
    when(() => sync.kinds).thenReturn(Rx(kinds));
    when(() => sync.run).thenReturn(Rx(const SyncRunSnapshot()));
    when(() => sync.connect()).thenAnswer((_) async => const SyncNothingNew());
    Get.put<SyncOrchestratorService>(sync);
    return sync;
  }

  testWidgets('the route opens Sync details over the orchestrator', (
    tester,
  ) async {
    final sync = orchestrator(
      kindsWith(
        done: allKindsBut({SyncKind.breathingRate}),
        failed: [SyncKind.breathingRate],
      ),
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          syncPage(sync),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.syncKinds);
    await tester.pumpAndSettle();

    expect(find.byType(SyncKindsView), findsOneWidget);
    expect(Get.find<SyncKindsController>().state, SyncKindsPageState.failed);

    await tester.tap(find.text('Retry').first);
    await tester.pump();
    verify(() => sync.connect()).called(1);
  });

  testWidgets('Details on the Strap page opens Sync details', (tester) async {
    final strap = StrapFixture(
      runState: stopped(const SyncAccepted()),
      kindsState: kindsWith(done: SyncKind.values),
      initialLastSyncAt: strapNow,
      healthState: healthReady(reported: 85, choice: 85),
    );
    strap.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 830);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const StrapView(),
        getPages: [
          GetPage<void>(
            name: Routes.syncKinds,
            page: () => const Text('sync details page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Details'));
    await tester.pumpAndSettle();

    expect(find.text('sync details page'), findsOneWidget);
  });

  testWidgets('the Sync details entry on the Strap page opens it', (
    tester,
  ) async {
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
            name: Routes.syncKinds,
            page: () => const Text('sync details page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Sync details'));
    await tester.tap(find.text('Sync details'));
    await tester.pumpAndSettle();

    expect(find.text('sync details page'), findsOneWidget);
  });

  testWidgets('First sync offers Sync details once syncing has started', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.firstSyncController()..starting.value = true;
    Get.put(controller);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const FirstSyncView(),
        getPages: [
          GetPage<void>(
            name: Routes.syncKinds,
            page: () => const Text('sync details page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sync details'));
    await tester.pumpAndSettle();

    expect(find.text('sync details page'), findsOneWidget);
  });
}
