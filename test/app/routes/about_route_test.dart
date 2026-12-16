// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/app/modules/about/bindings/about_binding.dart';
import 'package:heliolytics/app/modules/about/views/about_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../core/support/component_harness.dart';
import '../modules/about/about_test_support.dart';
import '../modules/you/you_test_support.dart';
import 'package:heliolytics/app/modules/you/views/you_view.dart';

class _MockAuth extends Mock implements AuthKeyStorage {}

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  test('the about route points at its page and binding', () {
    final page = AppPages.pages.firstWhere(
      (candidate) => candidate.name == Routes.settingsAbout,
    );

    expect(Routes.settingsAbout, '/settings/about');
    expect(page.binding, isA<AboutBinding>());
    expect(page.page(), isA<AboutView>());
  });

  testWidgets('the about route opens the screen over the services', (
    tester,
  ) async {
    final auth = _MockAuth();
    when(() => auth.readName()).thenAnswer((_) async => 'Helio Band');
    when(() => auth.readMac()).thenAnswer((_) async => 'AA:BB:CC:DD:EE:A3:F2');
    Get.put<AppVersionService>(installedVersion());
    Get.put<AuthKeyStorage>(auth);
    final container = ProviderContainer(
      overrides: [
        authKeyStatusProvider.overrideWith((ref) async => true),
        onboardingProvider.overrideWith(_Onboarded.new),
      ],
    );
    addTearDown(container.dispose);
    Get.put(SetupStateService(container), permanent: true);

    final page = AppPages.pages.firstWhere(
      (candidate) => candidate.name == Routes.settingsAbout,
    );
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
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

    Get.toNamed<void>(Routes.settingsAbout);
    await tester.pumpAndSettle();

    expect(find.byType(AboutView), findsOneWidget);
    expect(find.text('About'), findsOneWidget);
    expect(find.text('v1.0.2'), findsOneWidget);
    expect(find.text('Helio Band ..A3F2'), findsOneWidget);
  });

  testWidgets('the You About row opens About', (tester) async {
    YouFixture.loaded().put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const YouView()),
          GetPage<void>(
            name: Routes.settingsAbout,
            page: () => const Text('about page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('About').last);
    await tester.tap(find.text('About').last);
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.settingsAbout);
    expect(find.text('about page'), findsOneWidget);
  });
}
