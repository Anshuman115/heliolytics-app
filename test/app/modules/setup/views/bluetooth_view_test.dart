// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/app/modules/setup/controllers/bluetooth_controller.dart';
import 'package:heliolytics/app/modules/setup/views/bluetooth_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));
  tearDown(resetGetx);

  testWidgets('off: explains the radio and offers Turn on Bluetooth', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.bluetoothController();
    await _pump(tester, controller);

    expect(find.text('STEP 2 OF 5'), findsOneWidget);
    expect(find.text('Bluetooth'), findsNWidgets(2));
    expect(find.text('is off'), findsOneWidget);
    expect(find.text('Sync needs a live radio.'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('Turn it on to continue.'), findsOneWidget);
    expect(find.text('no radio, no sync'), findsOneWidget);
    expect(find.text('Turn on Bluetooth'), findsOneWidget);
    expect(find.text('almost there'), findsNothing);
    expect(find.byIcon(TdIcons.bluetooth), findsNWidgets(2));
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('requesting: shows progress and disables the CTA', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.bluetoothController();
    controller.bluetoothRequesting.value = true;
    await _pump(tester, controller);

    expect(find.text('Turning'), findsOneWidget);
    expect(find.text('Bluetooth on'), findsOneWidget);
    expect(find.text('Android is switching it on.'), findsOneWidget);
    expect(find.text('Bluetooth'), findsOneWidget);
    expect(find.text('Turning on…'), findsNWidgets(2));
    expect(find.text('Hang tight for a second.'), findsOneWidget);
    expect(find.text('almost there'), findsOneWidget);
    expect(find.text('no radio, no sync'), findsNothing);
    expect(find.byIcon(TdIcons.loader), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('refused: explains the turn-on was turned down', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.bluetoothController();
    controller.bluetoothTurnOnFailed.value = true;
    await _pump(tester, controller);

    expect(find.text('STEP 2 OF 5'), findsOneWidget);
    expect(find.text('Bluetooth'), findsNWidgets(2));
    expect(find.text('stayed off'), findsOneWidget);
    expect(find.text('The request was turned down.'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('Try again, or use quick settings.'), findsOneWidget);
    expect(find.text('no radio, no sync'), findsNothing);
    expect(find.text('Turn on Bluetooth'), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('turned on: confirms the radio and offers Continue', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.bluetoothController();
    when(
      () => services.band.bluetoothState(),
    ).thenAnswer((_) async => BandRadioState.ready);
    await _pump(tester, controller);

    expect(find.text('Bluetooth'), findsNWidgets(2));
    expect(find.text('is on'), findsOneWidget);
    expect(find.text('Radio is ready.'), findsOneWidget);
    expect(find.text('On'), findsOneWidget);
    expect(find.text('Next: allow nearby scan.'), findsOneWidget);
    expect(find.text('that was easy'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.byIcon(TdIcons.arrowRight), findsOneWidget);
    expect(find.byIcon(TdIcons.bluetooth), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('coming back to the app re-reads the adapter', (tester) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.bluetoothController();
    await _pump(tester, controller);
    expect(find.text('Turn on Bluetooth'), findsOneWidget);

    when(
      () => services.band.bluetoothState(),
    ).thenAnswer((_) async => BandRadioState.ready);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Continue'), findsOneWidget);
    expect(find.text('is on'), findsOneWidget);
  });
}

Future<void> _pump(WidgetTester tester, BluetoothController controller) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
  Get.put(controller);
  await tester.pumpWidget(
    MaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: const BluetoothView(),
    ),
  );
  await tester.pumpAndSettle();
}
