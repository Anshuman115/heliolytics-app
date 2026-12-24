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
import 'package:heliolytics/data/services/api/server_sign_in.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/auth_key/views/auth_key_key_block.dart';
import 'package:heliolytics/modules/setup/views/welcome_view.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../support/getx_test_helpers.dart';
import '../support/setup_state_support.dart';
import '../support/test_server.dart';
import '../modules/setup/support/setup_test_services.dart';

class _MockAuthKeyStorage extends Mock implements AuthKeyStorage {}

void main() {
  setUpAll(() {
    registerFallbackValue(const UserProfile());
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
  });

  late SetupTestServices services;

  void start({required bool key, String? savedKey}) {
    services = SetupTestServices()..wireScanRow();
    addTearDown(services.dispose);
    when(() => services.band.disconnect()).thenAnswer((_) async {});
    when(() => services.band.saveAuthKey(any())).thenAnswer((_) async {});
    final auth = _MockAuthKeyStorage();
    when(() => auth.read()).thenAnswer((_) async => savedKey);
    Get.put<ServerSignIn>(FakeServerSignIn(testServer()));
    Get.put(
      setupStateFor(hasKey: key, band: services.band, auth: auth),
      permanent: true,
    );
    Get.put<BandSessionService>(services.band);
    Get.put<ProfileService>(services.profileService);
    Get.put<ZeppSignInService>(services.zepp);
    Get.put<SetupPermissions>(services.permissions);
    Get.put<SyncOrchestratorService>(services.sync);
    when(
      () => services.sync.startSetupSync(),
    ).thenAnswer((_) async => const SyncAccepted());
  }

  tearDown(resetGetx);

  Future<void> open(
    WidgetTester tester,
    String route, {
    List<GetPage<dynamic>>? pages,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(800, 1600);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        // Find strap ripples while it scans, which never settles.
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        initialRoute: route,
        getPages: pages ?? AppPages.pages,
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
      Routes.setupServer: Routes.intro,
      Routes.setupPassword: Routes.setupServer,
      Routes.setupAboutYou: Routes.setupPassword,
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
      await tester.tapAt(tester.getTopLeft(tapArea) + const Offset(2, 2));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.setupPassword);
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
        find.byKey(AuthKeyKeyBlock.inputKey),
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

      expect(find.text('\u2022' * 8), findsNWidgets(4));
      expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);

      await tester.tap(find.text('Save key'));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.setupBluetooth);
    });
  });

  group('how Back leaves', () {
    for (final below in [
      Routes.strap,
      Routes.strapAlarms,
      Routes.strapActions,
      Routes.manageStrap,
    ]) {
      testWidgets('pairing opened from $below goes back there', (tester) async {
        start(key: true);
        await open(
          tester,
          below,
          pages: [
            GetPage<void>(name: below, page: () => const Text('strap page')),
            ...AppPages.pages.where((page) => page.name != below),
          ],
        );
        Get.toNamed<void>(Routes.setupBluetooth);
        await tester.pumpAndSettle();

        await tapBack(tester);

        expect(Get.currentRoute, below);
        expect(find.text('strap page'), findsOneWidget);
      });
    }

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
