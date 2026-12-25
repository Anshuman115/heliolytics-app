// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/display_prefs.dart';
import 'package:heliolytics/data/models/personal_best.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/modules/all_workouts/controllers/all_workouts_controller.dart';
import 'package:heliolytics/modules/all_workouts/views/all_workouts_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/memory_settings.dart';
import '../support/all_workouts_fixture.dart';

List<PersonalBest> _six() => PersonalBests.fromJson(
  jsonDecode(File('assets/fixtures/live/bests.json').readAsStringSync())
      as Map<String, dynamic>,
).bests;

Future<void> _pump(
  WidgetTester tester, {
  List<PersonalBest> bests = const [],
  Object? error,
  List<ActivityMetric>? rows,
  TdMode mode = TdMode.light,
  double textScale = 1,
}) async {
  final activities = MockAllWorkoutsActivities();
  when(
    () => activities.fetchRange(
      any(),
      any(),
      sport: any(named: 'sport'),
      sportType: any(named: 'sportType'),
    ),
  ).thenAnswer((_) async => rows ?? [allWorkoutsRow()]);
  when(activities.fetchBests).thenAnswer((_) async {
    if (error != null) throw error;
    return bests;
  });
  Get.put(
    AllWorkoutsController(
      activities: activities,
      connectivity: ConnectivityState(),
      now: allWorkoutsNow,
    ),
  );
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(mode, TdDayState.on),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      initialRoute: '/start',
      getPages: [
        GetPage<void>(name: '/start', page: () => const AllWorkoutsView()),
        GetPage<void>(
          name: Routes.workoutSummaryPattern,
          page: () => Text('summary ${Get.parameters[Routes.idParam]}'),
        ),
        GetPage<void>(
          name: Routes.dayPattern,
          page: () => Text('day ${Get.parameters[Routes.dayKeyParam]}'),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapTile(WidgetTester tester, String name) async {
  await tester.ensureVisible(find.text(name));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    registerFallbackValue('');
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('all six draw with values and days, list in view, $mode', (
      tester,
    ) async {
      await _pump(tester, bests: _six(), mode: mode);

      for (final text in [
        'PERSONAL BESTS',
        'Longest run',
        '10.2 km',
        'Fastest 1 km',
        '4:58',
        'Fastest 5 km',
        '27:10',
        'Fastest 10 km',
        '58:22',
        'Heaviest lift',
        '82.5 kg',
        'Barbell back squat',
        '12 Dec 2025',
        'Most steps',
        '18,420',
        '4 Oct',
      ]) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(tester.getTopLeft(find.text('Outdoor Running')).dy, lessThan(700));
    });
  }

  testWidgets('only the bests sent are drawn', (tester) async {
    await _pump(tester, bests: [_six().last]);

    expect(find.text('Most steps'), findsOneWidget);
    expect(find.text('Longest run'), findsNothing);
    expect(find.text('Heaviest lift'), findsNothing);
  });

  testWidgets('no bests draws no card', (tester) async {
    await _pump(tester);

    expect(find.text('PERSONAL BESTS'), findsNothing);
  });

  testWidgets('a server without the route leaves the list alone', (
    tester,
  ) async {
    await _pump(
      tester,
      error: const ApiException(
        type: ApiFailureType.notFound,
        path: '/api/bests',
      ),
    );

    expect(find.text('PERSONAL BESTS'), findsNothing);
    expect(find.text('Outdoor Running'), findsOneWidget);
  });

  testWidgets('the card stays when the 30 days hold no workout', (
    tester,
  ) async {
    await _pump(tester, bests: _six(), rows: const []);

    expect(find.text('PERSONAL BESTS'), findsOneWidget);
    expect(find.text('No workouts yet'), findsOneWidget);
  });

  testWidgets('a workout best opens its workout', (tester) async {
    await _pump(tester, bests: _six());

    await _tapTile(tester, 'Heaviest lift');

    expect(find.text('summary act_00S'), findsOneWidget);
  });

  testWidgets('every tile is a finger-sized target', (tester) async {
    await _pump(tester, bests: _six());

    for (final name in ['Longest run', 'Fastest 1 km', 'Most steps']) {
      final size = tester.getSize(
        find.ancestor(of: find.text(name), matching: find.byType(TdTap)),
      );
      expect(size.width, greaterThanOrEqualTo(TdTap.minSize));
      expect(size.height, greaterThanOrEqualTo(TdTap.minSize));
    }
  });

  testWidgets('most steps opens its day', (tester) async {
    await _pump(tester, bests: _six());

    await _tapTile(tester, 'Most steps');

    expect(find.text('day 2026-10-04'), findsOneWidget);
  });

  testWidgets('imperial units draw miles and pounds', (tester) async {
    final prefs = Get.put(DisplayPrefsService(testSettings));
    prefs.units.value = UnitSystem.imperial;
    await _pump(tester, bests: _six());

    expect(find.text('6.4 mi'), findsOneWidget);
    expect(find.text('181.9 lb'), findsOneWidget);
  });

  testWidgets('twice the text size does not overflow', (tester) async {
    await _pump(tester, bests: _six(), textScale: 2);

    expect(tester.getBottomLeft(find.text('All')).dy, lessThan(760));
    await _tapTile(tester, 'Most steps');

    expect(tester.takeException(), isNull);
  });
}
