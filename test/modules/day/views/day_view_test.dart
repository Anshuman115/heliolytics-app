// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/modules/day/views/day_activities_card.dart';
import 'package:heliolytics/modules/day/views/day_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import 'day_view_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  DayViewFixture fixture, {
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
          child: themeWithoutMaterial(mode, TdDayState.on, const DayView()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pumpRouted(WidgetTester tester, DayViewFixture fixture) async {
  tester.view.physicalSize = const Size(360, 760);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  fixture.put();
  await tester.pumpWidget(
    GetMaterialApp(
      debugShowCheckedModeBanner: false,
      home: Center(
        child: SizedBox.fromSize(
          size: const Size(360, 760),
          child: themeWithoutMaterial(
            TdMode.light,
            TdDayState.on,
            const DayView(),
          ),
        ),
      ),
      getPages: [
        GetPage<void>(
          name: Routes.healthSteps,
          page: () => Text('steps ${Get.parameters[Routes.dayKeyParam]}'),
        ),
        GetPage<void>(name: Routes.goals, page: () => const Text('goals stub')),
        GetPage<void>(
          name: Routes.healthHeartPoints,
          page: () => const Text('heart points stub'),
        ),
        GetPage<void>(
          name: Routes.healthActiveMinutes,
          page: () => const Text('active minutes stub'),
        ),
        GetPage<void>(
          name: Routes.healthDistance,
          page: () => const Text('distance stub'),
        ),
        GetPage<void>(
          name: Routes.allWorkouts,
          page: () => const Text('all workouts stub'),
        ),
        GetPage<void>(
          name: Routes.editWorkout,
          page: () {
            final request = Get.arguments as EditWorkoutRequest;
            return Text(
              'edit ${request.suggestion?.id} ${request.dayKey} '
              '${request.samples.length}',
            );
          },
        ),
        GetPage<void>(
          name: Routes.activityDayPattern,
          page: () => Text(
            'activity ${Get.parameters[Routes.dayKeyParam]} '
            '${(Get.arguments as ActivityMetric).title}',
          ),
        ),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('a served suggestion puts Review on its own auto row', (
    tester,
  ) async {
    await _pump(tester, DayViewFixture()..workoutSuggestion());

    expect(find.text('Review'), findsOneWidget);
    expect(find.text('Auto \u00b7 18:05'), findsOneWidget);
    expect(find.text('Walking'), findsOneWidget);
  });

  testWidgets('a day without a suggestion shows no Review', (tester) async {
    await _pump(tester, DayViewFixture()..loaded());

    expect(find.text('Review'), findsNothing);
  });

  testWidgets('Review opens the suggested editor, not the activity', (
    tester,
  ) async {
    await _pumpRouted(tester, DayViewFixture()..workoutSuggestion());

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('edit $walkAutoId $dayToday'),
      findsOneWidget,
    );
  });

  testWidgets('loaded shows the hero, signals, activities and weekly load', (
    tester,
  ) async {
    await _pump(tester, DayViewFixture()..loaded());

    expect(find.text('Mon 30 Nov'), findsOneWidget);
    expect(find.text('Start'), findsOneWidget);
    expect(find.text('84%'), findsOneWidget);
    expect(find.text('TRAINING LOAD'), findsOneWidget);
    expect(find.text('Recover'), findsNothing);
    expect(find.text('12.4'), findsOneWidget);
    expect(find.text('STEADY'), findsOneWidget);
    expect(find.text('30-DAY AVG'), findsOneWidget);
    expect(find.text('8.9'), findsOneWidget);
    expect(find.text('30 days'), findsOneWidget);
    expect(find.text('today'), findsOneWidget);
    expect(find.text('ZONES 1–3'), findsOneWidget);
    expect(find.text('1h 24m'), findsOneWidget);
    expect(find.text('18m'), findsOneWidget);
    expect(find.text('STEPS'), findsOneWidget);
    expect(find.text('11,240'), findsOneWidget);
    expect(find.text('KCAL'), findsOneWidget);
    expect(find.text('2,480'), findsOneWidget);
    expect(find.text('TODAY\'S ACTIVITIES'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Outdoor Running'), findsOneWidget);
    expect(find.text('Workout · 7:10'), findsOneWidget);
    expect(find.text('42:18'), findsOneWidget);
    expect(find.text('Walking'), findsOneWidget);
    expect(find.text('Auto · 18:05'), findsOneWidget);
    expect(find.text('35:12'), findsOneWidget);
    expect(find.text('WEEKLY LOAD'), findsOneWidget);
    expect(find.text('W'), findsNWidgets(2));
    expect(find.text('M'), findsNWidgets(2));
    expect(find.text('6M'), findsOneWidget);
    expect(find.text('a steady push'), findsOneWidget);
  });

  testWidgets('the load chip reads BIG DAY above 1.5 times the average', (
    tester,
  ) async {
    await _pump(tester, DayViewFixture()..bigDay());

    expect(find.text('30.0'), findsOneWidget);
    expect(find.text('10.0'), findsOneWidget);
    expect(find.text('BIG DAY'), findsOneWidget);
    expect(find.text('STEADY'), findsNothing);
  });

  testWidgets('loaded draws in dark', (tester) async {
    await _pump(tester, DayViewFixture()..loaded(), mode: TdMode.dark);

    expect(find.text('Mon 30 Nov'), findsOneWidget);
    expect(find.text('12.4'), findsOneWidget);
  });

  testWidgets('past day shows the saved caption and past activities', (
    tester,
  ) async {
    await _pump(tester, DayViewFixture()..pastDay());

    expect(find.text('Sat 28 Nov'), findsOneWidget);
    expect(find.text('saved'), findsOneWidget);
    expect(find.text('28 Nov'), findsOneWidget);
    expect(find.text('today'), findsNothing);
    expect(find.text('ACTIVITIES'), findsOneWidget);
    expect(find.text('16.2'), findsOneWidget);
    expect(find.text('11.4'), findsOneWidget);
    expect(find.text('1h 06m'), findsOneWidget);
    expect(find.text('32m'), findsOneWidget);
    expect(find.text('9,480'), findsOneWidget);
    expect(find.text('2,310'), findsOneWidget);
    expect(find.text('Workout · 9:20'), findsOneWidget);
    expect(find.text('51:40'), findsOneWidget);
    expect(find.text('Auto · 17:40'), findsOneWidget);
    expect(find.text('28:05'), findsOneWidget);
    expect(find.text('a hard saturday'), findsOneWidget);
  });

  testWidgets('no activities shows the empty block and the dash count', (
    tester,
  ) async {
    await _pump(tester, DayViewFixture()..noActivities());

    expect(find.text('No activities recorded'), findsOneWidget);
    expect(find.text('Workouts and auto sessions land here.'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('1h 24m'), findsOneWidget);
    expect(find.text('rest is data too'), findsOneWidget);
  });

  testWidgets('heart-rate missing outlines the zone tiles and shows the note', (
    tester,
  ) async {
    await _pump(tester, DayViewFixture()..hrMissing());

    expect(find.text('Heart-rate detail missing · zones 0:00'), findsOneWidget);
    expect(find.text('0:00'), findsNWidgets(2));
    expect(find.text('Outdoor Running'), findsOneWidget);
  });

  testWidgets('no trend shows the weekly message', (tester) async {
    await _pump(tester, DayViewFixture()..noTrend());

    expect(find.text('No trend data yet.'), findsOneWidget);
    expect(find.text('Load builds over the week.'), findsOneWidget);
    expect(find.text('12.4'), findsOneWidget);
    expect(find.text('STEADY'), findsOneWidget);
    expect(find.text('trend warming up'), findsOneWidget);
  });

  testWidgets('needs profile shows the prompt instead of the load', (
    tester,
  ) async {
    await _pump(tester, DayViewFixture()..needsProfile());

    expect(find.text('PROFILE NEEDED'), findsOneWidget);
    expect(find.text('Open profile'), findsOneWidget);
    expect(find.text('Add birth date and sex.'), findsOneWidget);
    expect(find.text('30-DAY AVG'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('load waits on you'), findsOneWidget);
  });

  testWidgets('loading shows the sync caption and skeletons', (tester) async {
    await _pump(tester, DayViewFixture()..loading());

    expect(find.text('syncing'), findsOneWidget);
    expect(find.text('TRAINING LOAD'), findsOneWidget);
    expect(find.text('Recover'), findsNothing);
    expect(find.text('12.4'), findsNothing);
  });

  testWidgets('error shows the retry card', (tester) async {
    await _pump(tester, DayViewFixture()..error());

    expect(find.text('offline'), findsOneWidget);
    expect(find.text('This day didn\'t load'), findsOneWidget);
    expect(find.text('The API didn\'t answer. Try again.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('the day is offline'), findsOneWidget);
  });

  testWidgets('tapping the TRAINING LOAD info icon opens the strain sheet', (
    tester,
  ) async {
    await _pump(tester, DayViewFixture()..loaded());

    expect(find.text('Effort, not distance.'), findsNothing);

    await tester.tap(find.byIcon(TdIcons.info));
    await tester.pumpAndSettle();

    expect(find.text('STRAIN'), findsOneWidget);
    expect(find.text('Effort, not distance.'), findsOneWidget);
  });

  testWidgets('Start opens the workout Ready page', (tester) async {
    tester.view.physicalSize = const Size(360, 760);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    (DayViewFixture()..loaded()).put();
    await tester.pumpWidget(
      GetMaterialApp(
        debugShowCheckedModeBanner: false,
        home: Center(
          child: SizedBox.fromSize(
            size: const Size(360, 760),
            child: themeWithoutMaterial(
              TdMode.light,
              TdDayState.on,
              const DayView(),
            ),
          ),
        ),
        getPages: [
          GetPage<void>(
            name: Routes.workoutReady,
            page: () => const Text('Ready stub'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Start'));
    await tester.pumpAndSettle();

    expect(find.text('Ready stub'), findsOneWidget);
  });

  testWidgets('Steps opens the steps page for the day on screen', (
    tester,
  ) async {
    await _pumpRouted(tester, DayViewFixture()..pastDay());

    await tester.tap(find.text('Steps'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, startsWith(Routes.healthSteps));
    expect(find.text('steps $dayPast'), findsOneWidget);
  });

  testWidgets('Goals opens the goals page', (tester) async {
    await _pumpRouted(tester, DayViewFixture()..loaded());

    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.goals);
    expect(find.text('goals stub'), findsOneWidget);
  });

  testWidgets('an activity row opens its activity page', (tester) async {
    await _pumpRouted(tester, DayViewFixture()..loaded());

    await tester.tap(find.text('Outdoor Running'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.activityDay(dayToday));
    expect(find.text('activity $dayToday Outdoor Running'), findsOneWidget);
  });

  testWidgets('the count leaves room for All', (tester) async {
    await _pump(tester, DayViewFixture()..loaded());

    final card = find.byType(DayActivitiesCard);
    final count = tester.getRect(
      find.descendant(of: card, matching: find.text('2')),
    );
    final all = tester.getRect(
      find.descendant(of: card, matching: find.text('All')),
    );
    expect(count.right, lessThan(all.left));
  });

  testWidgets('All opens All workouts', (tester) async {
    await _pumpRouted(tester, DayViewFixture()..loaded());

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.allWorkouts);
    expect(find.text('all workouts stub'), findsOneWidget);
  });

  testWidgets('M and 6M redraw the load card from their own range', (
    tester,
  ) async {
    await _pump(tester, DayViewFixture()..loaded());

    await tester.tap(find.text('M').first);
    await tester.pumpAndSettle();

    expect(find.text('30-DAY LOAD'), findsOneWidget);
    expect(find.text('WEEKLY LOAD'), findsNothing);
    expect(find.text('1 Nov'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);

    await tester.tap(find.text('6M'));
    await tester.pumpAndSettle();

    expect(find.text('6-MONTH LOAD'), findsOneWidget);
    expect(find.text('4 Jun'), findsOneWidget);
    expect(find.text('30 Nov'), findsOneWidget);

    await tester.tap(find.text('W').first);
    await tester.pumpAndSettle();

    expect(find.text('WEEKLY LOAD'), findsOneWidget);
    expect(find.text('4 Jun'), findsNothing);
  });

  testWidgets('a failed M range says so and keeps the pills working', (
    tester,
  ) async {
    final fixture = DayViewFixture()
      ..loaded()
      ..failRange();
    await _pump(tester, fixture);

    await tester.tap(find.text('M').first);
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load this range."), findsOneWidget);
    expect(find.text('Tap it again to retry.'), findsOneWidget);

    await tester.tap(find.text('W').first);
    await tester.pumpAndSettle();

    expect(find.text('WEEKLY LOAD'), findsOneWidget);
    expect(find.text("Couldn't load this range."), findsNothing);
  });

  testWidgets('strain sheet opens over the page and closes', (tester) async {
    await _pump(tester, DayViewFixture()..loaded(strainSheet: true));

    expect(find.text('STRAIN'), findsOneWidget);
    expect(
      DefaultTextStyle.of(tester.element(find.text('STRAIN'))).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text('Effort, not distance.'), findsOneWidget);
    expect(
      find.text('Strain counts heart-rate effort over time.'),
      findsOneWidget,
    );
    expect(
      find.text('Read the zone split with the weekly pattern.'),
      findsOneWidget,
    );
    expect(find.text('Zones + weekly pattern, together.'), findsOneWidget);
    expect(find.text('Got it'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    expect(find.text('Effort, not distance.'), findsNothing);
  });

  testWidgets('each movement tile opens its own page', (tester) async {
    await _pumpRouted(tester, DayViewFixture()..loaded());

    for (final entry in {
      'Heart pts': 'heart points stub',
      'Active min': 'active minutes stub',
      'Distance': 'distance stub',
    }.entries) {
      await tester.ensureVisible(find.text(entry.key));
      await tester.tap(find.text(entry.key));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      Get.back<void>();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('system back closes the strain sheet, not the page', (
    tester,
  ) async {
    await _pump(tester, DayViewFixture()..loaded());
    await tester.tap(find.byIcon(TdIcons.info));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Effort, not distance.'), findsNothing);
    expect(find.byType(DayView), findsOneWidget);
  });
}
