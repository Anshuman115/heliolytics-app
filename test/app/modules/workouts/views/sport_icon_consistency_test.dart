// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/utils/sport_display.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/sport.dart';
import 'package:heliolytics/app/data/models/workout_setup.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_header.dart';
import 'package:heliolytics/app/modules/workouts/views/sport_usual_card.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../support/ready_fixture.dart';
import '../support/sport_chooser_fixture.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  addTearDown(resetGetx);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    registerReadyFallbacks();
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  for (final id in ['badminton', 'golf', 'cricket']) {
    final sport = sportById(id)!;
    final expected = sportIconFor(title: sport.name, sportId: sport.id);

    testWidgets('the Usual card draws the shared icon for $id', (tester) async {
      final controller = SportChooserFixture.usualOf(id).put();
      await _pump(tester, SportUsualCard(controller: controller));
      await tester.pumpAndSettle();

      expect(find.byIcon(expected), findsWidgets);
    });

    testWidgets('the Ready header draws the shared icon for $id', (
      tester,
    ) async {
      final controller = ReadyHarness(
        storedSetup: WorkoutSetup.defaultsFor(sport),
      ).controller(sport: sport, now: DateTime.utc(2026, 12, 11, 12));
      Get.put(controller);
      await _pump(tester, Scaffold(body: ReadyHeader(controller: controller)));

      expect(find.byIcon(expected), findsOneWidget);
    });
  }

  test('the per-sport glyphs are the shared mapping on every surface', () {
    expect(
      sportIconFor(title: 'Badminton', sportId: 'badminton'),
      TdIcons.wind,
    );
    expect(sportIconFor(title: 'Golf', sportId: 'golf'), TdIcons.flag);
    expect(sportIconFor(title: 'Cricket', sportId: 'cricket'), TdIcons.target);
    // Activity rows reach the same icon through the strap type.
    expect(
      sportIconFor(title: 'x', sportId: 'badminton', sportType: 0),
      TdIcons.wind,
    );
  });
}
