// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/activity_detail.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_states.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../support/workout_summary_fixture.dart';
import 'workout_summary_scenes.dart';

Future<void> _loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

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
        child: themed(mode, dayState, const WorkoutSummaryView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  testWidgets('a run draws its distance, drop, splits, load and note', (
    tester,
  ) async {
    await _pump(tester, WorkoutSummaryScene.run());

    expect(find.text('Workout done'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('Just now \u00b7 7:10\u20137:52'), findsOneWidget);
    expect(find.text('DISTANCE'), findsOneWidget);
    expect(find.text('6.0'), findsOneWidget);
    expect(find.text('42:18'), findsOneWidget);
    expect(find.text('\u221224'), findsOneWidget);
    expect(find.text('Faster drop'), findsOneWidget);
    expect(find.text('SPLITS \u00b7 PER KM'), findsOneWidget);
    expect(find.text('7:20'), findsOneWidget);
    expect(find.text('7:03'), findsOneWidget);
    expect(find.text('9.6'), findsOneWidget);
    expect(find.text('8.9'), findsOneWidget);
    expect(find.text('3.4 \u00b7 Builds'), findsOneWidget);
    expect(find.text('18 h'), findsOneWidget);
    expect(find.text('Steady'), findsOneWidget);
    expect(find.text('About usual'), findsOneWidget);
    expect(find.text('VS FRI 27 NOV'), findsOneWidget);
    expect(find.text('9 s/km slower'), findsOneWidget);
    expect(find.text('negative split'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(find.text('Delete workout'), findsOneWidget);
  });

  testWidgets('strength draws the sets, the skips and the lifted total', (
    tester,
  ) async {
    await _pump(tester, WorkoutSummaryScene.strength());

    expect(find.text('Workout'), findsOneWidget);
    expect(find.text('Strength'), findsOneWidget);
    expect(find.text('3,320'), findsNWidgets(2));
    expect(find.text('8 of 9 done'), findsOneWidget);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('3 \u00d7 8 \u00b7 60 kg'), findsOneWidget);
    expect(find.text('skipped'), findsOneWidget);
    expect(find.text('Hard'), findsOneWidget);
    expect(find.text('9 s faster'), findsOneWidget);
    expect(find.text('LIFTED'), findsNWidgets(2));
    expect(find.text('VS THU 26 NOV'), findsOneWidget);
    expect(find.text('eight sets done'), findsOneWidget);
    expect(find.text('Done'), findsNothing);
  });

  testWidgets('HIIT draws the round bars and the hardest round', (
    tester,
  ) async {
    await _pump(tester, WorkoutSummaryScene.hiit());

    expect(find.text('HIIT'), findsOneWidget);
    expect(find.text('ROUNDS'), findsOneWidget);
    expect(find.text('8'), findsNWidgets(2));
    expect(find.text('40 s work \u00b7 20 s rest'), findsOneWidget);
    expect(find.text('Peak bpm'), findsOneWidget);
    expect(find.text('Round 6 was your hardest.'), findsOneWidget);
    expect(find.text('Avg \u221214 bpm'), findsOneWidget);
    expect(find.text('Very hard'), findsOneWidget);
    expect(find.text('THIS WEEK'), findsOneWidget);
    expect(find.text('3 sessions'), findsOneWidget);
    expect(find.text('round 6 hurt'), findsOneWidget);
  });

  testWidgets('a mind session draws the settled heart rate and its week', (
    tester,
  ) async {
    await _pump(tester, WorkoutSummaryScene.mind());

    expect(find.text('Meditation'), findsOneWidget);
    expect(find.text('HEART SETTLED'), findsOneWidget);
    expect(find.text('\u221216'), findsOneWidget);
    expect(find.text('78 \u2192 62 bpm'), findsOneWidget);
    expect(find.text('Min 59'), findsOneWidget);
    expect(find.text('MINDFUL THIS WEEK'), findsOneWidget);
    expect(find.text('3 of 4'), findsOneWidget);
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
    expect(find.text('No heart rate after the end'), findsOneWidget);
    expect(find.text('Not enough heart rate'), findsOneWidget);
    expect(find.text('No zones'), findsOneWidget);
    expect(find.text('~380'), findsOneWidget);
    expect(find.text('est.'), findsOneWidget);
    expect(find.text('--'), findsOneWidget);
    expect(find.text('6,120'), findsOneWidget);
  });

  testWidgets('the recovery view draws its clock and its hours', (
    tester,
  ) async {
    await _pump(tester, WorkoutSummaryScene.recover());

    expect(find.text('TIME TO RECOVER'), findsOneWidget);
    expect(find.text('36'), findsOneWidget);
    expect(find.text('hours'), findsOneWidget);
    expect(find.text('RECOVERY CLOCK'), findsOneWidget);
    expect(find.text('Hours to go'), findsOneWidget);
    expect(find.text('Take it easy'), findsOneWidget);
    expect(find.text('Hard effort'), findsOneWidget);
    expect(find.text('a long one'), findsOneWidget);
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

    await tester.tap(find.byIcon(TdIcons.info).last);
    await tester.pumpAndSettle();

    expect(find.text('LOAD AND EFFECT'), findsOneWidget);
    expect(find.text('Effort, then rest.'), findsOneWidget);
    expect(find.text('Load adds up heart-rate effort.'), findsOneWidget);
    expect(find.text('Effect scores it from 0 to 5.'), findsOneWidget);
    expect(find.text('6.0'), findsNothing);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    expect(find.text('LOAD AND EFFECT'), findsNothing);
    expect(find.text('6.0'), findsOneWidget);
  });

  testWidgets('a missing effect word draws the number alone', (tester) async {
    final harness = WorkoutSummaryHarness(
      detail: workoutSummaryDetail(
        trainingEffectLabel: null,
        hrDropLabel: null,
        compareToLast: const ActivityCompare(id: 'act_prev'),
      ),
    );
    await _pump(tester, WorkoutSummaryScene(harness));

    expect(find.text('3.4'), findsOneWidget);
    expect(find.text('3.4 \u00b7 Builds'), findsNothing);
    expect(find.text('Faster drop'), findsNothing);
    expect(find.text('8 s/km faster'), findsNothing);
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
}
