import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/setup/controllers/connect_controller.dart';

import '../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

void main() {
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
}
