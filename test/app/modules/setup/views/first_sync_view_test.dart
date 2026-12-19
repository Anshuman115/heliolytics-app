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
import 'package:heliolytics/app/modules/setup/controllers/first_sync_controller.dart';
import 'package:heliolytics/app/modules/setup/views/first_sync_view.dart';

import '../../../../support/getx_test_helpers.dart';
import '../support/setup_test_services.dart';

void main() {
  setUpAll(() => registerFallbackValue(const UserProfile()));
  tearDown(resetGetx);

  testWidgets('ready: says what comes over and offers Start syncing', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.firstSyncController();
    await _pump(tester, controller);

    expect(find.text('STEP 6 OF 6'), findsOneWidget);
    expect(find.text('First sync'), findsOneWidget);
    expect(find.text('takes a while'), findsOneWidget);
    expect(find.text('Everything the strap holds comes over.'), findsOneWidget);
    expect(find.text('30'), findsOneWidget);
    expect(find.text('min at most'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('history'), findsOneWidget);
    expect(find.text('Once'), findsOneWidget);
    expect(find.text('then only new'), findsOneWidget);
    expect(find.text('Keep the strap close and the app open.'), findsOneWidget);
    expect(find.text('WHAT COMES OVER'), findsOneWidget);
    expect(find.text('Nights and sleep stages'), findsOneWidget);
    expect(find.text('Heart rate, HRV and SpO2'), findsOneWidget);
    expect(find.text('Workouts and steps'), findsOneWidget);
    expect(find.text('Stress and breathing'), findsOneWidget);
    expect(find.text('worth the wait'), findsOneWidget);
    expect(find.text('Start syncing'), findsOneWidget);
    expect(find.text('Save a data dump first'), findsOneWidget);
    expect(find.text('Sync details'), findsNothing);
    expect(find.byIcon(TdIcons.moon), findsOneWidget);
    expect(find.byIcon(TdIcons.heartPulse), findsOneWidget);
    expect(find.byIcon(TdIcons.footprints), findsOneWidget);
    expect(find.byIcon(TdIcons.waves), findsOneWidget);
    expect(find.byIcon(TdIcons.download), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('starting: disables the CTA and offers Sync details', (
    tester,
  ) async {
    final services = SetupTestServices();
    addTearDown(services.dispose);
    final controller = services.firstSyncController();
    controller.starting.value = true;
    await _pump(tester, controller);

    expect(find.text('Starting sync…'), findsOneWidget);
    expect(find.text('Start syncing'), findsNothing);
    expect(find.byIcon(TdIcons.loader), findsOneWidget);
    expect(find.text('Sync details'), findsOneWidget);
    expect(find.text('Save a data dump first'), findsNothing);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });
}

Future<void> _pump(WidgetTester tester, FirstSyncController controller) async {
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
      home: const FirstSyncView(),
    ),
  );
  await tester.pumpAndSettle();
}
