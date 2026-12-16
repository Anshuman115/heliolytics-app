// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/modules/setup/controllers/connect_controller.dart';
import 'package:heliolytics/app/modules/setup/controllers/find_strap_controller.dart';
import 'package:heliolytics/app/modules/setup/controllers/permission_controller.dart';
import 'package:heliolytics/app/modules/setup/views/bluetooth_view.dart';
import 'package:heliolytics/app/modules/setup/views/connect_view.dart';
import 'package:heliolytics/app/modules/setup/views/find_strap_view.dart';
import 'package:heliolytics/app/modules/setup/views/permission_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

/// A phone wider than the 360 px OpenPencil frame.
const _phone = Size(412, 900);

void main() {
  setUpAll(() {
    registerFallbackValue(const UserProfile());
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
  });
  tearDown(resetGetx);

  Future<void> show(WidgetTester tester, Widget view) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _phone;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: view,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Every ring, halo and disc is a circle at least as big as the disc; the
  /// hero icon is the 36 px icon. All of them share the body's centre x.
  void expectCentred(WidgetTester tester, {required int circles}) {
    final bodyCentre = _phone.width / 2;
    final found = <double>[];
    for (final element in find.byType(Container).evaluate()) {
      final box = (element.widget as Container).decoration;
      if (box is! BoxDecoration || box.shape != BoxShape.circle) continue;
      final size = tester.getSize(find.byWidget(element.widget));
      if (size.width < 84) continue;
      found.add(tester.getCenter(find.byWidget(element.widget)).dx);
    }
    expect(found, hasLength(circles));
    for (final x in found) {
      expect(x, closeTo(bodyCentre, 0.5));
    }
    final icon = find.byWidgetPredicate((w) => w is Icon && w.size == 36);
    expect(tester.getCenter(icon).dx, closeTo(bodyCentre, 0.5));
  }

  testWidgets('Bluetooth hero is centred, off and on', (tester) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    Get.put(services.bluetoothController());
    await show(tester, const BluetoothView());
    expectCentred(tester, circles: 4); // three rings and the disc

    when(
      () => services.band.bluetoothState(),
    ).thenAnswer((_) async => BandRadioState.ready);
    services.changes.add(BandRadioState.ready);
    await tester.pumpAndSettle();
    expectCentred(tester, circles: 2); // the halo and the disc
  });

  testWidgets('Permission hero is centred, asking and granted', (tester) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.stagedPermission();
    controller.state.value = SetupPermissionState.ask;
    Get.put<PermissionController>(controller);
    await show(tester, const PermissionView());
    expectCentred(tester, circles: 4);

    controller.state.value = SetupPermissionState.granted;
    await tester.pumpAndSettle();
    expectCentred(tester, circles: 2);
  });

  testWidgets('Find strap hero is centred, scanning and none found', (
    tester,
  ) async {
    final services = SetupTestServices()..wireScanRow();
    addTearDown(services.dispose);
    final controller = services.stagedFindStrap();
    controller.state.value = FindStrapState.scanning;
    Get.put<FindStrapController>(controller);
    await show(tester, const FindStrapView());
    expectCentred(tester, circles: 4);

    controller.state.value = FindStrapState.noneFound;
    await tester.pumpAndSettle();
    expectCentred(tester, circles: 4);
  });

  testWidgets('Connect hero is centred, connecting and connected', (
    tester,
  ) async {
    final services = SetupTestServices()..wireScanRow();
    addTearDown(services.dispose);
    final controller = services.stagedConnect();
    controller.state.value = ConnectState.connecting;
    Get.put<ConnectController>(controller);
    await show(tester, const ConnectView());
    expectCentred(tester, circles: 4);

    controller.state.value = ConnectState.connected;
    await tester.pumpAndSettle();
    expectCentred(tester, circles: 2);
  });
}
