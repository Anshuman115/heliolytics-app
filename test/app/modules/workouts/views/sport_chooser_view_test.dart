// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_chooser_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../support/sport_chooser_fixture.dart';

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
  SportChooserFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const SportChooserView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_loadAppFonts);
  tearDown(resetGetx);

  testWidgets('default shows the usual sports, recents and families', (
    tester,
  ) async {
    await _pump(tester, SportChooserFixture.usual());

    expect(find.text('Start a workout'), findsOneWidget);
    expect(find.text('Strap ready'), findsOneWidget);
    expect(find.text('YOUR USUAL'), findsOneWidget);
    expect(find.text('Run'), findsNWidgets(2));
    expect(find.text('Mon \u00b7 6.9 km in 42:18'), findsOneWidget);
    expect(find.text('Thu \u00b7 4 sets'), findsOneWidget);
    expect(find.text('Sun \u00b7 45 min'), findsOneWidget);
    expect(find.text('RECENT'), findsOneWidget);
    expect(find.text('Tue intervals'), findsOneWidget);
    expect(find.text('ALL SPORTS'), findsOneWidget);
    expect(find.text('Distance'), findsOneWidget);
    expect(find.text('Indoor cardio'), findsOneWidget);
    expect(find.text('Strength and intervals'), findsOneWidget);
    expect(find.text('Mind and body'), findsOneWidget);
    expect(find.text('Games'), findsOneWidget);
    expect(find.text('Other'), findsOneWidget);
    expect(find.text('Start run'), findsOneWidget);
  });

  testWidgets('tapping a usual sport updates the button', (tester) async {
    await _pump(tester, SportChooserFixture.usual());

    await tester.tap(find.text('Thu \u00b7 4 sets'));
    await tester.pump();

    expect(find.text('Start strength'), findsOneWidget);
  });

  testWidgets('typing cl shows the four matches', (tester) async {
    await _pump(tester, SportChooserFixture.usual());

    await tester.enterText(find.byType(TextField), 'cl');
    await tester.pump();

    expect(find.text('RESULTS'), findsOneWidget);
    expect(find.text('4 sports'), findsOneWidget);
    expect(find.text('Outdoor cycling'), findsOneWidget);
    expect(find.text('Indoor cycling'), findsOneWidget);
    expect(find.text('Climbing'), findsOneWidget);
    expect(find.text('Rock climbing'), findsOneWidget);
    expect(find.text('YOUR USUAL'), findsNothing);
    expect(find.text('Choose outdoor cycling'), findsOneWidget);
  });

  testWidgets('zzz shows the no results card', (tester) async {
    await _pump(tester, SportChooserFixture.usual());

    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();

    expect(find.text('No sport called \u201czzz\u201d'), findsOneWidget);
    expect(find.text('Time and heart rate still count'), findsOneWidget);
    expect(find.text('RESULTS'), findsNothing);
    expect(find.text('ALL SPORTS'), findsOneWidget);
    expect(find.text('Start as Workout'), findsOneWidget);
  });

  testWidgets('a new user is asked to pick a sport', (tester) async {
    await _pump(tester, SportChooserFixture.newUser());

    expect(find.text('FIRST WORKOUT'), findsOneWidget);
    expect(find.text('Pick a sport'), findsOneWidget);
    expect(find.text('your usual lands here'), findsOneWidget);
    expect(find.text('YOUR USUAL'), findsNothing);
    expect(find.text('RECENT'), findsNothing);
    expect(find.text('Just start'), findsOneWidget);
  });

  testWidgets('a new user keeps the families and the search field', (
    tester,
  ) async {
    await _pump(tester, SportChooserFixture.newUser());

    expect(find.text('Search all sports'), findsOneWidget);
    expect(find.text('ALL SPORTS'), findsOneWidget);
    expect(find.byIcon(TdIcons.trophy), findsOneWidget);
    expect(find.text('Walk'), findsOneWidget);
    expect(find.text('Strength'), findsOneWidget);
  });

  testWidgets('an open Distance family lists its ten sports', (tester) async {
    await _pump(tester, SportChooserFixture.expanded(SportFamily.distance));

    expect(find.text('Distance'), findsOneWidget);
    expect(find.text('Route, distance and pace'), findsOneWidget);
    expect(find.text("Route needs your phone's GPS"), findsOneWidget);
    expect(find.text('Run'), findsOneWidget);
    expect(find.text('Trail run'), findsOneWidget);
    expect(find.text('Walk'), findsOneWidget);
    expect(find.text('Hike'), findsOneWidget);
    expect(find.text('Mountain hike'), findsOneWidget);
    expect(find.text('Outdoor cycling'), findsOneWidget);
    expect(find.text('Swim'), findsOneWidget);
    expect(find.text('Skiing'), findsOneWidget);
    expect(find.text('Rucking'), findsOneWidget);
    expect(find.text('Dog walking'), findsOneWidget);
    expect(find.text('Search all sports'), findsNothing);
    expect(find.text('Indoor cardio'), findsOneWidget);
    expect(find.text('Start run'), findsOneWidget);
  });

  testWidgets('an open Indoor cardio family starts the treadmill', (
    tester,
  ) async {
    await _pump(tester, SportChooserFixture.expanded(SportFamily.indoorCardio));

    expect(find.text('Indoor cardio'), findsOneWidget);
    expect(find.text('Time, heart rate and calories'), findsOneWidget);
    expect(find.text('Time and heart rate still count'), findsOneWidget);
    expect(find.text('Treadmill'), findsOneWidget);
    expect(find.text('Dance'), findsOneWidget);
    expect(find.text('Start treadmill'), findsOneWidget);
  });

  testWidgets('an open Strength family lists its eight sports', (tester) async {
    await _pump(
      tester,
      SportChooserFixture.expanded(SportFamily.strengthIntervals),
    );

    expect(find.text('Strength and intervals'), findsOneWidget);
    expect(find.text('Sets, reps and rounds'), findsOneWidget);
    expect(find.text('Battle rope'), findsOneWidget);
    expect(find.text('Free training'), findsOneWidget);
    expect(tester.getSize(find.text('Free training')).height, lessThan(20));
    expect(find.text('Start strength'), findsOneWidget);
  });

  testWidgets('an open Mind and body family lists its four sports', (
    tester,
  ) async {
    await _pump(tester, SportChooserFixture.expanded(SportFamily.mindBody));

    expect(find.text('Mind and body'), findsOneWidget);
    expect(find.text('Time and heart rate'), findsOneWidget);
    expect(find.text('Tai chi'), findsOneWidget);
    expect(find.text('Start yoga'), findsOneWidget);
  });

  testWidgets('an open Games family lists its nine sports', (tester) async {
    await _pump(tester, SportChooserFixture.expanded(SportFamily.games));

    expect(find.text('Games'), findsOneWidget);
    expect(find.text('Time, heart rate and effort'), findsOneWidget);
    expect(find.text('Golf'), findsOneWidget);
    expect(find.text('Start football'), findsOneWidget);
  });

  testWidgets('an open Other family lists its two sports', (tester) async {
    await _pump(tester, SportChooserFixture.expanded(SportFamily.other));

    expect(find.text('Other'), findsOneWidget);
    expect(find.text('Time and heart rate'), findsOneWidget);
    expect(find.text('Skating'), findsOneWidget);
    expect(find.text('Start martial arts'), findsOneWidget);
  });

  testWidgets('change mode shows the current sport and switches', (
    tester,
  ) async {
    await _pump(tester, SportChooserFixture.change());

    expect(find.text('Change sport'), findsOneWidget);
    expect(find.text('NOW'), findsOneWidget);
    expect(find.text('Run'), findsOneWidget);
    expect(find.text('5 km goal \u00b7 outdoor'), findsOneWidget);
    expect(find.text('Goal carries over if it fits'), findsOneWidget);
    expect(find.text('RECENT'), findsOneWidget);
    expect(find.text('Trail run'), findsOneWidget);
    expect(find.text('ALL SPORTS'), findsOneWidget);
    expect(find.text('Search all sports'), findsOneWidget);
    expect(find.text('Switch to Trail run'), findsOneWidget);
  });

  testWidgets('loading shows the skeleton and still starts', (tester) async {
    await _pump(tester, SportChooserFixture.loading());

    expect(find.text('YOUR USUAL'), findsOneWidget);
    expect(find.text('loading'), findsOneWidget);
    expect(find.text('RECENT'), findsOneWidget);
    expect(find.text('ALL SPORTS'), findsOneWidget);
    expect(find.text('Search all sports'), findsOneWidget);
    expect(find.text('Just start'), findsOneWidget);
    expect(find.text('Run'), findsNothing);
  });

  testWidgets('a failed load shows the strip and just starts', (tester) async {
    await _pump(tester, SportChooserFixture.failed());

    expect(find.text("Your usual didn't load"), findsOneWidget);
    expect(find.text('All sports still work'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('YOUR USUAL'), findsOneWidget);
    expect(find.text('RECENT'), findsNothing);
    expect(find.text('ALL SPORTS'), findsOneWidget);
    expect(find.text('Just start'), findsOneWidget);
  });

  testWidgets('offline shows the saved usual card without recents', (
    tester,
  ) async {
    await _pump(tester, SportChooserFixture.offline());

    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Usual saved on this phone'), findsOneWidget);
    expect(find.text('Retry'), findsNothing);
    expect(find.text('YOUR USUAL'), findsOneWidget);
    expect(find.text('opens on last settings'), findsOneWidget);
    expect(find.text('Run'), findsOneWidget);
    expect(find.text('RECENT'), findsNothing);
    expect(find.text('ALL SPORTS'), findsOneWidget);
    expect(find.text('Start run'), findsOneWidget);
  });
}
