// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/firmware/strap_firmware_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/app/modules/manage_strap/bindings/manage_strap_binding.dart';
import 'package:heliolytics/app/modules/manage_strap/views/manage_strap_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/manage_strap/manage_strap_test_support.dart';

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);

  @override
  Future<void> saveProfile(UserProfile profile) async {}
}

void main() {
  setUpAll(registerManageStrapFallbacks);
  tearDown(resetGetx);

  test('Manage strap is named and carries its binding', () {
    expect(Routes.manageStrap, '/strap/manage');
    expect(
      AppPages.pages.firstWhere((p) => p.name == Routes.manageStrap).binding,
      isA<ManageStrapBinding>(),
    );
  });

  testWidgets('the route opens Manage strap over the binding services', (
    tester,
  ) async {
    final harness = ManageStrapHarness();
    Get.put<BandSessionService>(harness.band, permanent: true);
    Get.put<AuthKeyStorage>(harness.auth, permanent: true);
    Get.put<ConnectivityState>(harness.connectivity, permanent: true);
    Get.put<StrapFirmwareService>(harness.firmwareSvc, permanent: true);
    Get.put<SetupStateService>(harness.setup, permanent: true);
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
            name: Routes.manageStrap,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.manageStrap)
                .page,
            binding: ManageStrapBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    Get.toNamed<void>(Routes.manageStrap);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(ManageStrapView), findsOneWidget);
    expect(find.text('Manage strap'), findsOneWidget);
    expect(find.text('Helio strap ..A3F2'), findsOneWidget);
  });

  testWidgets('forgetting the strap sends the app to the Auth key step', (
    tester,
  ) async {
    final harness = ManageStrapHarness();
    var keySaved = true;
    final container = ProviderContainer(
      overrides: [
        onboardingProvider.overrideWith(_Onboarded.new),
        authKeyStatusProvider.overrideWith((ref) async => keySaved),
        bandSessionServiceProvider.overrideWithValue(harness.band),
      ],
    );
    addTearDown(container.dispose);
    container.read(onboardingProvider);
    await container.read(authKeyStatusProvider.future);
    final moves = <String>[];
    Get.put<SetupStateService>(
      SetupStateService(container, goTo: moves.add),
      permanent: true,
    );
    Get.put<BandSessionService>(harness.band, permanent: true);
    Get.put<AuthKeyStorage>(harness.auth, permanent: true);
    Get.put<ConnectivityState>(harness.connectivity, permanent: true);
    Get.put<StrapFirmwareService>(harness.firmwareSvc, permanent: true);
    when(() => harness.band.forget()).thenAnswer((_) async {
      keySaved = false;
    });
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.manageStrap,
        getPages: [
          GetPage<void>(
            name: Routes.manageStrap,
            page: AppPages.pages
                .firstWhere((p) => p.name == Routes.manageStrap)
                .page,
            binding: ManageStrapBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Forget'));
    await tester.pumpAndSettle();
    expect(moves, isEmpty);
    await tester.tap(find.text('Forget').last);
    await tester.pumpAndSettle();
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();

    expect(moves, [Routes.auth]);
  });
}
