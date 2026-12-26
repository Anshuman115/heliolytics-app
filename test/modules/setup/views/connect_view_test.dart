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
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/setup/controllers/connect_controller.dart';
import 'package:heliolytics/modules/setup/views/connect_view.dart';
import 'package:heliolytics/modules/setup/views/setup_copy.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(Duration.zero);
    registerFallbackValue('');
    registerFallbackValue(BandSessionOp.none);
    registerFallbackValue(const UserProfile());
  });

  SetupTestServices start() {
    final services = SetupTestServices()..wireScanRow();
    addTearDown(() async {
      await services.dispose();
      resetGetx();
    });
    return services;
  }

  testWidgets('connecting: handshakes with the strap', (tester) async {
    final services = start();
    final controller = _staged(services);
    controller.state.value = ConnectState.connecting;
    await _pump(tester, controller);

    expect(find.text('STEP 6 OF 7'), findsOneWidget);
    expect(find.text('Connecting'), findsNWidgets(2));
    expect(find.text('to your strap'), findsOneWidget);
    expect(find.text('Helio Strap ..A3F2'), findsOneWidget);
    expect(find.text('84%'), findsOneWidget);
    expect(find.text('Handshaking with the strap.'), findsOneWidget);
    expect(find.text('Authenticating'), findsOneWidget);
    expect(find.text('Connected'), findsOneWidget);
    expect(find.text('Connecting…'), findsOneWidget);
    expect(find.byIcon(TdIcons.watch), findsNWidgets(2));
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('authenticating: verifies the key', (tester) async {
    final services = start();
    final controller = _staged(services);
    controller.state.value = ConnectState.authenticating;
    await _pump(tester, controller);

    expect(find.text('Checking'), findsOneWidget);
    expect(find.text('your key'), findsOneWidget);
    expect(find.text('Verifying the 32-character key.'), findsOneWidget);
    expect(find.text('Checking…'), findsOneWidget);
    expect(find.byIcon(TdIcons.key), findsOneWidget);
    expect(find.byIcon(TdIcons.check), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('retrying: shows the second attempt', (tester) async {
    final services = start();
    final controller = _staged(services);
    controller.state.value = ConnectState.retrying;
    await _pump(tester, controller);

    expect(find.text('Trying'), findsOneWidget);
    expect(find.text('again'), findsOneWidget);
    expect(find.text('Attempt 2 of 2.'), findsOneWidget);
    expect(find.text('Retrying…'), findsOneWidget);
    expect(find.byIcon(TdIcons.link), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('failed: names the failure and offers Retry', (tester) async {
    final services = start();
    final controller = _staged(services);
    controller.state.value = ConnectState.failed;
    controller.failure.value = BandFailure.unreachable;
    controller.failureMessage.value =
        'Could not connect. Close the Zepp app if it is open, then retry.';
    await _pump(tester, controller);

    expect(find.text("Couldn't"), findsOneWidget);
    expect(find.text('connect'), findsOneWidget);
    expect(find.text('Connection failed'), findsOneWidget);
    expect(find.text(controller.failureMessage.value!), findsOneWidget);
    expect(find.text('keep it close'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.byIcon(TdIcons.x), findsNothing);
    expect(find.text(SetupCopy.enterKeyAgain), findsNothing);
    expect(find.byIcon(TdIcons.circleAlert), findsOneWidget);
    expect(find.byIcon(TdIcons.refreshCw), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('a rejected key is marked and opens the key page, not a retry', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final services = start();
    when(() => services.band.automaticConnectBlocked).thenReturn(true);
    final controller = _staged(services);
    controller.state.value = ConnectState.failed;
    controller.failure.value = BandFailure.keyRejected;
    await _pump(tester, controller);

    expect(find.text(SetupCopy.keyRejectedTitle), findsOneWidget);
    expect(find.text(SetupCopy.keyRejected), findsOneWidget);
    expect(find.byIcon(TdIcons.check), findsOneWidget);
    expect(find.byIcon(TdIcons.x), findsOneWidget);
    expect(find.bySemanticsLabel('Connecting, done'), findsOneWidget);
    expect(find.bySemanticsLabel('Authenticating, failed'), findsOneWidget);
    expect(find.bySemanticsLabel('Connected, not started'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('keep it close'), findsNothing);

    await tester.tap(find.text(SetupCopy.enterKeyAgain));
    await tester.pumpAndSettle();
    expect(find.text('key page'), findsOneWidget);
    verifyNever(() => services.band.open(any()));

    Get.back<void>();
    await tester.pumpAndSettle();
    expect(find.text(SetupCopy.enterKeyAgain), findsOneWidget);
    verifyNever(() => services.band.open(any()));
    semantics.dispose();
  });

  testWidgets('each step speaks how far it is', (tester) async {
    final semantics = tester.ensureSemantics();
    final controller = _staged(start());
    controller.state.value = ConnectState.authenticating;
    await _pump(tester, controller);
    expect(find.bySemanticsLabel('Connecting, done'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Authenticating, in progress'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Connected, not started'), findsOneWidget);

    controller.state.value = ConnectState.failed;
    controller.failure.value = BandFailure.unreachable;
    await tester.pumpAndSettle();
    for (final step in ['Connecting', 'Authenticating', 'Connected']) {
      expect(find.bySemanticsLabel('$step, not finished'), findsOneWidget);
    }
    semantics.dispose();
  });

  testWidgets('connected: ticks every step and offers Continue', (
    tester,
  ) async {
    final services = start();
    final controller = _staged(services);
    controller.state.value = ConnectState.connected;
    await _pump(tester, controller);

    expect(find.text("You're"), findsOneWidget);
    expect(find.text('connected'), findsOneWidget);
    expect(find.text('84% battery.'), findsOneWidget);
    expect(find.text('ready to sync'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.byIcon(TdIcons.check), findsNWidgets(3));
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('the attempt walks connecting, authenticating and connected', (
    tester,
  ) async {
    final services = start();
    services.battery = 84;
    final controller = services.connectController();
    await _pump(tester, controller);
    expect(find.text('Handshaking with the strap.'), findsOneWidget);

    services.phase.value = BandConnectPhase.authenticating;
    await tester.pump();
    expect(find.text('Verifying the 32-character key.'), findsOneWidget);

    services.completeConnect();
    await tester.pumpAndSettle();
    expect(find.text('84% battery.'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.setupFirstSync);
    expect(find.text('first sync step'), findsOneWidget);
  });
}

StagedConnectController _staged(SetupTestServices services) {
  final controller = services.stagedConnect();
  controller.strapName.value = 'Helio Strap ..A3F2';
  controller.battery.value = 84;
  return controller;
}

Future<void> _pump(WidgetTester tester, ConnectController controller) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(800, 1600);
  addTearDown(tester.view.reset);
  Get.put(controller);
  await tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: const ConnectView(),
      getPages: [
        GetPage(name: Routes.authKey, page: () => const Text('key page')),
        GetPage(
          name: Routes.setupFirstSync,
          page: () => const Text('first sync step'),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}
