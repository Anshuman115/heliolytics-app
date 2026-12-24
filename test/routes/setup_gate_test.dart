import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/routes/middlewares/setup_gate_middleware.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../support/memory_store.dart';
import '../support/setup_state_support.dart';
import '../support/memory_settings.dart';

class _MockBand extends Mock implements BandSessionService {}

/// A secure store whose chosen read fails, as a locked or busy keystore does.
class _UnreadableStore extends MemoryStore {
  _UnreadableStore(this.badKey);

  final String badKey;

  @override
  Future<String?> read(String key) async {
    if (key == badKey) throw StateError('keystore unavailable');
    return super.read(key);
  }
}

void main() {
  group('setupRedirect', () {
    String? go(
      String loc, {
      bool connected = true,
      bool onboarded = true,
      bool hasKey = true,
      String? resume,
      String? backTo,
    }) => setupRedirect(
      location: loc,
      connected: connected,
      onboardingComplete: onboarded,
      hasKey: hasKey,
      coldStartResume: resume,
      backTo: backTo,
    );

    test('a phone with no server goes to Welcome, or to Server when set up', () {
      expect(
        go(Routes.home, connected: false, onboarded: false),
        Routes.intro,
      );
      expect(
        go(Routes.setupAboutYou, connected: false, onboarded: false),
        Routes.intro,
      );
      expect(go(Routes.home, connected: false), Routes.setupServer);
      for (final page in [Routes.setupServer, Routes.setupPassword]) {
        expect(go(page, connected: false, onboarded: false), isNull);
        expect(go(page, hasKey: false), isNull);
      }
    });

    test('profile setup comes first, allowing intro and about you', () {
      expect(go(Routes.home, onboarded: false), Routes.intro);
      expect(go(Routes.auth, onboarded: false, hasKey: false), Routes.intro);
      expect(go(Routes.intro, onboarded: false), isNull);
      expect(go(Routes.setupAboutYou, onboarded: false), isNull);
    });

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

    test('auth leaves to the strap steps once a key exists', () {
      expect(go(Routes.auth), Routes.setupBluetooth);
      expect(go(Routes.home), isNull);
    });
  });

  group('cold start resume', () {
    String? go(
      String loc, {
      bool connected = true,
      bool onboarded = true,
      bool hasKey = true,
      String? resume,
      String? backTo,
    }) => setupRedirect(
      location: loc,
      connected: connected,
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
      final store = MemoryStore()
        ..data.addAll({authKeyStorageKey: ?key, strapMacStorageKey: ?mac});
      if (pending) await testSettings.set(strapSetupPendingStorageKey, true);
      return strapSetupResume(
        AuthKeyStorage(store: store, settings: testSettings),
      );
    }

    const key = '4A9F22B1C0D38E7F5A162C9B44DE10F2';

    test('no strap saved resumes at Bluetooth', () async {
      expect(await resumeFor(key: key), SetupWizard.first);
      expect(go(Routes.home, resume: SetupWizard.first), Routes.setupBluetooth);
    });

    test('a strap saved with a failed first sync stays on Home', () async {
      expect(
        await resumeFor(key: key, mac: 'AA:BB:CC:DD:EE:FF', pending: true),
        isNull,
      );
      expect(go(Routes.home), isNull);
    });

    test(
      'sending a paired phone Home ends the pending setup, so auto-sync runs',
      () async {
        final store = MemoryStore()
          ..data.addAll({
            authKeyStorageKey: key,
            strapMacStorageKey: 'AA:BB:CC:DD:EE:FF',
          });
        final auth = AuthKeyStorage(store: store, settings: testSettings);
        await auth.markSetupPending();

        expect(await strapSetupResume(auth), isNull);

        expect(await auth.isSetupPending(), isFalse);
      },
    );

    test('a phone with no strap keeps its pending setup', () async {
      final store = MemoryStore()..data.addAll({authKeyStorageKey: key});
      final auth = AuthKeyStorage(store: store, settings: testSettings);
      await auth.markSetupPending();

      expect(await strapSetupResume(auth), SetupWizard.first);

      expect(await auth.isSetupPending(), isTrue);
    });

    test('an unreadable key at start is no missing key', () async {
      final store = _UnreadableStore(authKeyStorageKey)
        ..data.addAll({authKeyStorageKey: key});
      final auth = AuthKeyStorage(store: store, settings: testSettings);

      final hasKey = await readHasKeyAtBoot(auth);

      expect(hasKey, isTrue);
      expect(go(Routes.home, hasKey: hasKey), isNull);
    });

    test('a readable key at start is read as it is', () async {
      final saved = AuthKeyStorage(
        store: MemoryStore()..data.addAll({authKeyStorageKey: key}),
        settings: testSettings,
      );
      final empty = AuthKeyStorage(
        store: MemoryStore(),
        settings: testSettings,
      );

      expect(await readHasKeyAtBoot(saved), isTrue);
      expect(await readHasKeyAtBoot(empty), isFalse);
    });

    test('a strap saved and setup done stays on Home', () async {
      expect(await resumeFor(key: key, mac: 'AA:BB:CC:DD:EE:FF'), isNull);
      expect(go(Routes.home), isNull);
    });

    test('an unreadable strap address does not resume setup', () async {
      final store = _UnreadableStore(strapMacStorageKey)
        ..data.addAll({
          authKeyStorageKey: key,
          strapMacStorageKey: 'AA:BB:CC:DD:EE:FF',
        });
      final resume = await strapSetupResume(
        AuthKeyStorage(store: store, settings: testSettings),
      );
      expect(resume, isNull);
      expect(go(Routes.home, resume: resume), isNull);
    });

    test('an unreadable saved key does not resume setup', () async {
      final store = _UnreadableStore(authKeyStorageKey)
        ..data.addAll({
          authKeyStorageKey: key,
          strapMacStorageKey: 'AA:BB:CC:DD:EE:FF',
        });
      final resume = await strapSetupResume(
        AuthKeyStorage(store: store, settings: testSettings),
      );
      expect(resume, isNull);
      expect(go(Routes.home, resume: resume), isNull);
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
    tearDown(() {
      Get.deleteAll(force: true);
      Get.reset();
    });

    Widget app(List<String> names) => GetMaterialApp(
      initialRoute: Routes.home,
      getPages: [
        for (final name in names)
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
      Get.put(setupStateFor(hasKey: false), permanent: true);
      await tester.pumpWidget(app([Routes.home, Routes.auth]));
      await tester.pumpAndSettle();
      expect(find.text(Routes.auth), findsOneWidget);
    });

    testWidgets(
      'cold start resumes setup once; later routes are not redirected',
      (tester) async {
        Get.put(
          setupStateFor(coldStartResume: Routes.setupConnect),
          permanent: true,
        );
        await tester.pumpWidget(
          app([Routes.home, Routes.setupConnect, Routes.settingsAbout]),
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

    testWidgets('signing in again opens a new Home and closes the old one', (
      tester,
    ) async {
      final setup = setupStateFor();
      Get.put(setup, permanent: true);
      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: Routes.home,
          getPages: [
            GetPage<void>(
              name: Routes.home,
              page: () => GetBuilder<_HomeController>(
                builder: (_) => const Text(Routes.home),
              ),
              binding: BindingsBuilder(
                () => Get.lazyPut<_HomeController>(_HomeController.new),
              ),
            ),
            GetPage<void>(
              name: Routes.server,
              page: () => const Text(Routes.server),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      final old = Get.find<_HomeController>();
      Get.toNamed<void>(Routes.server);
      await tester.pumpAndSettle();

      setup.serverConnected();
      await tester.pumpAndSettle();

      expect(find.text(Routes.home), findsOneWidget);
      expect(Get.find<_HomeController>(), isNot(same(old)));
      expect(old.isClosed, isTrue);
      expect(Get.find<_HomeController>().isClosed, isFalse);
    });

    testWidgets('forgetting the strap while a screen is open moves to auth', (
      tester,
    ) async {
      final band = _MockBand();
      when(() => band.forget()).thenAnswer((_) async {});
      when(() => band.disconnect()).thenAnswer((_) async {});
      final setup = setupStateFor(band: band);
      Get.put(setup, permanent: true);
      await tester.pumpWidget(
        app([Routes.home, Routes.auth, Routes.settingsAbout]),
      );
      await tester.pumpAndSettle();
      Get.toNamed<void>(Routes.settingsAbout);
      await tester.pumpAndSettle();
      expect(find.text(Routes.settingsAbout), findsOneWidget);

      await setup.forgetStrap();
      await tester.pumpAndSettle();
      expect(find.text(Routes.auth), findsOneWidget);
      expect(Get.currentRoute, Routes.auth);
    });
  });
}

class _HomeController extends GetxController {}
