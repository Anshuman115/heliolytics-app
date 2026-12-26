// ignore_for_file: deprecated_member_use
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/goals.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/goals/controllers/goals_controller.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../goals_screen_test_support.dart';
import '../goals_test_support.dart';

Future<GoalsScreen> _pump(WidgetTester tester, GoalsScreen screen) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(home: themed(TdMode.light, TdDayState.on, screen.view())),
  );
  await tester.pumpAndSettle();
  return screen;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  setUpAll(
    () => registerFallbackValue(
      const GoalTargets(
        steps: 1000,
        sleepMin: 300,
        activeHours: 1,
        workoutsPerWeek: 1,
        activeKcal: 100,
      ),
    ),
  );
  setUpAll(() => registerFallbackValue(<GoalKind, int>{}));
  tearDown(resetGetx);

  testWidgets('a read that never answers draws the title and the buttons', (
    tester,
  ) async {
    final screen = await _pump(tester, GoalsScreen(pending: true));

    expect(screen.controller.pageState, GoalsPageState.loading);
    expect(find.text('Goals'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
    expect(find.text('Steps'), findsNothing);
  });

  testWidgets('no stored goals draw the suggestion of every row', (
    tester,
  ) async {
    await _pump(
      tester,
      GoalsScreen(
        value: noGoals(
          suggested: const GoalSuggestions(
            steps: 10000,
            sleepMin: 465,
            activeHours: 10,
            workoutsPerWeek: 3,
            activeKcal: 450,
          ),
        ),
      ),
    );

    expect(find.text('Suggested from your last 30 days'), findsOneWidget);
    expect(find.text('10,000'), findsOneWidget);
    expect(find.text('7h 45m'), findsOneWidget);
    expect(find.text('450'), findsOneWidget);
    expect(find.text('suggested'), findsNWidgets(4));
    expect(find.text('Use'), findsNothing);
    expect(find.text('Use these'), findsOneWidget);
  });

  testWidgets('an unset goal with no suggestion draws the dash', (
    tester,
  ) async {
    await _pump(
      tester,
      GoalsScreen(
        value: noGoals(
          suggested: const GoalSuggestions(
            steps: 3000,
            sleepMin: 375,
            workoutsPerWeek: 2,
          ),
        ),
      ),
    );

    expect(find.text('—'), findsNWidgets(2));
    expect(find.text('3,000'), findsOneWidget);
  });

  testWidgets('stored goals draw their values and offer the calories one', (
    tester,
  ) async {
    await _pump(
      tester,
      GoalsScreen(
        value: goals(
          suggested: const GoalSuggestions(
            steps: 11000,
            sleepMin: 465,
            activeHours: 10,
            workoutsPerWeek: 4,
            activeKcal: 450,
          ),
        ),
      ),
    );

    expect(find.text('11,000'), findsOneWidget);
    expect(find.text('7h 45m'), findsOneWidget);
    expect(find.text('400'), findsOneWidget);
    expect(find.text('suggested 450'), findsOneWidget);
    expect(find.text('Use'), findsOneWidget);
    expect(find.text('Save'), findsOneWidget);
  });

  testWidgets('the plus button opens the row editor', (tester) async {
    final screen = await _pump(tester, GoalsScreen());

    await tester.tap(find.byIcon(TdIcons.plus).first);
    await tester.pumpAndSettle();

    expect(screen.controller.pageState, GoalsPageState.editing);
    expect(screen.controller.editing.value, GoalKind.steps);
    expect(find.text('Steps a day'), findsOneWidget);
    expect(find.text('step 500'), findsOneWidget);
    expect(find.text('11,500'), findsOneWidget);
    expect(find.text('1,000'), findsOneWidget);
    expect(find.text('50,000'), findsOneWidget);

    await tester.tap(find.byIcon(TdIcons.plus).first);
    await tester.pumpAndSettle();

    expect(screen.controller.value(GoalKind.steps), 12000);
  });

  testWidgets('a typed value over the range reports the limit', (tester) async {
    final screen = GoalsScreen.captured();
    screen.controller.openEditor(GoalKind.steps);
    screen.controller.setValue(GoalKind.steps, 60000);
    await _pump(tester, screen);

    expect(screen.controller.pageState, GoalsPageState.outOfRange);
    expect(find.text('Max 50,000 steps a day'), findsOneWidget);
    expect(find.text('60,000'), findsOneWidget);
    expect(screen.controller.canSave, isFalse);
  });

  testWidgets('the save reports Goals saved and the sheet closes', (
    tester,
  ) async {
    final screen = await _pump(tester, GoalsScreen());
    screen.controller.openEditor(GoalKind.steps);
    screen.controller.setValue(GoalKind.steps, 12500);
    when(() => screen.service.update(any())).thenAnswer(
      (_) async => const GoalTargets(
        steps: 12500,
        sleepMin: 465,
        activeHours: 10,
        workoutsPerWeek: 4,
        activeKcal: 400,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(screen.controller.pageState, GoalsPageState.saved);
    expect(find.text('Goals saved'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);
    verify(() => screen.service.update(any())).called(1);
  });

  testWidgets('a failed save keeps the sheet and offers Retry', (tester) async {
    final screen = await _pump(tester, GoalsScreen());
    screen.controller.openEditor(GoalKind.steps);
    screen.controller.setValue(GoalKind.steps, 12500);
    when(() => screen.service.update(any())).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/goals'),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(screen.controller.pageState, GoalsPageState.saveFailed);
    expect(find.text('Goals not saved'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
  });

  testWidgets(
    'the saved copy shows the banner and disables Save and the steppers',
    (tester) async {
      final screen = await _pump(tester, GoalsScreen(savedCopy: true));

      expect(screen.controller.pageState, GoalsPageState.offline);
      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Showing saved copy'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('Goals'), findsOneWidget);
      expect(find.text('11,000'), findsOneWidget);
      expect(find.text('Cancel'), findsOneWidget);
      final save = tester.widget<TdButton>(
        find.widgetWithText(TdButton, 'Save'),
      );
      expect(save.dimmed, isTrue);

      await tester.tap(find.byIcon(TdIcons.plus).first);
      await tester.pumpAndSettle();

      expect(screen.controller.draft, isEmpty);
      expect(screen.controller.editing.value, isNull);
      expect(find.text('11,000'), findsOneWidget);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      verifyNever(() => screen.service.update(any()));

      screen.connectivity.markNetworkReply();
      await tester.tap(find.text('Retry'));
      await tester.pumpAndSettle();

      expect(screen.controller.pageState, GoalsPageState.set);
      expect(find.text("You're offline"), findsNothing);
      await tester.tap(find.byIcon(TdIcons.plus).first);
      await tester.pumpAndSettle();
      expect(screen.controller.draft[GoalKind.steps], 11500);
    },
  );

  testWidgets('a failed read draws only the title, the card and Try again', (
    tester,
  ) async {
    final screen = await _pump(tester, GoalsScreen(fails: true));

    expect(screen.controller.pageState, GoalsPageState.failed);
    expect(find.text('Goals'), findsOneWidget);
    expect(find.text('GOALS'), findsOneWidget);
    expect(find.text('Not loaded'), findsOneWidget);
    expect(find.text('Goals didn\u2019t load.'), findsOneWidget);
    expect(find.text('Try again'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('Steps'), findsNothing);

    when(() => screen.service.fetch()).thenAnswer((_) async => goals());
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(screen.controller.pageState, GoalsPageState.set);
    expect(find.text('Not loaded'), findsNothing);
    expect(find.text('Steps'), findsOneWidget);
  });

  testWidgets('tapping the big value opens the typed field', (tester) async {
    final screen = await _pump(tester, GoalsScreen());
    screen.controller.openEditor(GoalKind.steps);
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);

    // The open row draws its value large.
    await tester.tap(find.text('11,000'));
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('Cancel waits while the save runs', (tester) async {
    final screen = await _pump(tester, GoalsScreen());
    screen.controller.openEditor(GoalKind.steps);
    screen.controller.setValue(GoalKind.steps, 12500);
    final write = Completer<GoalTargets>();
    when(() => screen.service.update(any())).thenAnswer((_) => write.future);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();

    final cancel = tester.widget<TdButton>(
      find.widgetWithText(TdButton, 'Cancel'),
    );
    expect(cancel.onPressed, isNull);
    write.completeError(StateError('down'));
    await tester.pumpAndSettle();
  });

  testWidgets('a screen reader hears each value with its goal', (tester) async {
    final handle = tester.ensureSemantics();
    final screen = await _pump(tester, GoalsScreen());
    expect(find.bySemanticsLabel('Steps 11,000'), findsOneWidget);

    screen.controller.openEditor(GoalKind.steps);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Steps a day 11,000'), findsOneWidget);
    handle.dispose();
  });
}
