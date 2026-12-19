// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/edit_workout_request.dart';
import 'package:heliolytics/app/modules/activity/views/activity_view.dart';
import 'package:heliolytics/app/modules/workouts/views/workout_summary_copy.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import 'activity_view_test_support.dart';

Future<Widget> _pump(
  WidgetTester tester,
  ActivityViewFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  tester.view.physicalSize = const Size(360, 760);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  fixture.put();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Center(
        child: SizedBox.fromSize(
          size: const Size(360, 760),
          child: themed(mode, TdDayState.on, const ActivityView()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return const ActivityView();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('a strap workout shows its time to recover and heart-rate drop', (
    tester,
  ) async {
    await _pump(tester, ActivityViewFixture()..strapRecovery());

    expect(find.text('TIME TO RECOVER'), findsOneWidget);
    expect(find.text('29'), findsOneWidget);
    expect(find.text(WorkoutSummaryCopy.heartRateDrop), findsOneWidget);
    expect(find.text(WorkoutSummaryCopy.dropValue(37)), findsOneWidget);
  });

  testWidgets('null recovery and drop values hide both cards', (tester) async {
    await _pump(
      tester,
      ActivityViewFixture()
        ..strapRecovery(recoveryHours: null, hrDropBpm: null),
    );

    expect(find.text('TIME TO RECOVER'), findsNothing);
    expect(find.text(WorkoutSummaryCopy.heartRateDrop), findsNothing);
  });

  testWidgets('a recorded run shows the hero, chart, zones and key stats', (
    tester,
  ) async {
    await _pump(tester, ActivityViewFixture()..daily());

    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('Workout \u00b7 7:10\u20137:52'), findsOneWidget);
    expect(find.text('AVG HR'), findsOneWidget);
    expect(find.text('148'), findsOneWidget);
    expect(find.text('bpm'), findsWidgets);
    expect(find.text('DURATION'), findsOneWidget);
    expect(find.text('42:18'), findsOneWidget);
    expect(find.text('HEART RATE'), findsOneWidget);
    expect(find.text('MIN 98'), findsOneWidget);
    expect(find.text('AVG 148'), findsOneWidget);
    expect(find.text('MAX 176'), findsOneWidget);
    expect(find.text('ZONES'), findsOneWidget);
    expect(find.text('BPM'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Z0'), findsOneWidget);
    expect(find.text('Z5'), findsOneWidget);
    expect(find.text('2%'), findsOneWidget);
    expect(find.text('38%'), findsOneWidget);
    expect(find.text('<93'), findsOneWidget);
    expect(find.text('168+'), findsOneWidget);
    expect(find.text('1m'), findsOneWidget);
    expect(find.text('16m'), findsOneWidget);
    expect(find.text('MAX HR'), findsOneWidget);
    expect(find.text('MIN HR'), findsOneWidget);
    expect(find.text('KCAL'), findsOneWidget);
    expect(find.text('STEPS'), findsOneWidget);
    expect(find.text('412'), findsOneWidget);
    expect(find.text('6,120'), findsOneWidget);
    expect(find.text('negative split'), findsOneWidget);
    expect(find.byIcon(TdIcons.pencil), findsOneWidget);
    expect(find.byType(ActivityView), findsOneWidget);
  });

  testWidgets('an auto session says so above its span', (tester) async {
    await _pump(tester, ActivityViewFixture()..autoWalking());

    expect(find.text('Walking'), findsOneWidget);
    expect(find.text('Auto session \u00b7 18:05\u201318:40'), findsOneWidget);
    expect(find.text('104'), findsOneWidget);
    expect(find.text('35:12'), findsOneWidget);
    expect(find.text('the long way home'), findsOneWidget);
  });

  testWidgets('a phone elliptical is titled by its catalog sport', (
    tester,
  ) async {
    await _pump(tester, ActivityViewFixture()..phoneElliptical());

    expect(find.text('Elliptical'), findsOneWidget);
    expect(find.text('Workout \u00b7 7:10\u20137:52'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsNothing);
  });

  testWidgets('a yoga session keeps its own numbers', (tester) async {
    await _pump(tester, ActivityViewFixture()..yoga());

    expect(find.text('Yoga'), findsOneWidget);
    expect(find.text('Workout \u00b7 19:30\u201320:15'), findsOneWidget);
    expect(find.text('88'), findsOneWidget);
    expect(find.text('45:00'), findsOneWidget);
    expect(find.text('MIN 64'), findsOneWidget);
    expect(find.text('0%'), findsWidgets);
    expect(find.text('breathe, hold, fold'), findsOneWidget);
  });

  testWidgets('a manual entry says Manual and names no trace', (tester) async {
    await _pump(tester, ActivityViewFixture()..manualSummary());

    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('Manual \u00b7 7:10\u20137:52'), findsOneWidget);
    expect(find.text('No trace for a manual entry.'), findsOneWidget);
    expect(find.text('The strap logged a session, not a trace.'), findsNothing);
    expect(find.byIcon(TdIcons.pencil), findsNothing);
  });

  testWidgets('a phone workout without readings says so', (tester) async {
    await _pump(tester, ActivityViewFixture()..phoneNoHeartRate());

    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('Phone \u00b7 7:10\u20137:52'), findsOneWidget);
    expect(find.text('No readings for this workout.'), findsOneWidget);
    expect(find.text('The strap skipped this one.'), findsNothing);
    expect(find.text('no pulse, no zones'), findsOneWidget);
    expect(find.byIcon(TdIcons.pencil), findsOneWidget);
  });

  testWidgets('a workout without heart rate shows the placeholder and card', (
    tester,
  ) async {
    await _pump(tester, ActivityViewFixture()..noHr());

    expect(find.text('AVG HR'), findsOneWidget);
    expect(find.text('42:18'), findsOneWidget);
    expect(find.text('HEART RATE'), findsOneWidget);
    expect(find.text('NO SAMPLES'), findsOneWidget);
    expect(find.text('No heart-rate readings'), findsOneWidget);
    expect(find.text('The strap skipped this one.'), findsOneWidget);
    expect(find.text('MAX HR'), findsOneWidget);
    expect(find.text('\u2014'), findsNWidgets(2));
    expect(find.text('412'), findsOneWidget);
    expect(find.text('no pulse, no zones'), findsOneWidget);
    expect(find.text('ZONES'), findsNothing);
    expect(find.byIcon(TdIcons.pencil), findsOneWidget);
  });

  testWidgets('heart rate without zone dwell shows the zones empty block', (
    tester,
  ) async {
    await _pump(tester, ActivityViewFixture()..noZones());

    expect(find.text('HEART RATE'), findsOneWidget);
    expect(find.text('148'), findsOneWidget);
    expect(find.text('ZONES'), findsOneWidget);
    expect(find.text('No zone data'), findsOneWidget);
    expect(find.text('Heart rate came without dwell.'), findsOneWidget);
    expect(find.text('zones missed this one'), findsOneWidget);
    expect(find.text('MAX HR'), findsOneWidget);
  });

  testWidgets('a workout without key stats shows the empty key stats card', (
    tester,
  ) async {
    await _pump(tester, ActivityViewFixture()..noKeyStats());

    expect(find.text('ZONES'), findsOneWidget);
    expect(find.text('KEY STATS'), findsOneWidget);
    expect(find.text('NONE RECORDED'), findsOneWidget);
    expect(find.text('MAX HR'), findsNothing);
    expect(find.text('no extras saved'), findsOneWidget);
    expect(find.byIcon(TdIcons.pencil), findsOneWidget);
  });

  testWidgets('a summary without a trace lists its rows and no pencil', (
    tester,
  ) async {
    await _pump(tester, ActivityViewFixture()..noDetail());

    expect(find.text('No workout detail'), findsOneWidget);
    expect(find.text('Only the session summary was saved.'), findsOneWidget);
    expect(find.text('STARTED'), findsOneWidget);
    expect(find.text('07:10'), findsOneWidget);
    expect(find.text('ENDED'), findsOneWidget);
    expect(find.text('07:52'), findsOneWidget);
    expect(find.text('DURATION'), findsOneWidget);
    expect(find.text('42:18'), findsOneWidget);
    expect(find.text('AVG HR'), findsOneWidget);
    expect(find.text('148 bpm'), findsOneWidget);
    expect(find.text('Detail missing'), findsOneWidget);
    expect(
      find.text('The strap logged a session, not a trace.'),
      findsOneWidget,
    );
    expect(find.text('summary only'), findsOneWidget);
    expect(find.byIcon(TdIcons.pencil), findsNothing);
  });

  testWidgets('a day without an activity says the page is unavailable', (
    tester,
  ) async {
    await _pump(tester, ActivityViewFixture()..unavailable());

    expect(find.text('Unavailable'), findsOneWidget);
    expect(find.text('Activity data unavailable'), findsOneWidget);
    expect(find.text("This activity isn't in the cache."), findsOneWidget);
    expect(find.text('Back to day'), findsOneWidget);
    expect(find.text('nothing to open'), findsOneWidget);
    expect(find.byIcon(TdIcons.pencil), findsNothing);
  });

  testWidgets('a failed request offers a retry', (tester) async {
    await _pump(tester, ActivityViewFixture()..error());

    expect(find.text("Activity didn't load"), findsOneWidget);
    expect(find.text("The API didn't answer. Try again."), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('nothing to show yet'), findsOneWidget);
    expect(find.text('Unavailable'), findsNothing);
  });

  testWidgets('a loading page draws the skeletons only', (tester) async {
    await _pump(tester, ActivityViewFixture()..loading());

    expect(find.text('Activity'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsNothing);
    expect(find.text('AVG HR'), findsNothing);
    expect(find.text('ZONES'), findsNothing);
    expect(find.byIcon(TdIcons.share2), findsOneWidget);
  });

  testWidgets('the pencil opens trim with the original recorded span', (
    tester,
  ) async {
    final fixture = ActivityViewFixture()..daily();
    final controller = fixture.put();
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          GetPage<void>(
            name: Routes.editWorkout,
            page: () => const Text('trim'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await controller.load();

    controller.openEdit();
    await tester.pumpAndSettle();

    final request = Get.arguments as EditWorkoutRequest;
    expect(Get.currentRoute, Routes.editWorkout);
    expect(request.start, activityStart);
    expect(request.end, activityEnd);
    expect(
      request.recordedStart,
      activityStart.subtract(const Duration(minutes: 5)),
    );
    expect(request.recordedEnd, activityEnd.add(const Duration(minutes: 3)));
  });

  testWidgets('the dark theme keeps the same parts', (tester) async {
    await _pump(tester, ActivityViewFixture()..daily(), mode: TdMode.dark);

    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('148'), findsOneWidget);
    expect(find.text('6,120'), findsOneWidget);
  });
}
