import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/modules/goals/controllers/goals_controller.dart';

import '../goals_test_support.dart';

void main() {
  late MockGoalsService service;

  setUpAll(() {
    registerFallbackValue(
      const GoalTargets(
        steps: 1000,
        sleepMin: 300,
        activeHours: 1,
        workoutsPerWeek: 1,
        activeKcal: 100,
      ),
    );
  });

  setUp(() {
    service = MockGoalsService();
  });

  GoalsController newController() => GoalsController(goals: service);

  Future<GoalsController> loaded(Goals goals) async {
    when(() => service.fetch()).thenAnswer((_) async => goals);
    final controller = newController();
    await controller.load();
    return controller;
  }

  test('starts in loading', () {
    expect(newController().pageState, GoalsPageState.loading);
  });

  test('stored goals read as set', () async {
    final controller = await loaded(goals());

    expect(controller.status.value, LoadStatus.ready);
    expect(controller.pageState, GoalsPageState.set);
    expect(controller.value(GoalKind.steps), 11000);
    expect(controller.value(GoalKind.activeKcal), 400);
    expect(controller.suggestion(GoalKind.activeKcal), 450);
    expect(controller.canUseSuggestion(GoalKind.activeKcal), isTrue);
    expect(controller.canUseSuggestion(GoalKind.sleepMin), isFalse);
  });

  test('no stored goals read as none set', () async {
    final controller = await loaded(noGoals());

    expect(controller.pageState, GoalsPageState.noneSet);
    expect(controller.anySet, isFalse);
    expect(controller.value(GoalKind.steps), isNull);
    expect(controller.suggestion(GoalKind.steps), 10000);
    expect(controller.canUseSuggestions, isTrue);
    expect(controller.canSave, isFalse);
  });

  test('a missing API configuration maps to failed', () async {
    when(() => service.fetch()).thenThrow(
      const ApiException(
        type: ApiFailureType.notConfigured,
        path: '/api/goals',
      ),
    );
    final controller = newController();

    await controller.load();

    expect(controller.status.value, LoadStatus.notConfigured);
    expect(controller.pageState, GoalsPageState.failed);
  });

  test('a server error maps to failed', () async {
    when(() => service.fetch()).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/goals'),
    );
    final controller = newController();

    await controller.load();

    expect(controller.pageState, GoalsPageState.failed);
  });

  test('opening a slider is editing and closing returns to set', () async {
    final controller = await loaded(goals());

    controller.openEditor(GoalKind.steps);

    expect(controller.pageState, GoalsPageState.editing);
    expect(controller.editing.value, GoalKind.steps);

    expect(controller.closeEditor(), isTrue);
    expect(controller.pageState, GoalsPageState.set);
  });

  test('a typed value above the range is out of range', () async {
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);

    controller.setValue(GoalKind.steps, 60000);

    expect(controller.pageState, GoalsPageState.outOfRange);
    expect(controller.outOfRange.value, GoalKind.steps);
    expect(controller.outOfRangeOverMax, isTrue);
    expect(controller.value(GoalKind.steps), 60000);
    expect(controller.canSave, isFalse);
  });

  test('a typed value below the range is out of range', () async {
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);

    controller.setValue(GoalKind.steps, 500);

    expect(controller.pageState, GoalsPageState.outOfRange);
    expect(controller.outOfRangeOverMax, isFalse);
    expect(controller.canSave, isFalse);
  });

  test('typing a value inside the range clears the report', () async {
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);
    controller.setValue(GoalKind.steps, 60000);

    controller.setValue(GoalKind.steps, 12500);

    expect(controller.outOfRange.value, isNull);
    expect(controller.pageState, GoalsPageState.editing);
    expect(controller.canSave, isTrue);
  });

  test('a row out of range stays open when closed', () async {
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);
    controller.setValue(GoalKind.steps, 60000);

    expect(controller.closeEditor(), isFalse);

    expect(controller.editing.value, GoalKind.steps);
    expect(controller.pageState, GoalsPageState.outOfRange);
  });

  test('a step moves by the limit and stops at both ends', () async {
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);

    controller.step(GoalKind.steps, 1);
    expect(controller.value(GoalKind.steps), 11500);

    controller.step(GoalKind.steps, -1);
    controller.step(GoalKind.steps, -1);
    expect(controller.value(GoalKind.steps), 10500);

    controller.setValue(GoalKind.steps, 50000);
    controller.step(GoalKind.steps, 1);
    expect(controller.value(GoalKind.steps), 50000);

    controller.setValue(GoalKind.steps, 1000);
    controller.step(GoalKind.steps, -1);
    expect(controller.value(GoalKind.steps), 1000);
  });

  test('using a suggestion fills only that goal', () async {
    final controller = await loaded(goals());

    controller.useSuggestion(GoalKind.activeKcal);

    expect(controller.value(GoalKind.activeKcal), 450);
    expect(controller.canUseSuggestion(GoalKind.activeKcal), isFalse);
    expect(controller.value(GoalKind.steps), 11000);
    verifyNever(() => service.save(any()));
  });

  test('use these fills every row from its suggestion and saves', () async {
    when(() => service.save(any())).thenAnswer((_) async {});
    final controller = await loaded(noGoals());

    final saved = await controller.useThese();

    expect(saved, isTrue);
    final sent = verify(() => service.save(captureAny())).captured.single;
    expect((sent as GoalTargets).steps, 10000);
    expect(sent.sleepMin, 465);
    expect(sent.activeHours, 10);
    expect(sent.workoutsPerWeek, 4);
    expect(sent.activeKcal, 450);
    expect(controller.pageState, GoalsPageState.saved);
    expect(controller.value(GoalKind.steps), 10000);
  });

  test('use these without every suggestion only fills the draft', () async {
    final controller = await loaded(
      noGoals(suggested: const GoalSuggestions(steps: 10000, sleepMin: 465)),
    );

    final saved = await controller.useThese();

    expect(saved, isFalse);
    verifyNever(() => service.save(any()));
    expect(controller.value(GoalKind.steps), 10000);
    expect(controller.value(GoalKind.activeHours), isNull);
    expect(controller.canSave, isFalse);
  });

  test('saving shows saving and then saved', () async {
    final pending = Completer<void>();
    when(() => service.save(any())).thenAnswer((_) => pending.future);
    final controller = await loaded(goals());

    final result = controller.save();

    expect(controller.pageState, GoalsPageState.saving);

    pending.complete();

    expect(await result, isTrue);
    expect(controller.pageState, GoalsPageState.saved);
    expect(controller.saving.value, isFalse);
  });

  test('save sends the draft and clears it', () async {
    when(() => service.save(any())).thenAnswer((_) async {});
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);
    controller.setValue(GoalKind.steps, 12500);

    expect(await controller.save(), isTrue);

    final sent = verify(() => service.save(captureAny())).captured.single;
    expect((sent as GoalTargets).steps, 12500);
    expect(controller.draft, isEmpty);
    expect(controller.value(GoalKind.steps), 12500);
    expect(controller.editing.value, isNull);
  });

  test('a failed save keeps the draft and the server message', () async {
    when(() => service.save(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.clientError,
        path: '/api/goals',
        statusCode: 422,
        message: 'Max 50,000 steps a day',
      ),
    );
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);
    controller.setValue(GoalKind.steps, 12500);

    expect(await controller.save(), isFalse);

    expect(controller.pageState, GoalsPageState.saveFailed);
    expect(controller.value(GoalKind.steps), 12500);
    expect(controller.saveError.value?.message, 'Max 50,000 steps a day');
  });

  test('retry after a failure sends the same draft again', () async {
    when(() => service.save(any())).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/goals'),
    );
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);
    controller.setValue(GoalKind.steps, 12500);
    await controller.save();
    when(() => service.save(any())).thenAnswer((_) async {});

    expect(await controller.retrySave(), isTrue);

    expect(controller.pageState, GoalsPageState.saved);
    expect(controller.saveFailed.value, isFalse);
    expect(controller.value(GoalKind.steps), 12500);
  });

  test('an edit clears the saved report', () async {
    when(() => service.save(any())).thenAnswer((_) async {});
    final controller = await loaded(goals());
    await controller.save();
    expect(controller.pageState, GoalsPageState.saved);

    controller.openEditor(GoalKind.sleepMin);

    expect(controller.pageState, GoalsPageState.editing);
  });

  test('an out of range draft never reaches the service', () async {
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);
    controller.setValue(GoalKind.steps, 60000);

    expect(await controller.save(), isFalse);
    verifyNever(() => service.save(any()));
  });
}
