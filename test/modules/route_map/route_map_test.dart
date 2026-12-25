// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/activity_route.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/modules/route_map/controllers/route_map_controller.dart';
import 'package:heliolytics/modules/route_map/views/route_map_canvas.dart';
import 'package:heliolytics/modules/route_map/views/route_map_copy.dart';
import 'package:heliolytics/modules/route_map/views/route_map_view.dart';

import '../../core/support/component_harness.dart';
import '../../support/getx_test_helpers.dart';

class _MockActivities extends Mock implements ActivitiesService {}

final _route = ActivityRoute(
  points: [
    for (var i = 0; i < 40; i++)
      RoutePoint(
        ts: DateTime.utc(2026, 11, 30, 1, 40, i),
        lat: 12 + i * 0.0005,
        lng: 77,
        segment: 0,
        zone: 3,
      ),
  ],
  splits: const [
    RouteSplit(km: 1, sec: 440, hr: 151),
    RouteSplit(km: 2, sec: 425),
  ],
);

final _detail = ActivityDetail.fromJson({
  'id': 'a',
  'dayKey': '2026-11-30',
  'kind': 'workout',
  'sportType': 1,
  'sportName': 'Outdoor Run',
  'durationSec': 1800,
  'hasDetail': true,
  'zones': <Object>[],
  'startedAt': '2026-11-30T01:40:00.000Z',
  'endedAt': '2026-11-30T02:10:00.000Z',
  'distanceM': 2100,
});

_MockActivities _activities({ActivityRoute? route}) {
  final activities = _MockActivities();
  when(() => activities.fetchRoute(any())).thenAnswer((_) async => route);
  when(() => activities.fetchDetail(any())).thenAnswer((_) async => _detail);
  when(
    () => activities.fetchRouteGpx(any()),
  ).thenAnswer((_) async => '<gpx/>');
  return activities;
}

void main() {
  late Directory directory;
  final shared = <ShareParams>[];

  setUpAll(loadOpenPencilFonts);
  setUp(() {
    directory = Directory.systemTemp.createTempSync('heliolytics-route-');
    shared.clear();
  });
  tearDown(() {
    directory.deleteSync(recursive: true);
    resetGetx();
  });

  RouteMapController controller(ActivitiesService activities) =>
      RouteMapController(
        id: 'a',
        activities: activities,
        share: (params) async {
          shared.add(params);
          return ShareResult.unavailable;
        },
        temporaryDirectory: () async => directory,
      );

  test('loading, then the route, a split, the sheet and back', () async {
    final page = controller(_activities(route: _route));
    expect(page.state, RouteMapState.loading);

    await page.load();
    expect(page.state, RouteMapState.zones);

    page.toggleKm(1);
    expect(page.state, RouteMapState.splitHighlighted);
    page.toggleKm(1);
    expect(page.state, RouteMapState.zones);

    await page.openExport();
    expect(page.state, RouteMapState.gpxSheet);
    expect(page.gpxFile.value!.file.readAsStringSync(), '<gpx/>');
    expect(page.fileName, endsWith('30 Nov.gpx'));

    await page.share();
    expect(shared, hasLength(1));
    expect(page.state, RouteMapState.zones);
  });

  test('a workout without a route has no GPS', () async {
    final page = controller(_activities());
    await page.load();

    expect(page.state, RouteMapState.noGps);
  });

  test('a failed read can be tried again', () async {
    final activities = _activities(route: _route);
    when(() => activities.fetchRoute(any())).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/route'),
    );
    final page = controller(activities);
    await page.load();
    expect(page.state, RouteMapState.failed);

    when(() => activities.fetchRoute(any())).thenAnswer((_) async => _route);
    await page.load();
    expect(page.state, RouteMapState.zones);
  });

  test('a GPX that cannot be made closes the sheet and says so', () async {
    final activities = _activities(route: _route);
    when(() => activities.fetchRouteGpx(any())).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/route.gpx'),
    );
    final page = controller(activities);
    await page.load();

    await page.openExport();

    expect(page.state, RouteMapState.exportFailed);
    expect(shared, isEmpty);
  });

  testWidgets('a short route without zones has no legend and a tall map', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    final short = ActivityRoute(
      points: [
        for (var i = 0; i < 2; i++)
          RoutePoint(
            ts: DateTime.utc(2026, 11, 30, 1, 40, i),
            lat: 12 + i * 0.0005,
            lng: 77,
            segment: 0,
          ),
      ],
      splits: const [],
    );
    Get.put(controller(_activities(route: short)));
    await tester.pumpWidget(
      MaterialApp(
        home: themeWithoutMaterial(
          TdMode.light,
          TdDayState.on,
          const RouteMapView(tiles: false),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Z1'), findsNothing);
    expect(tester.getSize(find.byType(RouteMapCanvas)).height, greaterThan(600));
    expect(tester.takeException(), isNull);
  });

  for (final mode in TdMode.values) {
    testWidgets('every state fits 360 dp at 2x text in ${mode.name}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      final activities = _activities(route: _route);
      final page = controller(activities);
      Get.put(page);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: themeWithoutMaterial(
            mode,
            TdDayState.on,
            const RouteMapView(tiles: false),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      page.toggleKm(1);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      page.sheetOpen.value = true;
      await tester.pumpAndSettle();
      expect(find.text(RouteMapCopy.share), findsOneWidget);
      expect(tester.takeException(), isNull);

      page.sheetOpen.value = false;
      page.exportFailed.value = true;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      page.exportFailed.value = false;
      page.route.value = null;
      await tester.pumpAndSettle();
      expect(find.text(RouteMapCopy.back), findsOneWidget);
      expect(tester.takeException(), isNull);

      when(() => activities.fetchRoute(any())).thenThrow(
        const ApiException(type: ApiFailureType.serverError, path: '/route'),
      );
      await page.load();
      await tester.pumpAndSettle();
      expect(find.text(RouteMapCopy.retry), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
