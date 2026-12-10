import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/setup/controllers/permission_controller.dart';

import '../../../../support/getx_test_helpers.dart';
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

  test('a refused request leaves the step denied', () async {
    final controller = services.permissionController();
    await controller.load();

    services.permissionStatus = SetupPermissionStatus.blocked;
    await controller.allow();
    expect(controller.state.value, SetupPermissionState.denied);
  });

  test(
    'a failed request shows denied instead of staying in requesting',
    () async {
      when(
        () => services.permissions.requestNearby(),
      ).thenThrow(StateError('no activity'));
      final controller = services.permissionController();
      await controller.load();

      await controller.allow();
      expect(controller.state.value, SetupPermissionState.denied);
    },
  );

  test('openSettings asks the phone to open its settings', () async {
    final controller = services.permissionController();
    await controller.openSettings();
    verify(() => services.permissions.openSettings()).called(1);
  });

  test(
    'refreshPermission moves to granted and leaves other states alone',
    () async {
      final controller = services.permissionController();
      await controller.load();
      expect(controller.state.value, SetupPermissionState.ask);

      services.permissionStatus = SetupPermissionStatus.blocked;
      await controller.refreshPermission();
      expect(controller.state.value, SetupPermissionState.ask);

      services.permissionStatus = SetupPermissionStatus.granted;
      await controller.refreshPermission();
      expect(controller.state.value, SetupPermissionState.granted);
    },
  );
}
