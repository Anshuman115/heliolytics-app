import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/setup/controllers/permission_controller.dart';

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

  setUp(() => services = SetupTestServices());
  tearDown(() async {
    await services.dispose();
    resetGetx();
  });

  test('load asks when Android can still show the dialog', () async {
    final controller = services.permissionController();
    await controller.load();
    expect(controller.state.value, SetupPermissionState.ask);
  });

  test('load shows denied when only settings can change it', () async {
    services.permissionStatus = SetupPermissionStatus.blocked;
    final controller = services.permissionController();
    await controller.load();
    expect(controller.state.value, SetupPermissionState.denied);
  });

  test('load shows granted when the phone already allowed it', () async {
    services.permissionStatus = SetupPermissionStatus.granted;
    final controller = services.permissionController();
    await controller.load();
    expect(controller.state.value, SetupPermissionState.granted);
  });

  test('allow asks, waits in requesting, then shows granted', () async {
    final gate = Completer<void>();
    when(
      () => services.permissions.requestNearby(),
    ).thenAnswer((_) => gate.future);
    final controller = services.permissionController();
    await controller.load();

    services.permissionStatus = SetupPermissionStatus.granted;
    final allowing = controller.allow();
    await Future<void>.delayed(Duration.zero);
    expect(controller.state.value, SetupPermissionState.requesting);

    gate.complete();
    await allowing;
    expect(controller.state.value, SetupPermissionState.granted);
    verify(() => services.permissions.requestNearby()).called(1);
  });

  test('a first refusal can be asked again', () async {
    final controller = services.permissionController();
    await controller.load();

    await controller.allow();

    expect(controller.state.value, SetupPermissionState.ask);
    expect(controller.requestFailed.value, isFalse);
    await controller.allow();
    verify(() => services.permissions.requestNearby()).called(2);
  });

  test('a return to the app while the dialog is up changes nothing', () async {
    final gate = Completer<void>();
    when(
      () => services.permissions.requestNearby(),
    ).thenAnswer((_) => gate.future);
    final controller = services.permissionController();
    await controller.load();
    final allowing = controller.allow();

    await controller.refreshPermission();
    expect(controller.state.value, SetupPermissionState.requesting);
    await controller.allow();
    verify(() => services.permissions.requestNearby()).called(1);

    services.permissionStatus = SetupPermissionStatus.granted;
    gate.complete();
    await allowing;
    expect(controller.state.value, SetupPermissionState.granted);
  });

  test('a read begun before the dialog cannot end its wait', () async {
    final slow = Completer<SetupPermissionStatus>();
    final gate = Completer<void>();
    final controller = services.permissionController();
    await controller.load();
    when(
      () => services.permissions.nearbyStatus(),
    ).thenAnswer((_) => slow.future);
    when(
      () => services.permissions.requestNearby(),
    ).thenAnswer((_) => gate.future);
    final reading = controller.refreshPermission();
    final allowing = controller.allow();

    slow.complete(SetupPermissionStatus.askable);
    await reading;
    expect(controller.state.value, SetupPermissionState.requesting);

    gate.complete();
    await allowing;
    expect(controller.state.value, SetupPermissionState.ask);
  });

  test('a refused request leaves the step denied', () async {
    final controller = services.permissionController();
    await controller.load();

    services.permissionStatus = SetupPermissionStatus.blocked;
    await controller.allow();
    expect(controller.state.value, SetupPermissionState.denied);
  });

  test(
    'a failed request offers a retry instead of a permanent refusal',
    () async {
      when(
        () => services.permissions.requestNearby(),
      ).thenThrow(StateError('no activity'));
      final controller = services.permissionController();
      await controller.load();

      await controller.allow();
      expect(controller.state.value, SetupPermissionState.ask);
      expect(controller.requestFailed.value, isTrue);

      services.permissionStatus = SetupPermissionStatus.granted;
      await controller.refreshPermission();
      expect(controller.state.value, SetupPermissionState.granted);
      expect(controller.requestFailed.value, isFalse);
    },
  );

  test('a failed request shows what the phone says when it can', () async {
    when(
      () => services.permissions.requestNearby(),
    ).thenThrow(StateError('no activity'));
    services.permissionStatus = SetupPermissionStatus.blocked;
    final controller = services.permissionController();

    await controller.allow();

    expect(controller.state.value, SetupPermissionState.denied);
    expect(controller.requestFailed.value, isFalse);
  });

  test('an answer that cannot be read offers a retry', () async {
    when(
      () => services.permissions.nearbyStatus(),
    ).thenAnswer((_) async => throw StateError('no answer'));
    final controller = services.permissionController();

    await controller.allow();

    expect(controller.state.value, SetupPermissionState.ask);
    expect(controller.requestFailed.value, isTrue);
  });

  test('openSettings asks the phone to open its settings', () async {
    final controller = services.permissionController();
    await controller.openSettings();
    verify(() => services.permissions.openSettings()).called(1);
  });

  test(
    'refreshPermission follows a change made in the settings',
    () async {
      final controller = services.permissionController();
      await controller.load();
      expect(controller.state.value, SetupPermissionState.ask);

      services.permissionStatus = SetupPermissionStatus.blocked;
      await controller.refreshPermission();
      expect(controller.state.value, SetupPermissionState.denied);

      services.permissionStatus = SetupPermissionStatus.granted;
      await controller.refreshPermission();
      expect(controller.state.value, SetupPermissionState.granted);
    },
  );
}
