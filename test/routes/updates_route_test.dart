// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/services/app/app_update_service.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/workouts/workout_recorder_service.dart';
import 'package:heliolytics/modules/updates/controllers/updates_controller.dart';
import 'package:heliolytics/modules/updates/views/updates_view.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../modules/updates/updates_test_support.dart';
import '../support/getx_test_helpers.dart';
import '../support/setup_state_support.dart';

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


  setUp(() {
    Get.put(setupStateFor(), permanent: true);
  });

  tearDown(() {
    resetGetx();
  });

  testWidgets('the updates route opens the screen over the services', (
    tester,
  ) async {
    final recorder = recorderStub();
    _stubLifecycle(recorder);
    Get.put<ReleaseService>(
      FakeReleases(checkedAt: DateTime.utc(2026, 12, 12)),
    );
    Get.put<AppUpdateService>(FakeUpdates());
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
