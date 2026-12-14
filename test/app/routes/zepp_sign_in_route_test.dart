// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/models/zepp_sign_in.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/app/data/services/strap/auth/zepp_sign_in_service.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_copy.dart';
import 'package:heliolytics/app/modules/auth_key/views/auth_key_settings_view.dart';
import 'package:heliolytics/app/modules/setup/bindings/setup_binding.dart';
import 'package:heliolytics/app/modules/setup/views/auth_key_view.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/bindings/zepp_sign_in_binding.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_link_row.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_copy.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_parts.dart';
import 'package:heliolytics/app/modules/zepp_sign_in/views/zepp_sign_in_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/auth_key/auth_key_test_support.dart';
import '../modules/zepp_sign_in/zepp_sign_in_test_support.dart';

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

mixin _Lifecycle {
  final onStart = InternalFinalCallback<void>(callback: () {});
  final onDelete = InternalFinalCallback<void>(callback: () {});
}

class _MockSetupStateService extends Mock
    with _Lifecycle
    implements SetupStateService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;
  late MockAuthKeyStorage storage;
  late MockZeppSignInService zepp;

  setUpAll(() {
    registerFallbackValue(const UserProfile());
    registerFallbackValue('');
  });

  setUp(() {
    container = ProviderContainer(
      overrides: [
        authKeyStatusProvider.overrideWith((ref) async => true),
        onboardingProvider.overrideWith(_Onboarded.new),
      ],
    );
    Get.put(SetupStateService(container), permanent: true);
    storage = MockAuthKeyStorage();
    when(() => storage.read()).thenAnswer((_) async => null);
    when(() => storage.save(any())).thenAnswer((_) async {});
    final band = MockBandSessionService();
    when(() => band.pairingChanged()).thenAnswer((_) async {});
    final sync = MockSyncOrchestratorService();
    when(() => sync.scheduleAutoConnect()).thenAnswer((_) async {});
    zepp = MockZeppSignInService();
    when(
      () => zepp.availability(),
    ).thenAnswer((_) async => const ZeppSignInCapability(available: true));
    when(
      () => zepp.signIn(
        email: any(named: 'email'),
        password: any(named: 'password'),
      ),
    ).thenAnswer((_) async => keyedAccount);
    Get.put<AuthKeyStorage>(storage, permanent: true);
    Get.put<BandSessionService>(band, permanent: true);
    Get.put<SyncOrchestratorService>(sync, permanent: true);
    Get.put<ZeppSignInService>(zepp, permanent: true);
  });

  tearDown(() {
    resetGetx();
    container.dispose();
  });

  GetPage<void> page(String route) =>
      AppPages.pages.firstWhere((page) => page.name == route);

  Future<void> open(WidgetTester tester, String route) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 900);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(
            name: '/start',
            page: () => Scaffold(
              body: TextButton(
                onPressed: () => Get.toNamed(route),
                child: const Text('open'),
              ),
            ),
          ),
          page(route),
          page(Routes.zeppSignIn),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  Future<void> signInAndUseKey(WidgetTester tester) async {
    await tester.enterText(find.byKey(ZeppFormCard.emailKey), zeppEmail);
    await tester.enterText(find.byKey(ZeppFormCard.passwordKey), zeppPassword);
    await tester.pump();
    await tester.tap(find.byKey(ZeppSignInView.signInKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ZeppSignInView.useKeyKey));
    await tester.pumpAndSettle();
  }

  test('the route is named and carries the Zepp sign-in binding', () {
    expect(Routes.zeppSignIn, '/strap/zepp-sign-in');
    expect(page(Routes.zeppSignIn).binding, isA<ZeppSignInBinding>());
  });

  testWidgets('the route opens Zepp sign-in over the service', (tester) async {
    await open(tester, Routes.zeppSignIn);

    expect(Get.currentRoute, Routes.zeppSignIn);
    expect(find.byType(ZeppSignInView), findsOneWidget);
    expect(find.text(ZeppSignInCopy.title), findsOneWidget);
  });

  group('Auth key page', () {
    testWidgets('the link opens Zepp sign-in; the key it returns fills the '
        'field and Save keeps it', (tester) async {
      await open(tester, Routes.authKey);
      expect(find.byType(AuthKeySettingsView), findsOneWidget);
      expect(find.text(ZeppSignInCopy.pasteOr), findsOneWidget);

      await tester.tap(find.byKey(ZeppLinkRow.pillKey));
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.zeppSignIn);

      await signInAndUseKey(tester);

      expect(Get.currentRoute, Routes.authKey);
      expect(find.text(ZeppSignInCopy.filledNote), findsOneWidget);
      expect(find.text(AuthKeyCopy.note), findsNothing);
      expect(find.text(ZeppSignInCopy.fromZeppChip), findsOneWidget);
      expect(find.text(ZeppSignInCopy.fetched), findsOneWidget);
      expect(find.text(ZeppSignInCopy.entryAgain), findsOneWidget);
      verifyNever(() => storage.save(any()));

      await tester.tap(find.text(AuthKeyCopy.save));
      await tester.pumpAndSettle();

      verify(() => storage.save(zeppKey)).called(1);
      expect(find.text(AuthKeyCopy.savedToast), findsOneWidget);
    });

    testWidgets('leaving Zepp sign-in with no key changes nothing', (
      tester,
    ) async {
      await open(tester, Routes.authKey);
      await tester.tap(find.byKey(ZeppLinkRow.pillKey));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(TdIcons.x));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.authKey);
      expect(find.text(AuthKeyCopy.note), findsOneWidget);
      expect(find.text(ZeppSignInCopy.filledNote), findsNothing);
    });

    testWidgets('a double tap on the link opens one sign-in page', (
      tester,
    ) async {
      await open(tester, Routes.authKey);

      await tester.tap(find.byKey(ZeppLinkRow.pillKey));
      await tester.tap(find.byKey(ZeppLinkRow.pillKey), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.byType(ZeppSignInView), findsOneWidget);

      Get.back<void>();
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.authKey);
    });

    testWidgets('while sign in is not built the link is disabled', (
      tester,
    ) async {
      when(
        () => zepp.availability(),
      ).thenAnswer((_) async => const ZeppSignInCapability(available: false));
      await open(tester, Routes.authKey);

      await tester.tap(find.byKey(ZeppLinkRow.pillKey));
      await tester.pumpAndSettle();

      expect(Get.currentRoute, Routes.authKey);
      expect(find.byType(ZeppSignInView), findsNothing);
    });
  });

  group('setup key gate', () {
    late _MockSetupStateService setup;

    Future<void> openGate(WidgetTester tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 900);
      addTearDown(tester.view.reset);
      setup = _MockSetupStateService();
      when(() => setup.readAuthKey()).thenAnswer((_) async => null);
      when(() => setup.saveAuthKey(any())).thenAnswer((_) async {});
      Get.delete<SetupStateService>(force: true);
      Get.put<SetupStateService>(setup, permanent: true);
      await tester.pumpWidget(
        GetMaterialApp(
          theme: tdTheme(TdMode.light, TdDayState.on),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          initialRoute: '/gate',
          getPages: [
            GetPage<void>(
              name: '/gate',
              page: () => const AuthKeyView(),
              binding: SetupBinding(),
            ),
            GetPage<void>(
              name: Routes.zeppSignIn,
              page: () => const ZeppSignInView(),
              binding: ZeppSignInBinding(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the link opens Zepp sign-in; the key fills the gate and '
        'Save key stores it', (tester) async {
      await openGate(tester);

      await tester.tap(find.byKey(ZeppLinkRow.pillKey));
      await tester.pumpAndSettle();
      expect(Get.currentRoute, Routes.zeppSignIn);
      await signInAndUseKey(tester);

      expect(Get.currentRoute, '/gate');
      expect(find.text(ZeppSignInCopy.filledNote), findsOneWidget);
      expect(find.text('stored on this device'), findsNothing);
      expect(find.text(ZeppSignInCopy.fetched), findsOneWidget);
      verifyNever(() => setup.saveAuthKey(any()));

      await tester.tap(find.text('Save key'));
      await tester.pumpAndSettle();

      verify(() => setup.saveAuthKey(zeppKey)).called(1);
    });

    testWidgets('typing over the key from Zepp brings the old line back', (
      tester,
    ) async {
      await openGate(tester);
      await tester.tap(find.byKey(ZeppLinkRow.pillKey));
      await tester.pumpAndSettle();
      await signInAndUseKey(tester);

      await tester.enterText(find.byType(TextField), 'a3f2');
      await tester.pump();

      expect(find.text('stored on this device'), findsOneWidget);
      expect(find.text(ZeppSignInCopy.filledNote), findsNothing);
    });
  });
}
