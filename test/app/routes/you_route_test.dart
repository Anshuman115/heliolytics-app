// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/your_normal_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/modules/you/bindings/you_binding.dart';
import 'package:heliolytics/app/modules/you/views/you_copy.dart';
import 'package:heliolytics/app/modules/you/views/you_view.dart';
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

  test('the route is named and carries the You binding', () {
    expect(Routes.you, '/you');
    final page = AppPages.pages.firstWhere((page) => page.name == Routes.you);
    expect(page.binding, isA<YouBinding>());
  });

  testWidgets('the You page opens over its services', (tester) async {
    final fixture = YouFixture.loaded();
    fixture.build();
    Get.put<ProfileService>(fixture.mocks.profile, permanent: true);
    Get.put<DailyMetricsService>(fixture.mocks.metrics, permanent: true);
    Get.put<YourNormalService>(fixture.mocks.normal, permanent: true);
    Get.put<NotesService>(fixture.mocks.notes, permanent: true);
    Get.put<AuthKeyStorage>(fixture.mocks.auth, permanent: true);
    Get.put<ApiConfigStorage>(fixture.mocks.cloud, permanent: true);
    Get.put<BandAlertsService>(fixture.mocks.bandAlerts, permanent: true);
    Get.put<BandSessionService>(fixture.mocks.band, permanent: true);

    final page = AppPages.pages.firstWhere((page) => page.name == Routes.you);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(
            name: '/start',
            page: () => Scaffold(
              body: TextButton(
                onPressed: () => Get.toNamed(Routes.you),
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

    expect(Get.currentRoute, Routes.you);
    expect(find.byType(YouView), findsOneWidget);
    expect(find.text(YouCopy.title), findsOneWidget);
  });
}
