// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/modules/goals/controllers/goals_and_bests_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../goals_screen_test_support.dart';
import '../goals_test_support.dart';

Future<BestsScreen> _pump(WidgetTester tester, BestsScreen screen) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: themeWithoutMaterial(TdMode.light, TdDayState.on, screen.view()),
    ),
  );
  await tester.pumpAndSettle();
  return screen;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('the week, the streak, the bests and the badge draw their data', (
    tester,
  ) async {
    final screen = await _pump(tester, BestsScreen());

    expect(screen.controller.pageState, GoalsAndBestsPageState.weekAndBests);
    expect(find.text('Goals and bests'), findsOneWidget);
    expect(find.text('THIS WEEK'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('of 4 workouts'), findsOneWidget);
    expect(find.text('1 to go'), findsOneWidget);
    expect(find.text('WEEKS IN A ROW'), findsOneWidget);
    expect(find.text('6 weeks'), findsOneWidget);
    expect(find.text('best 9'), findsOneWidget);
    expect(find.text('PERSONAL BESTS'), findsOneWidget);
    expect(find.text('5 of 6 set'), findsOneWidget);
    expect(find.text('4:58'), findsOneWidget);
    expect(find.text('26:40'), findsOneWidget);
    expect(find.text('FASTEST 10 KM'), findsOneWidget);
    expect(find.text('Not set yet'), findsOneWidget);
    expect(find.text('8.2 km'), findsOneWidget);
    expect(find.text('80 kg'), findsOneWidget);
    expect(find.text('Squat'), findsOneWidget);
    expect(find.text('18,420'), findsOneWidget);
    expect(find.text('2 Dec'), findsOneWidget);
    expect(find.text('Distance needs phone GPS'), findsOneWidget);
    expect(find.text('NEXT BADGE'), findsOneWidget);
    expect(find.text('50 workouts'), findsOneWidget);
    expect(find.text('42 of 50 done'), findsOneWidget);
    expect(find.text('8 to go'), findsOneWidget);
    expect(find.text('BADGES'), findsOneWidget);
    expect(find.text('9 of 24 earned'), findsOneWidget);
    expect(find.text('All badges'), findsOneWidget);
    expect(find.text('Goals'), findsOneWidget);
    expect(find.text('4 a week'), findsOneWidget);
    expect(find.text('Last week'), findsOneWidget);
    expect(find.text('Recap'), findsOneWidget);
    expect(find.text('Celebrations'), findsOneWidget);
    expect(find.text('On'), findsOneWidget);
    expect(find.text('six weeks steady'), findsOneWidget);
  });

  testWidgets('an empty week draws no badge card and the to-go note', (
    tester,
  ) async {
    final screen = await _pump(
      tester,
      BestsScreen(
        value: rewards(
          count: 0,
          goal: 3,
          days: const [],
          current: 0,
          bestStreak: null,
          weeks: const [],
          bests: const [],
          nextBadge: null,
        ),
      ),
    );

    expect(screen.controller.pageState, GoalsAndBestsPageState.empty);
    expect(find.text('None yet'), findsOneWidget);
    expect(find.text('0 of 6 set'), findsOneWidget);
    expect(find.text('3 to go'), findsOneWidget);
    expect(find.text('NEXT BADGE'), findsNothing);
    expect(find.text('BADGES'), findsNothing);
    expect(find.text('everything to go for'), findsOneWidget);
  });

  testWidgets('a failed read draws the error card and retries', (tester) async {
    final screen = await _pump(tester, BestsScreen(fails: true));

    expect(screen.controller.pageState, GoalsAndBestsPageState.failed);
    expect(find.text("Bests didn't load"), findsOneWidget);
    expect(find.text("The API didn't answer. Try again."), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('your bests are safe'), findsOneWidget);

    when(
      () => screen.rewardsService.fetch(),
    ).thenAnswer((_) async => openPencilRewards());
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(screen.controller.pageState, GoalsAndBestsPageState.weekAndBests);
    expect(find.text('THIS WEEK'), findsOneWidget);
  });

  testWidgets('the saved copy draws the offline strip and its retry', (
    tester,
  ) async {
    final screen = await _pump(
      tester,
      BestsScreen(savedCopyAt: DateTime.utc(2026, 11, 29)),
    );

    expect(screen.controller.pageState, GoalsAndBestsPageState.offline);
    expect(find.text('Offline'), findsOneWidget);
    expect(find.text("Showing Sunday's numbers"), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('last known bests'), findsOneWidget);
    expect(find.text('THIS WEEK'), findsOneWidget);
    expect(find.text('NEXT BADGE'), findsNothing);
    expect(find.text('Distance needs phone GPS'), findsNothing);
  });

  testWidgets('the goals row opens the goals sheet', (tester) async {
    final screen = BestsScreen();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/bests',
        getPages: [
          GetPage<void>(
            name: '/bests',
            page: () => themeWithoutMaterial(
              TdMode.light,
              TdDayState.on,
              screen.view(),
            ),
          ),
          GetPage<void>(
            name: Routes.goals,
            page: () => const Text('goals sheet'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Goals'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.goals);
    expect(find.text('goals sheet'), findsOneWidget);
  });

  testWidgets('the info button opens the about sheet and Got it closes it', (
    tester,
  ) async {
    final screen = await _pump(tester, BestsScreen());

    await tester.tap(find.byIcon(TdIcons.info));
    await tester.pumpAndSettle();

    expect(screen.controller.pageState, GoalsAndBestsPageState.aboutSheet);
    expect(find.text('Goals and bests'), findsNWidgets(2));
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('Goals and bests').last),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text('Workouts of 10 min or more'), findsOneWidget);
    expect(find.text('Two a day at most'), findsOneWidget);
    expect(find.text('Distance bests need phone GPS'), findsOneWidget);
    expect(find.text('Badges never expire'), findsOneWidget);
    expect(find.text('six weeks steady'), findsOneWidget);

    await tester.tap(find.text('Got it'));
    await tester.pumpAndSettle();

    expect(screen.controller.pageState, GoalsAndBestsPageState.weekAndBests);
    expect(find.text('Badges never expire'), findsNothing);
  });

  testWidgets('a best tile opens its sheet with the served label', (
    tester,
  ) async {
    final screen = await _pump(
      tester,
      BestsScreen(
        bestKind: BestKind.fastest5k,
        bestValue: bestEntry(
          BestKind.fastest5k,
          1600,
          unit: 's',
          dayKey: '2026-11-12',
          label: 'morning run',
          how: 'Quickest 5 km inside any run',
        ),
      ),
    );

    await tester.tap(find.text('26:40'));
    await tester.pumpAndSettle();

    expect(screen.controller.bestSheetKind.value, BestKind.fastest5k);
    expect(find.text('PERSONAL BEST'), findsOneWidget);
    expect(find.text('Fastest 5 km'), findsOneWidget);
    expect(find.text('12 Nov · morning run'), findsOneWidget);
    expect(find.text('Quickest 5 km inside any run'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('PERSONAL BEST'), findsNothing);
    expect(screen.controller.bestSheetKind.value, isNull);
  });

  testWidgets('a best that is not set opens the not set sheet', (tester) async {
    await _pump(tester, BestsScreen(bestKind: BestKind.fastest10k));

    await tester.tap(find.text('FASTEST 10 KM'));
    await tester.pumpAndSettle();

    expect(find.text('Fastest 10 km'), findsOneWidget);
    expect(find.text('Not set yet'), findsNWidgets(2));
    expect(find.text('Carry your phone on runs'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('the All badges row opens the badges route', (tester) async {
    final screen = BestsScreen();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/bests',
        getPages: [
          GetPage<void>(
            name: '/bests',
            page: () => themeWithoutMaterial(
              TdMode.light,
              TdDayState.on,
              screen.view(),
            ),
          ),
          GetPage<void>(
            name: Routes.goalsBadges,
            page: () => const Text('badges page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('All badges'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All badges'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.goalsBadges);
    expect(find.text('badges page'), findsOneWidget);
  });
}
