// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/strap_pairing.dart';
import 'package:heliolytics/app/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/modules/setup/controllers/setup_controller.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/app/routes/middlewares/setup_gate_middleware.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/setup/support/setup_test_services.dart';

class _MockStrapPairing extends Mock implements StrapPairing {}

class _IncompleteOnboarding extends OnboardingNotifier {
  UserProfile? saved;

  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: false, profile: null);

  @override
  Future<void> saveProfile(UserProfile profile) async {
    saved = profile;
    state = OnboardingState(onboardingComplete: true, profile: profile);
  }
}

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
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
  late StateProvider<bool> hasKey;

  void start({required bool onboarded, required bool key}) {
    services = SetupTestServices()..wireScanRow();
    addTearDown(services.dispose);
    pairing = _MockStrapPairing();
    hasKey = StateProvider<bool>((_) => key);
    container = ProviderContainer(
      overrides: [
        authKeyStatusProvider.overrideWith((ref) async => ref.watch(hasKey)),
        onboardingProvider.overrideWith(
          onboarded ? _Onboarded.new : _IncompleteOnboarding.new,
        ),
        strapPairingProvider.overrideWithValue(pairing),
      ],
    );
    when(() => pairing.saveAuthKey(any())).thenAnswer((_) async {
      container.read(hasKey.notifier).state = true;
    });
    Get.put(SetupStateService(container), permanent: true);
    Get.put<BandSessionService>(services.band);
    Get.put<ProfileService>(services.profileService);
    Get.put<ZeppSignInService>(services.zepp);
    Get.put<SetupPermissions>(services.permissions);
  }

  tearDown(() {
    resetGetx();
    container.dispose();
  });

  void size(WidgetTester tester) {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
  }

  Widget app(String initialRoute) => GetMaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    // Find strap ripples while it scans, which never settles.
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: true),
      child: child!,
    ),
    initialRoute: initialRoute,
    getPages: [
      for (final page in AppPages.pages)
        if (page.name == Routes.home)
          GetPage<void>(
            name: Routes.home,
            page: () => const Center(child: Text('home')),
            middlewares: [SetupGateMiddleware()],
          )
        else if (page.name == Routes.setupFirstSync)
          GetPage<void>(
            name: Routes.setupFirstSync,
            page: () => const Center(child: Text('first sync step')),
            middlewares: [SetupGateMiddleware()],
          )
        else
          page,
    ],
  );

  testWidgets('a fresh install opens Welcome; Get started opens About you', (
    tester,
  ) async {
    size(tester);
    start(onboarded: false, key: false);
    await container.read(authKeyStatusProvider.future);
    await tester.pumpWidget(app(Routes.intro));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.intro);
    expect(find.text('Your baseline'), findsOneWidget);
    expect(find.text('Get started'), findsOneWidget);

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.setupAboutYou);
    expect(find.text('Tell us'), findsOneWidget);
  });

  testWidgets('Continue saves and submits the profile; the gate opens Auth key', (
    tester,
  ) async {
    size(tester);
    start(onboarded: false, key: false);
    await container.read(authKeyStatusProvider.future);
    await tester.pumpWidget(app(Routes.setupAboutYou));
    await tester.pumpAndSettle();

    final controller = Get.find<SetupController>();
    controller.setName('Ada');
    controller.setBirthDate('1990-01-01');
    controller.setSex(UserProfile.female);
    controller.setHeight('170');
    controller.setWeight('65');
    await tester.pump();

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    final onboarding =
        container.read(onboardingProvider.notifier) as _IncompleteOnboarding;
    expect(onboarding.saved?.name, 'Ada');
    expect(onboarding.saved?.sex, UserProfile.female);
    expect(Get.currentRoute, Routes.auth);
    expect(find.text('Enter your'), findsOneWidget);
    verify(() => services.profileService.submitProfile(any())).called(1);
  });

  testWidgets('first run goes Welcome, About you, Auth key, Bluetooth', (
    tester,
  ) async {
    size(tester);
    start(onboarded: false, key: false);
    await container.read(authKeyStatusProvider.future);
    await tester.pumpWidget(app(Routes.intro));
    await tester.pumpAndSettle();
    final visited = <String>[Get.currentRoute];

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    visited.add(Get.currentRoute);

    final controller = Get.find<SetupController>();
    controller.setName('Ada');
    controller.setBirthDate('1990-01-01');
    controller.setSex(UserProfile.female);
    controller.setHeight('170');
    controller.setWeight('65');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    visited.add(Get.currentRoute);

    Get.find<SetupController>().setAuthKey('4a9f22b1c0d38e7f5a162c9b44de10f2');
    await tester.pump();
    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();
    visited.add(Get.currentRoute);

    expect(visited, [
      Routes.intro,
      Routes.setupAboutYou,
      Routes.auth,
      Routes.setupBluetooth,
    ]);
  });

  testWidgets('saving a valid key leaves Auth key for Bluetooth', (tester) async {
    size(tester);
    start(onboarded: true, key: false);
    await container.read(authKeyStatusProvider.future);
    await tester.pumpWidget(app(Routes.auth));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.auth);

    final controller = Get.find<SetupController>();
    controller.setAuthKey('4a9f22b1c0d38e7f5a162c9b44de10f2');
    await tester.pump();

    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();

    verify(
      () => pairing.saveAuthKey('4a9f22b1c0d38e7f5a162c9b44de10f2'),
    ).called(1);
    expect(Get.currentRoute, Routes.setupBluetooth);
    expect(find.text('STEP 2 OF 5'), findsOneWidget);
  });

  testWidgets('the Bluetooth step sees the radio turn on after the key is saved', (
    tester,
  ) async {
    size(tester);
    start(onboarded: true, key: false);
    when(
      () => services.band.bluetoothState(),
    ).thenAnswer((_) async => BandRadioState.off);
    await container.read(authKeyStatusProvider.future);
    await tester.pumpWidget(app(Routes.auth));
    await tester.pumpAndSettle();

    final controller = Get.find<SetupController>();
    controller.setAuthKey('4a9f22b1c0d38e7f5a162c9b44de10f2');
    await tester.pump();

    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.setupBluetooth);
    expect(find.text('is off'), findsOneWidget);

    services.changes.add(BandRadioState.ready);
    await tester.pumpAndSettle();

    expect(find.text('is on'), findsOneWidget);
  });

  testWidgets('permission, scan and connect carry setup to the first sync step', (
    tester,
  ) async {
    size(tester);
    start(onboarded: true, key: true);
    services.battery = 84;
    when(
      () => services.band.bluetoothState(),
    ).thenAnswer((_) async => BandRadioState.ready);
    await container.read(authKeyStatusProvider.future);
    await tester.pumpWidget(app(Routes.setupBluetooth));
    await tester.pumpAndSettle();

    expect(find.text('is on'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.setupPermission);
    expect(find.text('Allow'), findsNWidgets(2));
    expect(find.text('Needed'), findsOneWidget);

    services.permissionStatus = SetupPermissionStatus.granted;
    await tester.tap(find.widgetWithText(TdButton, 'Allow'));
    await tester.pumpAndSettle();
    expect(find.text('Granted'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.setupScan);
    expect(find.text('Bluetooth on · searching'), findsOneWidget);

    services.hits.add([
      const BandScanHit(
        id: 'AA:BB:CC:DD:A3:F2',
        name: 'Helio Strap ..A3F2',
        rssi: -48,
      ),
    ]);
    await tester.pump();
    services.endScan();
    await tester.pumpAndSettle();

    expect(find.text('Pick your'), findsOneWidget);
    await tester.tap(find.widgetWithText(TdButton, 'Connect'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.setupConnect);
    expect(find.text('Handshaking with the strap.'), findsOneWidget);
    verify(
      () => services.band.pairWith(
        'AA:BB:CC:DD:A3:F2',
        name: 'Helio Strap ..A3F2',
      ),
    ).called(1);

    services.completeConnect();
    await tester.pumpAndSettle();
    expect(find.text('84% battery.'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.setupFirstSync);
    expect(find.text('first sync step'), findsOneWidget);
  });
}
