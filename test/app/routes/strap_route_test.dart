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
import 'package:heliolytics/app/data/services/strap/link/band_link.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../modules/strap/strap_test_support.dart';
import '../../support/getx_test_helpers.dart';

Future<dynamic> _noLink(BandLink link) async {}

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  setUpAll(() {
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(_noLink);
  });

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

  /// Registers the controller the route's binding would build, over the
  /// fixture's mocks.
  void wire(StrapFixture fixture) {
    when(
      () => fixture.band.withLink<void>(any(), any()),
    ).thenAnswer((_) async {});
    Get.put<StrapController>(
      StrapController(
        band: fixture.band,
        sync: fixture.sync,
        health: fixture.health,
        auth: fixture.auth,
        notes: fixture.notes,
        find: fixture.find,
        now: () => strapNow,
      ),
    );
  }

  StrapFixture fixture({bool hasKey = true}) => StrapFixture(
    initialHasKey: hasKey,
    initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
    healthState: healthReady(reported: 85, choice: 85),
  );

  Future<void> openStrap(WidgetTester tester) async {
    final strap = AppPages.pages.firstWhere(
      (page) => page.name == Routes.strap,
    );
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          strap,
          GetPage<void>(
            name: SetupWizard.first,
            page: () => const Text('pairing'),
          ),
          GetPage<void>(
            name: Routes.settingsAuthKey,
            page: () => const Text('auth key'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.strap);
    await tester.pumpAndSettle();
  }

  testWidgets('the strap route opens the new page over the services', (
    tester,
  ) async {
    final strap = fixture();
    wire(strap);

    await openStrap(tester);

    expect(find.byType(StrapView), findsOneWidget);
    expect(Get.find<StrapController>().state, StrapPageState.connected);
  });

  testWidgets('the back action returns to the page that opened strap', (
    tester,
  ) async {
    wire(fixture());
    await openStrap(tester);

    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();

    expect(find.text('start'), findsOneWidget);
    expect(find.byType(StrapView), findsNothing);
  });

  testWidgets('sync now asks the orchestrator to connect', (tester) async {
    final strap = fixture();
    wire(strap);
    await openStrap(tester);
    clearInteractions(strap.sync);

    await tester.tap(find.text('Sync now'));
    await tester.pump();

    verify(() => strap.sync.connect()).called(1);
  });

  testWidgets('upload retries the held bytes', (tester) async {
    final strap = fixture();
    wire(strap);
    await openStrap(tester);
    clearInteractions(strap.sync);

    await tester.tap(find.text('Upload'));
    await tester.pump();

    verify(() => strap.sync.retryLastUpload()).called(1);
  });

  testWidgets('scan opens the pairing flow', (tester) async {
    wire(fixture());
    await openStrap(tester);

    await tester.tap(find.text('Scan'));
    await tester.pumpAndSettle();

    expect(find.text('pairing'), findsOneWidget);
    expect(find.byType(StrapView), findsNothing);
  });

  testWidgets('the bluetooth action opens the pairing flow', (tester) async {
    wire(fixture());
    await openStrap(tester);

    await tester.tap(find.byIcon(TdIcons.bluetooth));
    await tester.pumpAndSettle();

    expect(find.text('pairing'), findsOneWidget);
  });

  testWidgets('add key opens the auth key screen', (tester) async {
    wire(fixture(hasKey: false));
    await openStrap(tester);

    expect(find.text('Auth key required'), findsOneWidget);
    await tester.tap(find.text('Add key'));
    await tester.pumpAndSettle();

    expect(find.text('auth key'), findsOneWidget);
  });

  testWidgets('the key banner also opens the auth key screen', (tester) async {
    wire(fixture(hasKey: false));
    await openStrap(tester);

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(find.text('auth key'), findsOneWidget);
  });

  testWidgets('find device buzzes through the link', (tester) async {
    final strap = fixture();
    wire(strap);
    await openStrap(tester);

    await tester.tap(find.text('Find device'));
    await tester.pump();

    verify(
      () => strap.band.withLink<void>(BandSessionOp.motorProof, any()),
    ).called(1);
  });
}
