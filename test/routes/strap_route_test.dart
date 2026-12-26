// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/strap/link/band_link.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/modules/strap/views/strap_view.dart';
import 'package:heliolytics/modules/strap_workout_detection/controllers/strap_workout_detection_controller.dart';
import 'package:heliolytics/modules/strap_workout_detection/views/strap_workout_detection_view.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../modules/strap/strap_test_support.dart';
import '../support/getx_test_helpers.dart';
import '../support/setup_state_support.dart';

Future<dynamic> _noLink(BandLink link) async {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(_noLink);
  });

  setUp(() {
    Get.put(setupStateFor(), permanent: true);
  });

  tearDown(() {
    resetGetx();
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
        find: fixture.find,
        alarms: fixture.alarms,
        permissions: fixture.permissions,
        settings: fixture.settings,
        detection: fixture.detection,
          server: fixture.server,
        now: () => strapNow,
      ),
    );
  }

  StrapFixture fixture({bool hasKey = true, bool pending = false}) =>
      StrapFixture(
    initialHasKey: hasKey,
    initialHasPendingUpload: pending,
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
          AppPages.pages.firstWhere(
            (page) => page.name == Routes.strapWorkoutDetection,
          ),
          GetPage<void>(
            name: SetupWizard.first,
            page: () => const Text('pairing'),
          ),
          GetPage<void>(
            name: Routes.authKey,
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

    verify(() => strap.sync.manualSync()).called(1);
  });

  testWidgets('upload retries the held bytes', (tester) async {
    final strap = fixture(pending: true);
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

  testWidgets('find device starts the find service', (tester) async {
    final strap = fixture();
    wire(strap);
    await openStrap(tester);

    await tester.tap(find.text('Find device'));
    await tester.pump();

    verify(() => strap.find.start()).called(1);
    expect(find.text('Stop'), findsOneWidget);
  });

  testWidgets('the Workout detection row opens its page and back returns', (
    tester,
  ) async {
    final strap = fixture();
    wire(strap);
    final detection = strap.detection;
    when(() => detection.sensitivity).thenReturn(Rxn());
    Get.put(StrapWorkoutDetectionController(detection: detection));
    await openStrap(tester);

    await tester.ensureVisible(find.text('Workout detection'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Workout detection'));
    await tester.pumpAndSettle();
    expect(find.byType(StrapWorkoutDetectionView), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(StrapWorkoutDetectionView), findsNothing);
    expect(find.byType(StrapView), findsOneWidget);
  });
}
