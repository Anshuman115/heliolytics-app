// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/activity_detail.dart';
import 'package:heliolytics/data/models/hr_detail.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_charts.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_states.dart';
import 'package:heliolytics/modules/workouts/views/workout_summary_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/display_prefs.dart';
import '../../../support/getx_test_helpers.dart';
import '../support/workout_summary_fixture.dart';
import 'workout_summary_scenes.dart';

Future<void> _pump(
  WidgetTester tester,
  WorkoutSummaryScene scene, {
  TdMode mode = TdMode.light,
  TdDayState dayState = TdDayState.on,
}) async {
  scene.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themeWithoutMaterial(mode, dayState, const WorkoutSummaryView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('the load bar fills in proportion to the usual load', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 300,
            child: themeWithoutMaterial(
              TdMode.light,
              TdDayState.on,
              const WorkoutLoadTrack(load: 25, usual: 100),
            ),
          ),
        ),
      ),
    );
    final fill = tester.widget<FractionallySizedBox>(
      find.descendant(
        of: find.byType(WorkoutLoadTrack),
        matching: find.byType(FractionallySizedBox),
      ),
    );
    expect(fill.widthFactor, 0.25);
  });

  testWidgets('miles convert the compared pace, not the splits', (tester) async {
    await chooseDisplayPrefs(units: 'imperial');
    await _pump(tester, WorkoutSummaryScene.run());

    expect(find.text('11:21'), findsOneWidget);
    expect(find.text('0:14'), findsOneWidget);
    expect(find.text('7:20'), findsOneWidget);
  });

  testWidgets('a run draws its distance, drop, splits, load and note', (
    tester,
  ) async {
    await _pump(tester, WorkoutSummaryScene.run());

    expect(find.text('Workout'), findsOneWidget);
    expect(find.text('Workout done'), findsNothing);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('Just now \u00b7 7:10\u20137:52'), findsOneWidget);
    expect(find.text('DISTANCE'), findsOneWidget);
    expect(find.text('6.0'), findsOneWidget);
    expect(find.text('42:18'), findsOneWidget);
    expect(find.text('\u221224'), findsOneWidget);
    expect(find.text('SPLITS \u00b7 PER KM'), findsOneWidget);
    expect(find.text('7:20'), findsOneWidget);
    expect(find.text('7:03'), findsOneWidget);
    expect(find.text('9.6'), findsOneWidget);
    expect(find.text('8.9'), findsOneWidget);
    expect(find.text('3.4'), findsOneWidget);
    expect(find.text('18 h'), findsOneWidget);
    expect(find.text('VS FRI 27 NOV'), findsOneWidget);
    expect(find.text('negative split'), findsOneWidget);
    expect(find.text('Done'), findsNothing);
    expect(find.text('Delete workout'), findsOneWidget);
  });

  final dropEnd = workoutSummaryDetail().endedAt;

  for (final (name, drop, synced) in [
    ('a rise', -3, dropEnd.add(const Duration(hours: 1))),
    ('no change', 0, dropEnd.add(const Duration(hours: 1))),
    ('no reading after a sync', null, dropEnd.add(const Duration(hours: 1))),
    ('a strap that never synced', null, null),
  ]) {
    testWidgets('$name leaves out the heart rate drop card', (tester) async {
      await _pump(
        tester,
        WorkoutSummaryScene(
          WorkoutSummaryHarness(
            detail: workoutSummaryDetail(hrDropBpm: drop),
            syncedAt: synced,
          ),
        ),
      );

      expect(find.text('HEART RATE DROP'), findsNothing);
      expect(find.text('Sync your strap to see this'), findsNothing);
    });
  }

  testWidgets('a sync before the end asks for one, then shows the drop', (
    tester,
  ) async {
    final harness = WorkoutSummaryHarness(
      detail: workoutSummaryDetail(hrDropBpm: null),
      syncedAt: dropEnd.add(const Duration(seconds: 59)),
    );
    await _pump(tester, WorkoutSummaryScene(harness));

    expect(find.text('HEART RATE DROP'), findsOneWidget);
    expect(find.text('Sync your strap to see this'), findsOneWidget);
    expect(find.byType(WorkoutDropChart), findsNothing);

    harness.detail = workoutSummaryDetail();
    harness.syncedAt.value = dropEnd.add(const Duration(minutes: 5));
    await tester.pumpAndSettle();

    expect(find.text('Sync your strap to see this'), findsNothing);
    expect(find.text('\u221224'), findsOneWidget);
    expect(find.byType(WorkoutDropChart), findsOneWidget);
  });

  testWidgets('a line that does not load leaves the drop number', (
    tester,
  ) async {
    await _pump(
      tester,
      WorkoutSummaryScene(WorkoutSummaryHarness(dropFail: true)),
    );

    expect(find.text('\u221224'), findsOneWidget);
    expect(find.byType(WorkoutDropChart), findsNothing);
    expect(find.text('1 min after'), findsNothing);
  });

  test('the drop line follows the readings, with the end in the middle', () {
    final end = DateTime.utc(2026, 12, 6, 2);
    final painter = WorkoutDropPainter(
      trace: [
        HrPoint(sampledAt: end.subtract(const Duration(minutes: 1)), bpm: 150),
        HrPoint(sampledAt: end, bpm: 140),
        HrPoint(sampledAt: end.add(const Duration(minutes: 1)), bpm: 130),
      ],
      end: end,
      reach: const Duration(minutes: 1),
      line: Colors.black,
      mark: Colors.black,
      dot: Colors.black,
    );

    expect(painter.points(const Size(200, 40)), const [
      Offset(0, 5),
      Offset(100, 20),
      Offset(200, 35),
    ]);
  });

  for (final mode in [TdMode.light, TdMode.dark]) {
    testWidgets('the effect scale fills by the value in ${mode.name}', (
      tester,
    ) async {
      await _pump(
        tester,
        WorkoutSummaryScene(
          WorkoutSummaryHarness(
            detail: workoutSummaryDetail(trainingEffect: 2.9),
          ),
        ),
        mode: mode,
      );

      final scale = find.byType(WorkoutEffectScale);
      final fills = find.descendant(
        of: find.descendant(
          of: scale,
          matching: find.byType(FractionallySizedBox),
        ),
        matching: find.byType(ColoredBox),
      );
      final sizes = [
        for (var i = 0; i < 5; i++) tester.getSize(fills.at(i)),
      ];
      final full = sizes.first.width;
      expect(sizes.every((size) => size.height > 0), isTrue);
      expect(
        [for (final size in sizes) size.width / full],
        [1, 1, closeTo(0.9, 0.01), 0, 0],
      );
    });
  }

  testWidgets('an elliptical phone detail draws avg HR and no distance card', (
    tester,
  ) async {
    await _pump(
      tester,
      WorkoutSummaryScene(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(
            sportType: 0,
            sportName: '',
            sportId: 'elliptical',
            distanceM: 0,
            splits: null,
            hrDropBpm: null,
            trainingLoad: null,
            loadUsual: null,
            trainingEffect: null,
            recoveryHours: null,
            compareToLast: null,
          ),
        ),
      ),
    );

    expect(find.text('Elliptical'), findsOneWidget);
    expect(find.text('AVG HR'), findsOneWidget);
    expect(find.text('148'), findsOneWidget);
    expect(find.text('DISTANCE'), findsNothing);
    expect(find.text('0.0'), findsNothing);
    expect(find.text('SPLITS \u00b7 PER KM'), findsNothing);
  });

  testWidgets('a strength workout draws the general layout', (tester) async {
    await _pump(tester, WorkoutSummaryScene.strength());

    expect(find.text('Strength'), findsOneWidget);
    expect(find.text('AVG HR'), findsWidgets);
    expect(find.text('52:04'), findsOneWidget);
    expect(find.text('TIME IN ZONES'), findsOneWidget);
    expect(find.text('VS THU 26 NOV'), findsOneWidget);
    expect(find.text('1,940'), findsOneWidget);
    expect(find.text('felt strong'), findsOneWidget);
    expect(find.text('DISTANCE'), findsNothing);
  });

  testWidgets('a HIIT workout draws the general layout', (tester) async {
    await _pump(tester, WorkoutSummaryScene.hiit());

    expect(find.text('HIIT'), findsOneWidget);
    expect(find.text('AVG HR'), findsOneWidget);
    expect(find.text('24:00'), findsOneWidget);
    expect(find.text('14.8'), findsOneWidget);
    expect(find.text('TIME IN ZONES'), findsOneWidget);
    expect(find.text('hard finish'), findsOneWidget);
    expect(find.text('DISTANCE'), findsNothing);
  });

  testWidgets('a mind session draws the settled heart rate', (
    tester,
  ) async {
    await _pump(tester, WorkoutSummaryScene.mind());

    expect(find.text('Meditation'), findsOneWidget);
    expect(find.text('HEART SETTLED'), findsOneWidget);
    expect(find.text('\u221216'), findsOneWidget);
    expect(find.text('78 \u2192 62 bpm'), findsOneWidget);
    expect(find.textContaining('Min 59'), findsOneWidget);
    expect(find.text('LOWEST'), findsOneWidget);
    expect(find.text('settled well'), findsOneWidget);
  });

  testWidgets('no heart rate draws the banner and the placeholders', (
    tester,
  ) async {
    await _pump(
      tester,
      WorkoutSummaryScene.noHeartRate(),
      dayState: TdDayState.off,
    );

    expect(find.text('No heart rate'), findsOneWidget);
    expect(find.text('Strap off or out of range'), findsOneWidget);
    expect(find.text('Pace only'), findsOneWidget);
    expect(find.text('--'), findsOneWidget);
    expect(find.text('Sync your strap to see this'), findsOneWidget);
    expect(find.text('Not enough heart rate'), findsOneWidget);
    expect(find.text('No zones'), findsOneWidget);
    expect(find.text('~380'), findsOneWidget);
    expect(find.text('est.'), findsOneWidget);
    expect(find.text('--'), findsOneWidget);
    expect(find.text('6,120'), findsOneWidget);
  });

  testWidgets('a manual entry says Manual and never claims the strap', (
    tester,
  ) async {
    await _pump(tester, WorkoutSummaryScene.manualNoHeartRate());

    expect(find.text('Strength'), findsOneWidget);
    expect(find.text('Manual \u00b7 17:30\u201318:22'), findsOneWidget);
    expect(find.text('No readings for this workout'), findsOneWidget);
    expect(find.text('Strap off or out of range'), findsNothing);
    expect(find.text('Pace only'), findsNothing);
    expect(find.text('\u2014'), findsWidgets);
    expect(find.text('Delete workout'), findsOneWidget);
  });

  testWidgets('loading draws the skeleton and no workout', (tester) async {
    await _pump(tester, WorkoutSummaryScene.loading());

    expect(find.byType(WorkoutSummaryLoading), findsOneWidget);
    expect(find.text('Outdoor Running'), findsNothing);
    expect(find.text('Delete workout'), findsNothing);
  });

  testWidgets('failed names the failure and retries the read', (tester) async {
    final scene = WorkoutSummaryScene.failed();
    await _pump(tester, scene);

    expect(find.text("Workout didn't load"), findsOneWidget);
    expect(find.text("The API didn't answer. Try again."), findsOneWidget);
    expect(find.text('nothing to show yet'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    verify(
      () => scene.harness.readActivities.fetchDetail(workoutSummaryId),
    ).called(2);
  });

  testWidgets('offline keeps the saved detail under its banner', (
    tester,
  ) async {
    final scene = WorkoutSummaryScene.offline();
    await _pump(tester, scene, dayState: TdDayState.off);

    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Saved copy shown'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('6.0'), findsOneWidget);
    expect(find.text('negative split'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    verify(
      () => scene.harness.readActivities.fetchDetail(workoutSummaryId),
    ).called(2);
  });

  testWidgets('the load info entry opens and Got it closes the sheet', (
    tester,
  ) async {
    await _pump(tester, WorkoutSummaryScene.run());

    await tester.ensureVisible(find.byIcon(TdIcons.info).last);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(TdIcons.info).last);
    await tester.pumpAndSettle();

    expect(find.text('LOAD AND EFFECT'), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('Effort, then rest.')),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text('Effort, then rest.'), findsOneWidget);
    expect(find.text('Load adds up heart-rate effort.'), findsOneWidget);
    expect(find.text('Effect scores it from 0 to 5.'), findsOneWidget);
    expect(find.text('6.0'), findsNothing);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    expect(find.text('LOAD AND EFFECT'), findsNothing);
    expect(find.text('6.0'), findsOneWidget);
  });

  testWidgets('a compared workout without a day draws VS alone', (tester) async {
    final harness = WorkoutSummaryHarness(
      detail: workoutSummaryDetail(
        compareToLast: const ActivityCompare(id: 'act_prev'),
      ),
    );
    await _pump(tester, WorkoutSummaryScene(harness));

    expect(find.text('VS'), findsOneWidget);
  });

  testWidgets('a missing note draws no handwritten line', (tester) async {
    await _pump(
      tester,
      WorkoutSummaryScene(WorkoutSummaryHarness(detail: openPencilRun())),
    );

    expect(find.text('negative split'), findsNothing);
  });

  testWidgets('dark mode draws the same run', (tester) async {
    await _pump(tester, WorkoutSummaryScene.run(), mode: TdMode.dark);

    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('6.0'), findsOneWidget);
    expect(find.text('negative split'), findsOneWidget);
  });

  for (final mode in [TdMode.light, TdMode.dark]) {
    testWidgets('the not-saved state draws the phone copy in ${mode.name}', (
      tester,
    ) async {
      await _pump(tester, WorkoutSummaryScene.notSaved(), mode: mode);

      expect(find.text('Workout done'), findsOneWidget);
      expect(find.text('Not saved yet'), findsOneWidget);
      expect(
        find.text(
          "This workout is on your phone. It uploads when you're online.",
        ),
        findsOneWidget,
      );
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Run'), findsOneWidget);
      expect(find.text('Phone \u00b7 7:10\u20137:52'), findsOneWidget);
      expect(find.text('DISTANCE'), findsOneWidget);
      expect(find.text('6.0'), findsOneWidget);
      expect(find.text('42:18'), findsOneWidget);
      expect(find.text('SPLITS \u00b7 PER KM'), findsOneWidget);
      expect(find.text('7:20'), findsOneWidget);
      expect(find.text('TIME IN ZONES'), findsOneWidget);
      expect(find.text('16m'), findsOneWidget);
      expect(find.text('KCAL'), findsOneWidget);
      expect(find.text('412'), findsOneWidget);
      expect(find.text('PEAK'), findsOneWidget);
      expect(find.text('176'), findsOneWidget);
      expect(find.text('STEPS'), findsOneWidget);
      expect(find.text('6,120'), findsOneWidget);
      expect(find.text('Done'), findsOneWidget);
      expect(find.text('Discard copy'), findsOneWidget);
      expect(find.text('Delete workout'), findsNothing);
      expect(find.text('HEART RATE DROP'), findsNothing);
      expect(find.text('LOAD'), findsNothing);
      expect(find.text('TRAINING EFFECT'), findsNothing);
      expect(find.text('VS'), findsNothing);
    });
  }

  testWidgets('Retry switches the not-saved summary to the served one', (
    tester,
  ) async {
    final scene = WorkoutSummaryScene.notSaved();
    await _pump(tester, scene);

    expect(find.text('Not saved yet'), findsOneWidget);

    scene.harness.uploadFails = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Not saved yet'), findsNothing);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('HEART RATE DROP'), findsOneWidget);
    verify(
      () => scene.harness.readActivities.fetchDetail(workoutSummaryId),
    ).called(1);
  });

  testWidgets('a failed Retry keeps the not-saved summary', (tester) async {
    final scene = WorkoutSummaryScene.notSaved();
    scene.harness.uploadFails = true;
    await _pump(tester, scene);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(find.text('Not saved yet'), findsOneWidget);
    expect(find.text("Can't reach the server"), findsOneWidget);
    expect(find.text('6.0'), findsOneWidget);
    verifyNever(() => scene.harness.readActivities.fetchDetail(any()));
  });

  testWidgets('Edit zones opens Heart zones and reads again', (tester) async {
    final scene = WorkoutSummaryScene.run()..put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const WorkoutSummaryView(),
        getPages: [
          GetPage<void>(
            name: Routes.hrZones,
            page: () => const Text('zones stub'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byIcon(TdIcons.share2), findsNothing);

    await tester.ensureVisible(find.text('Edit zones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit zones'));
    await tester.pumpAndSettle();

    expect(find.text('zones stub'), findsOneWidget);

    Get.back<void>();
    await tester.pumpAndSettle();
    verify(
      () => scene.harness.readActivities.fetchDetail(workoutSummaryId),
    ).called(2);
  });

  testWidgets('the zones card draws each range and share', (tester) async {
    await _pump(
      tester,
      WorkoutSummaryScene(
        WorkoutSummaryHarness(
          detail: workoutSummaryDetail(
            zones: const [
              ActivityZone(zone: 0, sec: 60),
              ActivityZone(zone: 2, sec: 120),
              ActivityZone(zone: 5, sec: 60),
            ],
          ),
        ),
      ),
    );

    expect(find.text('<93 bpm \u00b7 25%'), findsOneWidget);
    expect(find.text('112\u2013130 bpm \u00b7 50%'), findsOneWidget);
    expect(find.text('168+ bpm \u00b7 25%'), findsOneWidget);
    expect(find.text('93\u2013111 bpm \u00b7 0%'), findsOneWidget);
  });

  testWidgets('the note written for that workout is shown', (tester) async {
    await _pump(
      tester,
      WorkoutSummaryScene(
        WorkoutSummaryHarness(
          notes: const {
            'workouts.summary.$workoutSummaryId': 'legs felt heavy',
            'workouts.summary.act_other': 'another workout',
          },
        ),
      ),
    );

    expect(find.text('legs felt heavy'), findsOneWidget);
    expect(find.text('another workout'), findsNothing);
  });
}
