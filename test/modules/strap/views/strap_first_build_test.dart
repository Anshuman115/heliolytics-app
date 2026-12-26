// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/services/strap/health_config/strap_health_config.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/modules/strap/views/strap_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../strap_test_support.dart';

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets(
    'the first settings read starts after the build, so the card leaves its '
    'skeleton',
    (tester) async {
      final fixture = StrapFixture(
        initialLastSyncAt: strapNow.subtract(const Duration(minutes: 1)),
        healthState: healthPhase(StrapHealthConfigPhase.idle),
      );
      // The real service writes its state first thing, as this does.
      final writeFailures = <Object>[];
      when(() => fixture.health.load()).thenAnswer((_) async {
        try {
          fixture.healthRx.value = healthPhase(StrapHealthConfigPhase.loading);
        } catch (error) {
          writeFailures.add(error);
          rethrow;
        }
        await Future<void>.delayed(Duration.zero);
        fixture.healthRx.value = healthReady(reported: 85, choice: 85);
      });
      // The page makes its controller the first time the view asks for it,
      // inside the build, as the route binding does.
      Get.lazyPut<StrapController>(
        () => StrapController(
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
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 852);
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: themed(TdMode.dark, TdDayState.on, const StrapView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(writeFailures, isEmpty);
      verify(() => fixture.health.load()).called(1);
      expect(find.text('Strap agrees \u00b7 85%'), findsOneWidget);
    },
  );
}
