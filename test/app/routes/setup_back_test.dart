// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/strap_pairing.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/modules/setup/views/welcome_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/setup/support/setup_test_services.dart';

class _MockStrapPairing extends Mock implements StrapPairing {}

class _MockAuthKeyStorage extends Mock implements AuthKeyStorage {}

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);

  @override
  Future<void> saveProfile(UserProfile profile) async {
    state = OnboardingState(onboardingComplete: true, profile: profile);
  }
}

void main() {
  setUpAll(() {
    registerFallbackValue(const UserProfile());
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
  });

  late ProviderContainer container;
  late SetupTestServices services;
  late _MockStrapPairing pairing;

  void start({required bool key, String? savedKey}) {
    services = SetupTestServices()..wireScanRow();
    addTearDown(services.dispose);
    when(() => services.band.disconnect()).thenAnswer((_) async {});
    pairing = _MockStrapPairing();
    final hasKey = StateProvider<bool>((_) => key);
    final storage = _MockAuthKeyStorage();
    when(() => storage.read()).thenAnswer((_) async => savedKey);
    container = ProviderContainer(
      overrides: [
        authKeyStatusProvider.overrideWith((ref) async => ref.watch(hasKey)),
        onboardingProvider.overrideWith(_Onboarded.new),
        strapPairingProvider.overrideWithValue(pairing),
        authKeyStorageProvider.overrideWithValue(storage),
      ],
    );
    when(() => pairing.saveAuthKey(any())).thenAnswer((_) async {
      container.read(hasKey.notifier).state = true;
      container.invalidate(authKeyStatusProvider);
    });
    Get.put(SetupStateService(container), permanent: true);
    Get.put<BandSessionService>(services.band);
    Get.put<ProfileService>(services.profileService);
    Get.put<ZeppSignInService>(services.zepp);
    Get.put<SetupPermissions>(services.permissions);
    Get.put<SyncOrchestratorService>(services.sync);
    when(
      () => services.sync.startSetupSync(),
    ).thenAnswer((_) async => const SyncAccepted());
  }

  tearDown(() {
    resetGetx();
    container.dispose();
  });

  Future<void> open(WidgetTester tester, String route) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    await container.read(authKeyStatusProvider.future);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        // Find strap ripples while it scans, which never settles.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        initialRoute: route,
        getPages: AppPages.pages,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapBack(WidgetTester tester) async {
    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();
  }

  group('Back lands on the previous step', () {
    final cases = {
      Routes.setupAboutYou: Routes.intro,
      Routes.setupBluetooth: Routes.auth,
      Routes.setupPermission: Routes.setupBluetooth,
      Routes.setupScan: Routes.setupPermission,
      Routes.setupConnect: Routes.setupScan,
      Routes.setupFirstSync: Routes.setupConnect,
    };
    for (final MapEntry(key: step, value: previous) in cases.entries) {
      testWidgets('$step goes back to $previous', (tester) async {
        start(key: true);
        await open(tester, step);
        expect(Get.currentRoute, step);

        await tapBack(tester);

        expect(Get.currentRoute, previous);
      });
    }

    testWidgets('a tap in the back tap area padding still goes back', (
      tester,
    ) async {
      start(key: true);
      await open(tester, Routes.setupAboutYou);
      expect(Get.currentRoute, Routes.setupAboutYou);

      final tapArea = find
          .ancestor(
            of: find.byIcon(TdIcons.chevronLeft),
            matching: find.byType(MergeSemantics),
          )
          .first;
      await tester.tapAt(
        tester.getTopLeft(tapArea) + const Offset(2, 2),
      );
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.intro);
    });

    testWidgets('Auth key goes back to About you while the key is missing', (
      tester,
    ) async {
      start(key: false);
      await open(tester, Routes.auth);

      await tapBack(tester);

      expect(Get.currentRoute, Routes.setupAboutYou);
      expect(find.text('Tell us'), findsOneWidget);
    });

    testWidgets('Welcome has no Back', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: tdTheme(TdMode.light, TdDayState.on),
          home: const WelcomeView(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your baseline'), findsOneWidget);
      expect(find.byType(TdIconButton), findsNothing);
    });
  });

  group('after Back, saving moves forward again', () {
    testWidgets('About you Continue returns to Auth key', (tester) async {
      start(key: false);
      await open(tester, Routes.auth);
      await tapBack(tester);
      expect(Get.currentRoute, Routes.setupAboutYou);

      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.auth);
    });

    testWidgets('Auth key from Bluetooth saves and goes to Bluetooth', (
      tester,
    ) async {
      start(key: true);
      await open(tester, Routes.setupBluetooth);
      await tapBack(tester);
      expect(Get.currentRoute, Routes.auth);

      await tester.enterText(
        find.byType(EditableText),
        '4a9f22b1c0d38e7f5a162c9b44de10f2',
      );
      await tester.pump();
      await tester.tap(find.text('Save key'));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.setupBluetooth);
    });
  });

  group('Back to Auth key keeps the saved key', () {
    testWidgets('the field shows it and Save key moves on to Bluetooth', (
      tester,
    ) async {
      start(key: true, savedKey: '4A9F22B1C0D38E7F5A162C9B44DE10F2');
      await open(tester, Routes.setupBluetooth);
      await tapBack(tester);
      expect(Get.currentRoute, Routes.auth);

      final field = tester.widget<EditableText>(find.byType(EditableText));
      expect(field.controller.text, '4A9F 22B1 C0D3 8E7F\n5A16 2C9B 44DE 10F2');
      expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);

      await tester.tap(find.text('Save key'));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.setupBluetooth);
    });
  });

  group('how Back leaves', () {
    testWidgets('it pops when the previous step is the route below', (
      tester,
    ) async {
      start(key: true);
      await open(tester, Routes.setupBluetooth);
      Get.toNamed<void>(Routes.setupPermission);
      await tester.pumpAndSettle();

      await tapBack(tester);

      expect(Get.currentRoute, Routes.setupBluetooth);
      expect(Get.key.currentState!.canPop(), isFalse);
    });

    testWidgets('a resumed Connect replaces itself with Find strap', (
      tester,
    ) async {
      start(key: true);
      await open(tester, Routes.setupConnect);

      await tapBack(tester);

      expect(Get.currentRoute, Routes.setupScan);
      expect(Get.key.currentState!.canPop(), isFalse);
    });

    testWidgets('the system back button does the same', (tester) async {
      start(key: true);
      await open(tester, Routes.setupPermission);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.setupBluetooth);
    });
  });

  group('Connect', () {
    testWidgets('Back while connecting ends the attempt and leaves quietly', (
      tester,
    ) async {
      start(key: true);
      await open(tester, Routes.setupConnect);
      verify(() => services.band.open(any())).called(1);

      await tapBack(tester);

      verify(() => services.band.disconnect()).called(1);
      expect(Get.currentRoute, Routes.setupScan);

      // The interrupted attempt ends after the screen is gone.
      services.openGate.completeError(
        const BandUnavailable('interrupted', failure: BandFailure.interrupted),
      );
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.setupScan);
      expect(tester.takeException(), isNull);
    });
  });
}
