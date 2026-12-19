// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart' hide Response;
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/models/signed_request.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/app/modules/hr_zones/bindings/hr_zones_binding.dart';
import 'package:heliolytics/app/modules/hr_zones/controllers/hr_zones_controller.dart';
import 'package:heliolytics/app/modules/hr_zones/views/hr_zones_view.dart';
import 'package:heliolytics/app/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../../../../support/memory_settings.dart';
import '../support/ready_fixture.dart';

/// Answers the PUT /api/hr-zones write with the contracted GET shape.
class _SavedZonesApi extends ApiService {
  _SavedZonesApi() : super(ApiConfig.demo()) {
    demo = true;
  }

  @override
  Future<Response<dynamic>> send(SignedRequest request) async => Response(
    requestOptions: RequestOptions(path: request.uri.path),
    statusCode: 200,
    data: jsonEncode({
      'maxHrBpm': 185,
      'source': 'manual',
      'zoneStartsPct': [50, 60, 70, 80, 90],
      'profileRevision': 12,
      'modelVersion': 'v1',
      'resolvedAt': '2026-12-11T06:00:00Z',
    }),
  );
}

const Sport _cycling = Sport(
  id: 'outdoor_cycling',
  name: 'Cycling',
  family: SportFamily.distance,
  gps: true,
);

void main() {
  setUpAll(() async {
    registerReadyFallbacks();
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  testWidgets(
    'Edit opens heart zones and Ready shows the saved maximum on return',
    (tester) async {
      final profile = MockReadyProfile();
      when(() => profile.fetchProfile()).thenAnswer((_) async => readyProfile());
      final zones = HrZonesService(
        api: _SavedZonesApi(),
        profile: profile,
        settings: testSettings,
        now: readyNow,
      );
      final harness = ReadyHarness(
        storedSetup: WorkoutSetup.defaultsFor(_cycling).copyWith(
          goal: DistanceGoal.zone,
          zoneLow: 2,
          zoneHigh: 3,
          outdoor: true,
          askToEnd: true,
        ),
        activities: [
          readyWorkout(
            sportId: 'outdoor_cycling',
            startedAt: DateTime.utc(2026, 12, 5, 3, 20),
            durationSec: 3920,
            distanceM: 24100,
            avgHr: 132,
          ),
        ],
        hrZones: zones,
      );
      final controller = harness.controller(
        sport: _cycling,
        now: DateTime.utc(2026, 12, 11, 12, 40),
      );
      Get.put<HrZonesService>(zones);
      Get.put<ReadyController>(controller);

      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        GetMaterialApp(
          theme: tdTheme(TdMode.light, TdDayState.on),
          initialRoute: '/ready',
          getPages: [
            GetPage<void>(name: '/ready', page: () => const ReadyView()),
            GetPage<void>(
              name: Routes.hrZones,
              page: () => const HrZonesView(),
              binding: HrZonesBinding(),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(controller.state, ReadyPageState.heartRateZoneGoal);
      expect(find.text('Keep 115 to 152 bpm'), findsOneWidget);
      expect(find.text('Edit'), findsOneWidget);

      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();

      expect(find.byType(HrZonesView), findsOneWidget);
      expect(find.byType(ReadyView), findsNothing);

      final zonesController = Get.find<HrZonesController>();
      zonesController.openMaxSheet();
      zonesController.maxDraft.value = 185;
      final saved = await zonesController.saveMaxDraft();
      expect(saved, isTrue);
      expect(zones.current.value?.maxHr, 185);
      await tester.pumpAndSettle();

      Get.back<void>();
      await tester.pumpAndSettle();

      expect(find.byType(ReadyView), findsOneWidget);
      expect(controller.state, ReadyPageState.heartRateZoneGoal);
      expect(zones.current.value?.maxHr, 185);
      expect(controller.zoneRange(2)?.low, 111);
      expect(controller.zoneRange(3)?.high, 147);
      expect(find.text('Keep 111 to 147 bpm'), findsOneWidget);
    },
  );
}
