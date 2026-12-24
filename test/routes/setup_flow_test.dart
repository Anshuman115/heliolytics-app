// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/api/server_connection.dart';
import 'package:heliolytics/data/services/api/server_sign_in.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_scanner.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/modules/auth_key/controllers/auth_key_controller.dart';
import 'package:heliolytics/modules/setup/controllers/setup_controller.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/middlewares/setup_gate_middleware.dart';

import '../support/getx_test_helpers.dart';
import '../support/setup_state_support.dart';
import '../support/test_server.dart';
import '../modules/setup/support/setup_test_services.dart';
import '../support/memory_settings.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(const UserProfile());
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
  });

  late SetupTestServices services;
  late UserProfileStorage profiles;

  void start({
    required bool onboarded,
    required bool key,
    ServerConnection? server,
  }) {
    final connection = server ?? testServer();
    Get.put<ServerSignIn>(FakeServerSignIn(connection));
    services = SetupTestServices()..wireScanRow();
    addTearDown(services.dispose);
    profiles = UserProfileStorage(testSettings);
    when(() => services.band.saveAuthKey(any())).thenAnswer((_) async {});
    Get.put(
      setupStateFor(
        server: connection,
        onboardingDone: onboarded,
        hasKey: key,
        band: services.band,
        profiles: profiles,
      ),
      permanent: true,
    );
    Get.put<BandSessionService>(services.band);
    Get.put<ProfileService>(services.profileService);
    Get.put<ZeppSignInService>(services.zepp);
    Get.put<SyncOrchestratorService>(services.sync);
    Get.put<SetupPermissions>(services.permissions);
  }

  tearDown(resetGetx);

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

  testWidgets(
    'a fresh install opens Welcome; Get started asks for the server',
    (tester) async {
      size(tester);
      start(onboarded: false, key: false, server: ServerConnection());
      await tester.pumpWidget(app(Routes.intro));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.intro);
      expect(find.text('Your baseline'), findsOneWidget);
      expect(find.text('Get started'), findsOneWidget);

      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.setupServer);
      expect(find.text('Connect to'), findsOneWidget);
    },
  );

  testWidgets(
    'Continue saves and submits the profile; the gate opens Auth key',
    (tester) async {
      size(tester);
      start(onboarded: false, key: false);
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

      final saved = await profiles.readProfile();
      expect(saved?.name, 'Ada');
      expect(saved?.sex, UserProfile.female);
      expect(await profiles.isOnboardingComplete(), isTrue);
      expect(Get.currentRoute, Routes.auth);
      expect(find.text('Enter your'), findsOneWidget);
      verify(
        () => services.profileService.submitProfile(
          any(),
          edited: any(named: 'edited'),
        ),
      ).called(1);
    },
  );

  testWidgets('saving About you with a retained key starts the strap setup', (
    tester,
  ) async {
    size(tester);
    start(onboarded: false, key: true);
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

    expect(await profiles.isOnboardingComplete(), isTrue);
    expect(Get.currentRoute, SetupWizard.first);
    expect(Get.currentRoute, isNot(Routes.auth));
    expect(Get.currentRoute, isNot(Routes.home));
  });

  testWidgets('Back can deliberately reopen About you with a saved key', (
    tester,
  ) async {
    size(tester);
    start(onboarded: true, key: true);
    await tester.pumpWidget(app(SetupWizard.first));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.auth);

    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.setupAboutYou);
    expect(find.text('Tell us'), findsOneWidget);

    final controller = Get.find<SetupController>();
    controller.setName('Ada');
    controller.setBirthDate('1990-01-01');
    controller.setSex(UserProfile.female);
    controller.setHeight('170');
    controller.setWeight('65');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, SetupWizard.first);
  });

  testWidgets(
    'first run goes Welcome, Server, Password, About you, Auth key, Bluetooth',
    (tester) async {
      size(tester);
      start(onboarded: false, key: false, server: ServerConnection());
      await tester.pumpWidget(app(Routes.intro));
      await tester.pumpAndSettle();
      final visited = <String>[Get.currentRoute];

      await tester.tap(find.text('Get started'));
      await tester.pumpAndSettle();
      visited.add(Get.currentRoute);

      await tester.enterText(find.byType(TextField), 'health.example.com');
      await tester.pump();
      await tester.tap(find.text('Continue'));
      await tester.pumpAndSettle();
      visited.add(Get.currentRoute);

      await tester.enterText(find.byType(TextField), FakeServerSignIn.password);
      await tester.pump();
      await tester.tap(find.text('Sign in'));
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

      Get.find<AuthKeyController>().setDraft(
        '4a9f22b1c0d38e7f5a162c9b44de10f2',
      );
      await tester.pump();
      await tester.tap(find.text('Save key'));
      await tester.pumpAndSettle();
      visited.add(Get.currentRoute);

      expect(visited, [
        Routes.intro,
        Routes.setupServer,
        Routes.setupPassword,
        Routes.setupAboutYou,
        Routes.auth,
        Routes.setupBluetooth,
      ]);
    },
  );

  testWidgets('a wrong address or password stays on its step and says why', (
    tester,
  ) async {
    size(tester);
    start(onboarded: false, key: false, server: ServerConnection());
    await tester.pumpWidget(app(Routes.setupServer));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'nothing.example.com');
    await tester.pump();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.setupServer);
    expect(find.text('No answer from this address.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'health.example.com');
    await tester.pump();
    expect(find.text('No answer from this address.'), findsNothing);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'wrong');
    await tester.pump();
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.setupPassword);
    expect(find.text('Wrong password.'), findsOneWidget);
  });

  testWidgets('a signed-out phone signs in again in You and reopens Home', (
    tester,
  ) async {
    size(tester);
    final server = testServer()..expire(testToken);
    start(onboarded: true, key: true, server: server);
    await tester.pumpWidget(app(Routes.server));
    await tester.pumpAndSettle();
    expect(find.text('Sign in'), findsNWidgets(2));

    await tester.enterText(find.byType(TextField).first, 'health.example.com');
    await tester.enterText(
      find.byType(TextField).last,
      FakeServerSignIn.password,
    );
    await tester.pump();
    await tester.tap(find.widgetWithText(TdButton, 'Sign in'));
    await tester.pumpAndSettle();

    expect(server.status.value, ServerStatus.signedIn);
    expect(server.token, 'hlt_new');
    expect(Get.currentRoute, Routes.home);
  });

  testWidgets('saving a valid key leaves Auth key for Bluetooth', (
    tester,
  ) async {
    size(tester);
    start(onboarded: true, key: false);
    await tester.pumpWidget(app(Routes.auth));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.auth);

    final controller = Get.find<AuthKeyController>();
    controller.setDraft('4a9f22b1c0d38e7f5a162c9b44de10f2');
    await tester.pump();

    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();

    verify(
      () => services.band.saveAuthKey('4a9f22b1c0d38e7f5a162c9b44de10f2'),
    ).called(1);
    expect(Get.currentRoute, Routes.setupBluetooth);
    expect(find.text('STEP 4 OF 7'), findsOneWidget);
  });

  testWidgets(
    'the Bluetooth step sees the radio turn on after the key is saved',
    (tester) async {
      size(tester);
      start(onboarded: true, key: false);
      when(
        () => services.band.bluetoothState(),
      ).thenAnswer((_) async => BandRadioState.off);
      await tester.pumpWidget(app(Routes.auth));
      await tester.pumpAndSettle();

      final controller = Get.find<AuthKeyController>();
      controller.setDraft('4a9f22b1c0d38e7f5a162c9b44de10f2');
      await tester.pump();

      await tester.tap(find.text('Save key'));
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.setupBluetooth);
      expect(find.text('is off'), findsOneWidget);

      services.changes.add(BandRadioState.ready);
      await tester.pumpAndSettle();

      expect(find.text('is on'), findsOneWidget);
    },
  );

  testWidgets(
    'permission, scan and connect carry setup to the first sync step',
    (tester) async {
      size(tester);
      start(onboarded: true, key: true);
      services.battery = 84;
      when(
        () => services.band.bluetoothState(),
      ).thenAnswer((_) async => BandRadioState.ready);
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
    },
  );
}
