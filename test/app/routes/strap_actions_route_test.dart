// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/phone/phone_settings_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/actions/strap_actions_background_service.dart';
import 'package:heliolytics/app/data/services/strap/actions/strap_restart_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/strap_actions/bindings/strap_actions_binding.dart';
import 'package:heliolytics/app/modules/strap_actions/views/strap_actions_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../../support/setup_state_support.dart';
import '../modules/strap_actions/strap_actions_test_support.dart';

void _putServices(StrapActionsFixture fixture, {SetupStateService? setup}) {
  Get.put<SetupStateService>(setup ?? fixture.setup, permanent: true);
  Get.put<BandSessionService>(fixture.band, permanent: true);
  Get.put<AuthKeyStorage>(fixture.auth, permanent: true);
  Get.put<StrapActionsBackgroundService>(fixture.background, permanent: true);
  Get.put<StrapRestartService>(fixture.restart, permanent: true);
  Get.put<PhoneSettingsService>(fixture.phone, permanent: true);
}

void main() {
  setUpAll(() => registerFallbackValue(BandSessionOp.none));
  tearDown(resetGetx);

  test('Strap actions is named and carries its binding', () {
    expect(Routes.strapActions, '/strap/actions');
    expect(
      AppPages.pages.firstWhere((p) => p.name == Routes.strapActions).binding,
      isA<StrapActionsBinding>(),
    );
  });

  testWidgets('the route opens Manage strap over the binding services', (
    tester,
  ) async {
    _putServices(StrapActionsFixture());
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
            name: Routes.strapActions,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.strapActions)
                .page,
            binding: StrapActionsBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.strapActions);
    await tester.pumpAndSettle();
    expect(find.byType(StrapActionsView), findsOneWidget);
    expect(find.text('Manage strap'), findsOneWidget);
    expect(find.text('HELIO ..A3F2'), findsOneWidget);
  });

  testWidgets('forgetting the strap sends the app to the Auth key step', (
    tester,
  ) async {
    final fixture = StrapActionsFixture();
    final moves = <String>[];
    _putServices(
      fixture,
      setup: setupStateFor(band: fixture.band, goTo: moves.add),
    );
    when(() => fixture.band.forget()).thenAnswer((_) async {});
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.strapActions,
        getPages: [
          GetPage<void>(
            name: Routes.strapActions,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.strapActions)
                .page,
            binding: StrapActionsBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Forget this strap'));
    await tester.pumpAndSettle();
    expect(moves, isEmpty);
    await tester.tap(find.text('Forget'));
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(moves, [Routes.auth]);
  });
}
