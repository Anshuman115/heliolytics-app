import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/routes/middlewares/setup_gate_middleware.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

void main() {
  group('setupRedirect', () {
    String? go(String loc, {bool onboarded = true, bool? hasKey = true}) =>
        setupRedirect(
          location: loc,
          onboardingComplete: onboarded,
          hasKey: hasKey,
        );

    test('profile setup comes first, allowing intro, profile and about you', () {
      expect(go(Routes.home, onboarded: false), Routes.intro);
      expect(go(Routes.auth, onboarded: false, hasKey: false), Routes.intro);
      expect(go(Routes.intro, onboarded: false), isNull);
      expect(go(Routes.profile, onboarded: false), isNull);
      expect(go(Routes.setupAboutYou, onboarded: false), isNull);
    });

    test('setup about you follows the key gate once onboarding is done', () {
      expect(go(Routes.setupAboutYou, hasKey: false), Routes.auth);
      expect(go(Routes.setupAboutYou), isNull);
    });

    test('a missing auth key sends every screen to auth', () {
      expect(go(Routes.home, hasKey: false), Routes.auth);
      expect(
        go(Routes.day('2026-01-01'), hasKey: false),
        Routes.auth,
      );
      expect(go(Routes.auth, hasKey: false), isNull);
    });

    test('auth leaves to the strap steps once a key exists or storage is unread', () {
      expect(go(Routes.auth), Routes.setupBluetooth);
      expect(go(Routes.auth, hasKey: null), Routes.setupBluetooth);
      expect(go(Routes.home, hasKey: null), isNull);
    });
  });

  group('GetMaterialApp with the gate', () {
    late ProviderContainer container;
    // Created inside each test body: providers first read in setUp run their
    // futures outside the test's fake-async zone and pumpWidget never returns.
    final hasKey = StateProvider<bool>((_) => true);

    void start() {
      container = ProviderContainer(
        overrides: [
          authKeyStatusProvider.overrideWith((ref) async => ref.watch(hasKey)),
          onboardingProvider.overrideWith(_Onboarded.new),
        ],
      );
      Get.put(SetupStateService(container), permanent: true);
    }

    tearDown(() {
      Get.deleteAll(force: true);
      Get.reset();
      container.dispose();
    });

    Widget app() => GetMaterialApp(
      initialRoute: Routes.home,
      getPages: [
        for (final name in [Routes.home, Routes.auth, Routes.settingsAbout])
          GetPage<void>(
            name: name,
            page: () => Text(name),
            middlewares: [SetupGateMiddleware()],
          ),
      ],
    );

    testWidgets('opening a route while the key is missing lands on auth', (
      tester,
    ) async {
      start();
      container.read(hasKey.notifier).state = false;
      await container.read(authKeyStatusProvider.future);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      expect(find.text(Routes.auth), findsOneWidget);
    });

    testWidgets('removing the key while a screen is open moves to auth', (
      tester,
    ) async {
      start();
      await container.read(authKeyStatusProvider.future);
      await tester.pumpWidget(app());
      await tester.pumpAndSettle();
      Get.toNamed<void>(Routes.settingsAbout);
      await tester.pumpAndSettle();
      expect(find.text(Routes.settingsAbout), findsOneWidget);

      container.read(hasKey.notifier).state = false;
      container.read(authKeyStatusProvider);
      await tester.pumpAndSettle();
      expect(find.text(Routes.auth), findsOneWidget);
      expect(Get.currentRoute, Routes.auth);
    });
  });
}

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}
