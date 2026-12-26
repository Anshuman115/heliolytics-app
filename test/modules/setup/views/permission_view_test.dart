// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/services/setup/setup_permissions.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/setup/controllers/permission_controller.dart';
import 'package:heliolytics/modules/setup/views/permission_view.dart';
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
    final services = SetupTestServices();
    addTearDown(() async {
      await services.dispose();
      resetGetx();
    });
    return services;
  }

  testWidgets('ask: explains the one dialog and offers Allow', (tester) async {
    final services = start();
    final controller = services.stagedPermission();
    controller.state.value = SetupPermissionState.ask;
    await _pump(tester, controller);

    expect(find.text('STEP 5 OF 7'), findsOneWidget);
    expect(find.text('Allow'), findsNWidgets(2));
    expect(find.text('nearby scan'), findsOneWidget);
    expect(find.text(SetupCopy.permissionAsk), findsOneWidget);
    expect(find.text(SetupCopy.permissionAskFailedTitle), findsNothing);
    expect(find.text('Nearby devices'), findsOneWidget);
    expect(find.text('Needed'), findsOneWidget);
    expect(find.text('Only to find the strap.'), findsOneWidget);
    expect(find.text("one tap, that's it"), findsOneWidget);
    expect(find.byIcon(TdIcons.radar), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('a request that did not run says so and keeps Allow', (
    tester,
  ) async {
    final services = start();
    final controller = services.stagedPermission();
    controller.requestFailed.value = true;
    await _pump(tester, controller);

    expect(find.text(SetupCopy.permissionAskFailedTitle), findsOneWidget);
    expect(find.text(SetupCopy.permissionAskFailed), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('requesting: waits on Android with a disabled CTA', (
    tester,
  ) async {
    final services = start();
    final controller = services.stagedPermission();
    controller.state.value = SetupPermissionState.requesting;
    await _pump(tester, controller);

    expect(find.text('Tap Allow in the dialog.'), findsOneWidget);
    expect(find.text('Asking…'), findsOneWidget);
    expect(find.text('Waiting on Android.'), findsOneWidget);
    expect(find.text('listening for you'), findsOneWidget);
    expect(find.text('Waiting…'), findsOneWidget);
    expect(find.byIcon(TdIcons.loader), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('granted: confirms the permission and offers Continue', (
    tester,
  ) async {
    final services = start();
    final controller = services.stagedPermission();
    controller.state.value = SetupPermissionState.granted;
    await _pump(tester, controller);

    expect(find.text('Nearby'), findsOneWidget);
    expect(find.text('allowed'), findsOneWidget);
    expect(find.text('The scan can begin.'), findsOneWidget);
    expect(find.text('Granted'), findsOneWidget);
    expect(find.text('Ready for the search.'), findsOneWidget);
    expect(find.text('all clear'), findsOneWidget);
    expect(find.text('Continue'), findsOneWidget);
    expect(find.byIcon(TdIcons.arrowRight), findsOneWidget);
  });

  testWidgets('denied: points at the settings app', (tester) async {
    final services = start();
    final controller = services.stagedPermission();
    controller.state.value = SetupPermissionState.denied;
    await _pump(tester, controller);

    expect(find.text('Scan'), findsOneWidget);
    expect(find.text('is blocked'), findsOneWidget);
    expect(find.text('Permission is off'), findsOneWidget);
    expect(find.text('Scan stays blocked.'), findsOneWidget);
    expect(find.text('Denied'), findsOneWidget);
    expect(find.text('Changed only in settings.'), findsOneWidget);
    expect(find.text('settings fixes this'), findsOneWidget);
    expect(find.text('Open Settings'), findsOneWidget);
    expect(find.text('Then come back here.'), findsOneWidget);
    expect(find.byIcon(TdIcons.settings), findsOneWidget);
    expect(find.byIcon(TdIcons.ban), findsOneWidget);
  });

  testWidgets('Allow asks, then shows granted and opens the scan', (
    tester,
  ) async {
    final services = start();
    final gate = Completer<void>();
    when(
      () => services.permissions.requestNearby(),
    ).thenAnswer((_) => gate.future);
    final controller = services.permissionController();
    await _pump(tester, controller);
    expect(find.text('Needed'), findsOneWidget);

    services.permissionStatus = SetupPermissionStatus.granted;
    await tester.tap(find.widgetWithText(TdButton, 'Allow'));
    await tester.pump();
    expect(find.text('Waiting…'), findsOneWidget);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Granted'), findsOneWidget);

    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.setupScan);
    expect(find.text('scan step'), findsOneWidget);
  });
}

Future<void> _pump(WidgetTester tester, PermissionController controller) async {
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
      home: const PermissionView(),
      getPages: [
        GetPage(name: Routes.setupScan, page: () => const Text('scan step')),
      ],
    ),
  );
  await tester.pumpAndSettle();
}
