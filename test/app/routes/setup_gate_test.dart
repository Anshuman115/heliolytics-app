import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/routes/middlewares/setup_gate_middleware.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

void main() {
  group('setupRedirect', () {
    String? go(
      String loc, {
      bool onboarded = true,
      bool? hasKey = true,
      String? resume,
      String? backTo,
    }) => setupRedirect(
      location: loc,
      onboardingComplete: onboarded,
      hasKey: hasKey,
      coldStartResume: resume,
      backTo: backTo,
    );

    test(
      'profile setup comes first, allowing intro, profile and about you',
      () {
        expect(go(Routes.home, onboarded: false), Routes.intro);
        expect(go(Routes.auth, onboarded: false, hasKey: false), Routes.intro);
        expect(go(Routes.intro, onboarded: false), isNull);
        expect(go(Routes.profile, onboarded: false), isNull);
        expect(go(Routes.setupAboutYou, onboarded: false), isNull);
      },
    );

    test('setup about you follows the key gate once onboarding is done', () {
      expect(go(Routes.setupAboutYou, hasKey: false), Routes.auth);
      expect(go(Routes.setupAboutYou), isNull);
    });

    test('a missing auth key sends every screen to auth', () {
      expect(go(Routes.home, hasKey: false), Routes.auth);
      expect(go(Routes.day('2026-01-01'), hasKey: false), Routes.auth);
      expect(go(Routes.auth, hasKey: false), isNull);
    });

    test('the key gate can open Zepp sign-in without a key', () {
      expect(go(Routes.zeppSignIn, hasKey: false), isNull);
      expect(
        go(Routes.zeppSignIn, onboarded: false, hasKey: false),
        Routes.intro,
      );
    });

    test(
      'auth leaves to the strap steps once a key exists or storage is unread',
      () {
        expect(go(Routes.auth), Routes.setupBluetooth);
        expect(go(Routes.auth, hasKey: null), Routes.setupBluetooth);
        expect(go(Routes.home, hasKey: null), isNull);
      },
    );
  });

  group('cold start resume', () {
    String? go(
      String loc, {
      bool onboarded = true,
      bool? hasKey = true,
      String? resume,
      String? backTo,
    }) => setupRedirect(
      location: loc,
      onboardingComplete: onboarded,
      hasKey: hasKey,
      coldStartResume: resume,
      backTo: backTo,
    );

    Future<String?> resumeFor({
      String? key,
      String? mac,
      bool pending = false,
    }) async {
      final store = _MemoryStore({
        authKeyStorageKey: ?key,
        strapMacStorageKey: ?mac,
        if (pending) strapSetupPendingStorageKey: '1',
      });
      return strapSetupResume(AuthKeyStorage(store: store));
    }

    const key = '4A9F22B1C0D38E7F5A162C9B44DE10F2';

    test('no strap saved resumes at Bluetooth', () async {
      expect(await resumeFor(key: key), SetupWizard.first);
      expect(go(Routes.home, resume: SetupWizard.first), Routes.setupBluetooth);
    });

    test('a strap saved with setup pending resumes at Connect', () async {
      expect(
        await resumeFor(key: key, mac: 'AA:BB:CC:DD:EE:FF', pending: true),
        Routes.setupConnect,
      );
      expect(go(Routes.home, resume: Routes.setupConnect), Routes.setupConnect);
    });

    test('a strap saved and setup done stays on Home', () async {
      expect(await resumeFor(key: key, mac: 'AA:BB:CC:DD:EE:FF'), isNull);
      expect(go(Routes.home), isNull);
    });

    test(
      'no key still goes to Auth key, profile not done to Welcome',
      () async {
        expect(await resumeFor(), isNull);
        expect(
          go(Routes.home, hasKey: false, resume: Routes.setupConnect),
          Routes.auth,
        );
        expect(
          go(Routes.home, onboarded: false, resume: Routes.setupConnect),
          Routes.intro,
        );
      },
    );

    test('a key still loading does not lose the resume', () {
      expect(
        go(Routes.home, hasKey: null, resume: Routes.setupConnect),
        Routes.setupConnect,
      );
    });

    test('a deliberate Back reaches About you without a key', () {
      expect(go(Routes.setupAboutYou, hasKey: false), Routes.auth);
      expect(
        go(Routes.setupAboutYou, hasKey: false, backTo: Routes.setupAboutYou),
        isNull,
      );
      expect(
        go(Routes.home, hasKey: false, backTo: Routes.setupAboutYou),
        Routes.auth,
      );
    });

    test('a deliberate Back reaches Auth key with a key saved', () {
      expect(go(Routes.auth), Routes.setupBluetooth);
      expect(go(Routes.auth, backTo: Routes.auth), isNull);
      expect(go(Routes.auth, hasKey: null, backTo: Routes.auth), isNull);
    });

    test('Back does not open other steps to a missing key', () {
      expect(
        go(
          Routes.setupPermission,
          hasKey: false,
          backTo: Routes.setupPermission,
        ),
        Routes.auth,
      );
    });

    test('without the cold start hint a route from Home is not redirected', () {
      expect(go(Routes.settingsAbout), isNull);
      expect(go(Routes.home), isNull);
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

    testWidgets(
      'cold start resumes setup once; later routes are not redirected',
      (tester) async {
        container = ProviderContainer(
          overrides: [
            authKeyStatusProvider.overrideWith((ref) async => true),
            onboardingProvider.overrideWith(_Onboarded.new),
          ],
        );
        Get.put(
          SetupStateService(container, coldStartResume: Routes.setupConnect),
          permanent: true,
        );
        await container.read(authKeyStatusProvider.future);
        await tester.pumpWidget(
          GetMaterialApp(
            initialRoute: Routes.home,
            getPages: [
              for (final name in [
                Routes.home,
                Routes.setupConnect,
                Routes.settingsAbout,
              ])
                GetPage<void>(
                  name: name,
                  page: () => Text(name),
                  middlewares: [SetupGateMiddleware()],
                ),
            ],
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text(Routes.setupConnect), findsOneWidget);

        Get.offAllNamed<void>(Routes.home);
        await tester.pumpAndSettle();
        expect(find.text(Routes.home), findsOneWidget);
        Get.toNamed<void>(Routes.settingsAbout);
        await tester.pumpAndSettle();
        expect(find.text(Routes.settingsAbout), findsOneWidget);
      },
    );

    testWidgets('cold start resumes setup while the key status still loads', (
      tester,
    ) async {
      final loading = Completer<bool>();
      container = ProviderContainer(
        overrides: [
          authKeyStatusProvider.overrideWith((ref) => loading.future),
          onboardingProvider.overrideWith(_Onboarded.new),
        ],
      );
      Get.put(
        SetupStateService(container, coldStartResume: Routes.setupConnect),
        permanent: true,
      );
      container.read(authKeyStatusProvider);
      expect(Get.find<SetupStateService>().hasKey, isNull);
      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: Routes.home,
          getPages: [
            for (final name in [Routes.home, Routes.setupConnect])
              GetPage<void>(
                name: name,
                page: () => Text(name),
                middlewares: [SetupGateMiddleware()],
              ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(Routes.setupConnect), findsOneWidget);
      loading.complete(true);
      await tester.pumpAndSettle();
      expect(find.text(Routes.setupConnect), findsOneWidget);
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

class _MemoryStore implements AuthKeyStore {
  _MemoryStore(this.values);

  final Map<String, String> values;

  @override
  Future<void> write(String key, String value) async => values[key] = value;

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> delete(String key) async => values.remove(key);
}
