// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/goals/views/badges_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../badges_view_test_support.dart';

Future<BadgeScreen> _pump(WidgetTester tester, BadgeScreen screen) async {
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

  testWidgets('the hero, the legend and the three groups draw their counts', (
    tester,
  ) async {
    await _pump(tester, BadgeScreen.captured());

    expect(find.text('All badges'), findsOneWidget);
    expect(find.text('9'), findsOneWidget);
    expect(find.text('of 24 earned'), findsOneWidget);
    expect(find.text('Earned'), findsOneWidget);
    expect(find.text('Close'), findsOneWidget);
    expect(find.text('Locked'), findsOneWidget);
    expect(find.text('FIRSTS'), findsOneWidget);
    expect(find.text('6 of 12'), findsOneWidget);
    expect(find.text('MILESTONES'), findsOneWidget);
    expect(find.text('2 of 8'), findsOneWidget);
    expect(find.text('STREAKS'), findsOneWidget);
    expect(find.text('1 of 4'), findsOneWidget);
    expect(find.text('10×'), findsOneWidget);
    expect(find.text('100×'), findsOneWidget);
    expect(find.text('4w'), findsOneWidget);
    expect(find.text('Done'), findsNothing);
  });

  testWidgets('an earned badge opens its sheet and Done closes it', (
    tester,
  ) async {
    await _pump(tester, BadgeScreen.captured(open: 'flag'));

    expect(find.text('First 5 km run'), findsOneWidget);
    expect(
      DefaultTextStyle.of(
        tester.element(find.text('First 5 km run')),
      ).style.decoration,
      anyOf(isNull, TextDecoration.none),
    );
    expect(find.text('Run 5 km in one go'), findsOneWidget);
    expect(find.text('Measured by phone GPS'), findsOneWidget);
    expect(find.text('Earned 12 Nov'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('First 5 km run'), findsNothing);
    expect(find.text('of 24 earned'), findsOneWidget);
  });

  testWidgets('a badge with no served measurement draws no line', (
    tester,
  ) async {
    await _pump(tester, BadgeScreen.captured(open: 'activity'));

    expect(find.text('First workout'), findsOneWidget);
    expect(find.text('Measured by phone GPS'), findsNothing);
  });

  testWidgets('a badge that is not earned shows its dots and its count', (
    tester,
  ) async {
    await _pump(
      tester,
      BadgeScreen.captured(
        value: openPencilCatalog(workouts100Have: 64),
        open: 'workouts100',
      ),
    );

    expect(find.text('100 workouts'), findsOneWidget);
    expect(find.text('Workouts of 10 min or more'), findsOneWidget);
    expect(find.text('64 of 100 · not earned yet'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
  });

  testWidgets('a badge earned since the last visit draws the toast', (
    tester,
  ) async {
    final catalog = openPencilCatalog(routeEarned: true);
    final route = catalog.badges.firstWhere((badge) => badge.id == 'route');
    await _pump(
      tester,
      BadgeScreen.captured(
        value: catalog,
        lastSeen: DateTime.utc(2026, 11, 12, 7, 10),
        justEarned: [route],
        toast: route,
      ),
    );

    expect(find.text('one more dot'), findsOneWidget);
    expect(find.text('New badge · First 10 km run'), findsOneWidget);

    await tester.tap(find.text('New badge · First 10 km run'));
    await tester.pumpAndSettle();

    expect(find.text('New badge · First 10 km run'), findsNothing);
    expect(find.text('one more dot'), findsOneWidget);
  });

  testWidgets('the loading page draws the skeletons and its note', (
    tester,
  ) async {
    await _pump(tester, BadgeScreen(pending: true));

    expect(find.text('FIRSTS'), findsOneWidget);
    expect(find.text('MILESTONES'), findsOneWidget);
    expect(find.text('STREAKS'), findsOneWidget);
    expect(find.text('counting dots'), findsOneWidget);
    expect(find.text('of 24 earned'), findsNothing);
  });

  testWidgets('the failed page draws its card and Retry reads again', (
    tester,
  ) async {
    final screen = await _pump(tester, BadgeScreen(fails: true));

    expect(find.text("Badges didn't load"), findsOneWidget);
    expect(find.text("The API didn't answer. Try again."), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('nothing is lost'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    verify(() => screen.rewardsService.fetchBadges()).called(2);
  });

  test('a badge icon key maps to its icon and an unknown key to award', () {
    expect(badgeIcon('footprints'), TdIcons.footprints);
    expect(badgeIcon('mountain'), TdIcons.mountain);
    expect(badgeIcon('sparkle-dragon'), TdIcons.award);
    expect(badgeIcon(null), TdIcons.award);
  });
}
