import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/setup/controllers/connect_controller.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../support/getx_test_helpers.dart';
import '../../../support/haptics_support.dart';
import '../support/setup_test_services.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(const UserProfile());
  });

  late SetupTestServices services;

  setUp(() => services = SetupTestServices()..wireScanRow());
  tearDown(() async {
    await services.dispose();
    resetGetx();
  });

  test('connect starts in connecting and reads the saved strap', () async {
    final controller = services.connectController();
    controller.onInit();
    await Future<void>.delayed(Duration.zero);

    expect(controller.state.value, ConnectState.connecting);
    expect(controller.strapName.value, 'Helio Strap ..A3F2');
    expect(controller.battery.value, isNull);
    verify(() => services.band.open(BandSessionOp.strapConfig)).called(1);
  });

  test(
    'the attempt phase moves connecting to authenticating and retrying',
    () async {
      final controller = services.connectController();
      controller.onInit();
      await Future<void>.delayed(Duration.zero);

      services.phase.value = BandConnectPhase.authenticating;
      expect(controller.state.value, ConnectState.authenticating);

      services.phase.value = BandConnectPhase.retrying;
      expect(controller.state.value, ConnectState.retrying);
    },
  );

  test('a finished attempt shows connected and the saved battery', () async {
    services.battery = 84;
    final controller = services.connectController();
    controller.onInit();
    await Future<void>.delayed(Duration.zero);

    services.completeConnect();
    await Future<void>.delayed(Duration.zero);

    expect(controller.state.value, ConnectState.connected);
    expect(controller.battery.value, 84);
    verify(() => services.lease.release()).called(1);
  });

  test('pairing is felt once, and later link changes are not', () async {
    final felt = recordHaptics();
    final controller = services.connectController();
    controller.onInit();
    await Future<void>.delayed(Duration.zero);
    services.phase.value = BandConnectPhase.authenticating;
    expect(felt, isEmpty);

    services.completeConnect();
    await Future<void>.delayed(Duration.zero);
    expect(felt, [successTick]);

    // The band reconnects by itself.
    services.phase.value = BandConnectPhase.retrying;
    services.snapshot.value = const BandSessionSnapshot(
      linkState: BandLinkState.connected,
    );
    await Future<void>.delayed(Duration.zero);
    expect(felt, [successTick]);
  });

  test('Back before the strap answers is silent', () async {
    final felt = recordHaptics();
    when(() => services.band.disconnect()).thenAnswer((_) async {});
    final controller = services.connectController();
    controller.onInit();
    await Future<void>.delayed(Duration.zero);

    await controller.cancelAttempt();
    services.completeConnect();
    await Future<void>.delayed(Duration.zero);

    expect(controller.state.value, isNot(ConnectState.connected));
    expect(felt, isEmpty);
  });

  test('a failed attempt is silent and a vibration fault is harmless', () async {
    final felt = recordHaptics(fails: true);
    services.openError = const BandUnavailable(
      'ignored',
      failure: BandFailure.unreachable,
    );
    final controller = services.connectController();
    controller.onInit();
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.value, ConnectState.failed);
    expect(felt, isEmpty);

    services.nextConnect();
    services.completeConnect();
    await controller.retry();
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.value, ConnectState.connected);
    expect(felt, [successTick]);
  });

  test('Back during an attempt does not hold the strap disconnected', () async {
    when(() => services.band.disconnect()).thenAnswer((_) async {});
    final controller = services.connectController();
    controller.onInit();
    await Future<void>.delayed(Duration.zero);

    await controller.cancelAttempt();

    verifyInOrder([
      () => services.band.disconnect(),
      () => services.band.endOwnerHold(),
    ]);
  });

  test('a refused admission shows failed with the band message', () async {
    services.openError = const BandUnavailable(
      'ignored',
      failure: BandFailure.keyRejected,
    );
    final controller = services.connectController();
    controller.onInit();
    await Future<void>.delayed(Duration.zero);

    expect(controller.state.value, ConnectState.failed);
    expect(
      controller.failureMessage.value,
      bandFailureMessage(BandFailure.keyRejected),
    );
  });

  test('a busy strap shows the admission message', () async {
    services.openError = const BandUnavailable('The strap is busy');
    final controller = services.connectController();
    controller.onInit();
    await Future<void>.delayed(Duration.zero);

    expect(controller.state.value, ConnectState.failed);
    expect(controller.failureMessage.value, 'The strap is busy');
  });

  test('a link lost after connecting shows failed', () async {
    final controller = services.connectController();
    controller.onInit();
    await Future<void>.delayed(Duration.zero);
    services.completeConnect();
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.value, ConnectState.connected);

    services.snapshot.value = const BandSessionSnapshot(
      linkState: BandLinkState.error,
      errorMessage: 'Strap disconnected. Open the app to reconnect.',
      failure: BandFailure.linkLost,
    );

    expect(controller.state.value, ConnectState.failed);
    expect(
      controller.failureMessage.value,
      'Strap disconnected. Open the app to reconnect.',
    );
  });

  test('retry starts a fresh attempt', () async {
    services.openError = const BandUnavailable(
      'ignored',
      failure: BandFailure.unreachable,
    );
    final controller = services.connectController();
    controller.onInit();
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.value, ConnectState.failed);

    services.nextConnect();
    final retry = controller.retry();
    expect(controller.state.value, ConnectState.connecting);
    expect(controller.failureMessage.value, isNull);

    services.completeConnect();
    await retry;
    expect(controller.state.value, ConnectState.connected);
  });

  group('a rejected key', () {
    late bool blocked;

    setUp(() {
      blocked = true;
      when(
        () => services.band.automaticConnectBlocked,
      ).thenAnswer((_) => blocked);
      services.openError = const BandUnavailable(
        'ignored',
        failure: BandFailure.keyRejected,
      );
    });

    Future<ConnectController> rejected(WidgetTester tester) async {
      final controller = Get.put(services.connectController());
      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: Routes.setupConnect,
          getPages: [
            GetPage(name: Routes.setupConnect, page: () => const Text('step')),
            GetPage(name: Routes.authKey, page: () => const Text('key page')),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(controller.failure.value, BandFailure.keyRejected);
      verify(() => services.band.open(any())).called(1);
      return controller;
    }

    testWidgets('Back without a new key keeps the failure and does not retry', (
      tester,
    ) async {
      final controller = await rejected(tester);

      final entering = controller.enterKeyAgain();
      await tester.pumpAndSettle();
      expect(find.text('key page'), findsOneWidget);
      Get.back<void>();
      await tester.pumpAndSettle();
      await entering;

      expect(controller.state.value, ConnectState.failed);
      expect(controller.failure.value, BandFailure.keyRejected);
      verifyNever(() => services.band.open(any()));
    });

    testWidgets('a saved key connects once, and can be rejected again', (
      tester,
    ) async {
      final controller = await rejected(tester);

      for (var turn = 0; turn < 2; turn++) {
        blocked = true;
        final entering = controller.enterKeyAgain();
        final again = controller.enterKeyAgain();
        await tester.pumpAndSettle();
        blocked = false;
        Get.back<void>();
        await tester.pumpAndSettle();
        await Future.wait([entering, again]);

        verify(() => services.band.open(any())).called(1);
        expect(controller.failure.value, BandFailure.keyRejected);
      }

      services.nextConnect();
      services.completeConnect();
      final entering = controller.enterKeyAgain();
      await tester.pumpAndSettle();
      Get.back<void>();
      await tester.pumpAndSettle();
      await entering;
      expect(controller.state.value, ConnectState.connected);
      expect(controller.failure.value, isNull);
    });

    testWidgets('a key saved after leaving the step does not connect', (
      tester,
    ) async {
      final controller = await rejected(tester);

      final entering = controller.enterKeyAgain();
      await tester.pumpAndSettle();
      blocked = false;
      await controller.cancelAttempt();
      Get.back<void>();
      await tester.pumpAndSettle();
      await entering;

      verifyNever(() => services.band.open(any()));
    });
  });
}
