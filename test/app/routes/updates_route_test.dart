// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/app/app_update_capabilities_service.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/app/release_service.dart';
import 'package:heliolytics/app/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/app/data/services/storage/update_check_storage.dart';
import 'package:heliolytics/app/modules/updates/bindings/updates_binding.dart';
import 'package:heliolytics/app/modules/updates/controllers/updates_controller.dart';
import 'package:heliolytics/app/modules/updates/views/updates_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../modules/updates/updates_test_support.dart';
import '../../support/getx_test_helpers.dart';
import '../../support/setup_state_support.dart';
import '../../support/memory_store.dart';

/// Gives a mocked service the lifecycle callbacks Get calls when it deletes
/// the registration.
void _stubLifecycle(GetLifeCycleBase service) {
  when(
    () => service.onStart,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
  when(
    () => service.onDelete,
  ).thenReturn(InternalFinalCallback<void>(callback: () {}));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();


  setUpAll(() {
    registerFallbackValue(release());
    registerFallbackValue(capability());
  });

  setUp(() {
    Get.put(setupStateFor(), permanent: true);
  });

  tearDown(() {
    resetGetx();
  });

  test('the updates route points at its page and binding', () {
    final page = AppPages.pages.firstWhere(
      (candidate) => candidate.name == Routes.updates,
    );

    expect(Routes.updates, '/you/settings/updates');
    expect(page.binding, isA<UpdatesBinding>());
    expect(page.page(), isA<UpdatesView>());
  });

  testWidgets('the updates route opens the screen over the services', (
    tester,
  ) async {
    final releases = MockReleaseService();
    final capabilities = MockUpdateCapabilities();
    when(
      () => releases.latest(),
    ).thenAnswer((_) async => release(version: '1.0.2'));
    when(() => capabilities.installAllowed()).thenAnswer((_) async => true);
    final recorder = recorderStub();
    _stubLifecycle(releases);
    _stubLifecycle(capabilities);
    _stubLifecycle(recorder);
    Get.put<ReleaseService>(releases);
    Get.put<AppUpdateCapabilitiesService>(capabilities);
    Get.put<AppVersionService>(installedVersion());
    Get.put<UpdateCheckStorage>(UpdateCheckStorage(MemoryStore()));
    Get.put<ConnectivityState>(ConnectivityState());
    Get.put<WorkoutRecorderService>(recorder);

    final page = AppPages.pages.firstWhere(
      (candidate) => candidate.name == Routes.updates,
    );
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          page,
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.updates);
    await tester.pumpAndSettle();

    expect(find.byType(UpdatesView), findsOneWidget);
    expect(find.text('v1.0.2'), findsOneWidget);
    expect(Get.find<UpdatesController>().pageState, UpdatesState.upToDate);
  });
}
