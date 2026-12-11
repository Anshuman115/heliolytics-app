// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/modules/cloud_api/bindings/cloud_api_binding.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/modules/cloud_api/views/cloud_api_view.dart';
import 'package:heliolytics/app/modules/you/views/you_copy.dart';
import 'package:heliolytics/app/modules/you/views/you_menu_card.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/you/you_test_support.dart';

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

  test('the route is named and carries the Cloud API binding', () {
    expect(Routes.cloudApi, '/you/cloud-api');
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.cloudApi,
    );
    expect(page.binding, isA<CloudApiBinding>());
  });

  testWidgets('the You Cloud API row opens the new page', (tester) async {
    final storage = _MockStorage();
    when(
      () => storage.read(apiBaseUrlStorageKey),
    ).thenAnswer((_) async => 'https://api.heliolytics.app');
    when(() => storage.read(apiKeyStorageKey)).thenAnswer(
      (_) async =>
          'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f',
    );
    Get.put<ApiConfigStorage>(storage, permanent: true);
    Get.put<ApiService>(_MockApi(), permanent: true);
    Get.put<HealthDataRefreshCoordinator>(_MockRefresh(), permanent: true);

    final you = YouFixture.loaded().put();
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.cloudApi,
    );
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(
            name: '/start',
            page: () => Scaffold(body: YouMenuCard(controller: you)),
          ),
          page,
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(YouCopy.cloudApi));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.cloudApi);
    expect(find.byType(CloudApiView), findsOneWidget);
  });
}

class _MockStorage extends Mock implements ApiConfigStorage {}

class _MockApi extends Mock implements ApiService {
  static final InternalFinalCallback<void> _lifecycle =
      InternalFinalCallback<void>(callback: () {});

  @override
  InternalFinalCallback<void> get onStart => _lifecycle;

  @override
  InternalFinalCallback<void> get onDelete => _lifecycle;
}

class _MockRefresh extends Mock implements HealthDataRefreshCoordinator {}
