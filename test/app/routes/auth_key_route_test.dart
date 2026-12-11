// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/auth_key/bindings/auth_key_binding.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_copy.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_settings_view.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/auth_key/auth_key_test_support.dart';

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [
        authKeyStatusProvider.overrideWith((ref) async => true),
        onboardingProvider.overrideWith(_Onboarded.new),
      ],
    );
    Get.put(SetupStateService(container), permanent: true);
  });

  tearDown(() {
    resetGetx();
    container.dispose();
  });

  test('the route is named and carries the Auth key binding', () {
    expect(Routes.authKey, '/you/auth-key');
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.authKey,
    );
    expect(page.binding, isA<AuthKeyBinding>());
  });

  testWidgets('the Auth key page opens over its services', (tester) async {
    final storage = MockAuthKeyStorage();
    when(() => storage.read()).thenAnswer((_) async => authKeyValue);
    final band = MockBandSessionService();
    when(() => band.pairingChanged()).thenAnswer((_) async {});
    final sync = MockSyncOrchestratorService();
    when(() => sync.scheduleAutoConnect()).thenAnswer((_) async {});
    final zepp = MockZeppSignInService();
    when(
      () => zepp.availability(),
    ).thenAnswer((_) async => const ZeppSignInCapability(available: false));
    Get.put<AuthKeyStorage>(storage, permanent: true);
    Get.put<BandSessionService>(band, permanent: true);
    Get.put<SyncOrchestratorService>(sync, permanent: true);
    Get.put<ZeppSignInService>(zepp, permanent: true);

    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.authKey,
    );
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(
            name: '/start',
            page: () => Scaffold(
              body: TextButton(
                onPressed: () => Get.toNamed(Routes.authKey),
                child: const Text('open'),
              ),
            ),
          ),
          page,
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.authKey);
    expect(find.byType(AuthKeySettingsView), findsOneWidget);
    expect(find.text(AuthKeyCopy.title), findsOneWidget);
    expect(find.text('\u2022' * 8), findsNWidgets(4));
  });
}
