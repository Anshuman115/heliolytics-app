import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/modules/goals/controllers/goals_controller.dart';

import '../goals_test_support.dart';

GoalTargets _merged(Map<GoalKind, int> changes) {
  final base = goals();
  return GoalTargets(
    steps: changes[GoalKind.steps] ?? base.steps!,
    sleepMin: changes[GoalKind.sleepMin] ?? base.sleepMin!,
    activeHours: changes[GoalKind.activeHours] ?? base.activeHours!,
    workoutsPerWeek: changes[GoalKind.workoutsPerWeek] ?? base.workoutsPerWeek!,
    activeKcal: changes[GoalKind.activeKcal] ?? base.activeKcal!,
  );
}

void main() {
  late MockGoalsService service;
  late ConnectivityState connectivity;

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
    registerFallbackValue(<GoalKind, int>{});
  });

  setUp(() {
    service = MockGoalsService();
    connectivity = ConnectivityState();
  });

  GoalsController newController() =>
      GoalsController(goals: service, connectivity: connectivity);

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
    expect(controller.unset, isEmpty);
    expect(controller.canSave, isTrue);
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

  test('a typed value off its step is out of range', () async {
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);

    controller.setValue(GoalKind.steps, 10250);

    expect(controller.pageState, GoalsPageState.outOfRange);
    expect(controller.outOfRange.value, GoalKind.steps);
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
    verifyNever(() => service.update(any()));
  });

  test('use these fills every row from its suggestion and saves', () async {
    when(() => service.update(any())).thenAnswer((invocation) async {
      final changes =
          invocation.positionalArguments.first as Map<GoalKind, int>;
      return GoalTargets(
        steps: changes[GoalKind.steps]!,
        sleepMin: changes[GoalKind.sleepMin]!,
        activeHours: changes[GoalKind.activeHours]!,
        workoutsPerWeek: changes[GoalKind.workoutsPerWeek]!,
        activeKcal: changes[GoalKind.activeKcal]!,
      );
    });
    final controller = await loaded(noGoals());

    final saved = await controller.useThese();

    expect(saved, isTrue);
    final changes =
        verify(() => service.update(captureAny())).captured.single
            as Map<GoalKind, int>;
    expect(changes[GoalKind.steps], 10000);
    expect(changes[GoalKind.sleepMin], 465);
    expect(changes[GoalKind.activeHours], 10);
    expect(changes[GoalKind.workoutsPerWeek], 4);
    expect(changes[GoalKind.activeKcal], 450);
    expect(controller.pageState, GoalsPageState.saved);
    expect(controller.value(GoalKind.steps), 10000);
  });

  test('rows with no number keep Save waiting and are named', () async {
    final controller = await loaded(
      noGoals(suggested: const GoalSuggestions(steps: 10000, sleepMin: 465)),
    );

    final saved = await controller.useThese();

    expect(saved, isFalse);
    verifyNever(() => service.update(any()));
    expect(controller.unset, [
      GoalKind.activeHours,
      GoalKind.workoutsPerWeek,
      GoalKind.activeKcal,
    ]);
  });

  test('one changed goal saves with the shown suggestions', () async {
    when(() => service.update(any())).thenAnswer(
      (invocation) async =>
          _merged(invocation.positionalArguments.first as Map<GoalKind, int>),
    );
    final controller = await loaded(
      noGoals(
        suggested: const GoalSuggestions(
          steps: 3000,
          sleepMin: 375,
          activeHours: 8,
          workoutsPerWeek: 2,
          activeKcal: 300,
        ),
      ),
    );
    controller.step(GoalKind.steps, 1);

    expect(await controller.save(), isTrue);

    verify(
      () => service.update({
        GoalKind.steps: 3000 + controller.stepOf(GoalKind.steps),
        GoalKind.sleepMin: 375,
        GoalKind.activeHours: 8,
        GoalKind.workoutsPerWeek: 2,
        GoalKind.activeKcal: 300,
      }),
    ).called(1);
  });

  test('stepping an unset goal moves from its suggestion', () async {
    final controller = await loaded(
      noGoals(suggested: const GoalSuggestions(steps: 3000)),
    );
    final step = controller.stepOf(GoalKind.steps);

    controller.step(GoalKind.steps, 1);

    expect(controller.value(GoalKind.steps), 3000 + step);
  });

  test('saving shows saving and then saved', () async {
    final pending = Completer<GoalTargets>();
    when(() => service.update(any())).thenAnswer((_) => pending.future);
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);
    controller.setValue(GoalKind.steps, 12500);

    final result = controller.save();

    expect(controller.pageState, GoalsPageState.saving);

    pending.complete(_merged({GoalKind.steps: 12500}));

    expect(await result, isTrue);
    expect(controller.pageState, GoalsPageState.saved);
    expect(controller.saving.value, isFalse);
  });

  test('save sends only the kinds the draft changed', () async {
    when(() => service.update(any())).thenAnswer(
      (invocation) async =>
          _merged(invocation.positionalArguments.first as Map<GoalKind, int>),
    );
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);
    controller.setValue(GoalKind.steps, 12500);
    controller.setValue(GoalKind.activeKcal, 500);

    expect(await controller.save(), isTrue);

    final changes =
        verify(() => service.update(captureAny())).captured.single
            as Map<GoalKind, int>;
    expect(changes, {GoalKind.steps: 12500, GoalKind.activeKcal: 500});
    expect(controller.draft, isEmpty);
    expect(controller.value(GoalKind.steps), 12500);
    expect(controller.value(GoalKind.activeKcal), 500);
    expect(controller.editing.value, isNull);
  });

  test('a double tap on Save sends once', () async {
    final gate = Completer<GoalTargets>();
    when(() => service.update(any())).thenAnswer((_) => gate.future);
    final controller = await loaded(goals());
    controller.setValue(GoalKind.steps, 12500);

    final first = controller.save();
    final second = await controller.save();
    gate.complete(_merged({GoalKind.steps: 12500}));

    expect(second, isFalse);
    expect(await first, isTrue);
    verify(() => service.update(any())).called(1);
  });

  test('an offline read maps to failed', () async {
    when(() => service.fetch()).thenThrow(Exception('offline'));
    final controller = newController();

    await controller.load();

    expect(controller.pageState, GoalsPageState.failed);
  });

  test('a slow older read never replaces a newer one', () async {
    final slow = Completer<Goals>();
    var calls = 0;
    when(() => service.fetch()).thenAnswer((_) {
      calls++;
      return calls == 1 ? slow.future : Future.value(goals(steps: 9000));
    });
    final controller = newController();

    final older = controller.load();
    await controller.load();
    slow.complete(goals(steps: 1000));
    await older;

    expect(controller.value(GoalKind.steps), 9000);
  });

  test('a rejected out-of-range save shows the served code', () async {
    when(() => service.update(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.clientError,
        path: '/api/goals',
        statusCode: 422,
        code: 'goal_out_of_range',
      ),
    );
    final controller = await loaded(goals());
    controller.setValue(GoalKind.steps, 12500);

    expect(await controller.save(), isFalse);

    expect(controller.pageState, GoalsPageState.saveFailed);
    expect(controller.saveError.value?.code, 'goal_out_of_range');
    expect(controller.value(GoalKind.steps), 12500);
  });

  test('a failed save keeps the draft and the server message', () async {
    when(() => service.update(any())).thenThrow(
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
    when(() => service.update(any())).thenThrow(
      const ApiException(type: ApiFailureType.serverError, path: '/api/goals'),
    );
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);
    controller.setValue(GoalKind.steps, 12500);
    await controller.save();
    when(
      () => service.update(any()),
    ).thenAnswer((_) async => _merged({GoalKind.steps: 12500}));

    expect(await controller.retrySave(), isTrue);

    expect(controller.pageState, GoalsPageState.saved);
    expect(controller.saveFailed.value, isFalse);
    expect(controller.value(GoalKind.steps), 12500);
    final changes = verify(() => service.update(captureAny())).captured;
    expect(changes, [
      {GoalKind.steps: 12500},
      {GoalKind.steps: 12500},
    ]);
  });

  test('a save with no changes never reaches the service', () async {
    final controller = await loaded(goals());

    expect(await controller.save(), isTrue);

    verifyNever(() => service.update(any()));
    expect(controller.pageState, GoalsPageState.saved);
  });

  test('an edit clears the saved report', () async {
    when(
      () => service.update(any()),
    ).thenAnswer((_) async => _merged({GoalKind.steps: 12000}));
    final controller = await loaded(goals());
    controller.openEditor(GoalKind.steps);
    controller.setValue(GoalKind.steps, 12000);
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
    verifyNever(() => service.update(any()));
  });

  group('offline and failed reads', () {
    test('a saved copy loads as offline and cannot be changed', () async {
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 3, 5));
      final controller = await loaded(goals());

      expect(controller.status.value, LoadStatus.ready);
      expect(controller.offline.value, isTrue);
      expect(controller.pageState, GoalsPageState.offline);
      expect(controller.value(GoalKind.steps), 11000);
      expect(controller.editable, isFalse);

      controller.openEditor(GoalKind.steps);
      controller.step(GoalKind.steps, 1);
      controller.setValue(GoalKind.steps, 12000);
      controller.useSuggestion(GoalKind.activeKcal);

      expect(controller.editing.value, isNull);
      expect(controller.draft, isEmpty);
      expect(controller.canSave, isFalse);
      expect(await controller.save(), isFalse);
      expect(await controller.useThese(), isFalse);
      verifyNever(() => service.update(any()));
    });

    test('a read from the server is not offline', () async {
      final controller = await loaded(goals());

      expect(controller.offline.value, isFalse);
      expect(controller.editable, isTrue);
      expect(controller.pageState, GoalsPageState.set);
    });

    for (final failure in <String, Object>{
      'a 404': const ApiException(
        type: ApiFailureType.notFound,
        path: '/api/goals',
        statusCode: 404,
      ),
      'a 405': const ApiException(
        type: ApiFailureType.clientError,
        path: '/api/goals',
        statusCode: 405,
      ),
      'a network failure with no saved copy': DioException.connectionError(
        requestOptions: RequestOptions(path: '/api/goals'),
        reason: 'offline',
      ),
    }.entries) {
      test('${failure.key} is a failed load, never a fallback', () async {
        when(() => service.fetch()).thenThrow(failure.value);
        final controller = newController();

        await controller.load();

        expect(controller.status.value, LoadStatus.failed);
        expect(controller.offline.value, isFalse);
        expect(controller.pageState, GoalsPageState.failed);
        expect(controller.canSave, isFalse);
      });
    }

    test('Try again after a failure loads the goals', () async {
      when(() => service.fetch()).thenThrow(
        const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/goals',
        ),
      );
      final controller = newController();
      await controller.load();
      expect(controller.pageState, GoalsPageState.failed);

      when(() => service.fetch()).thenAnswer((_) async => goals());
      await controller.load();

      expect(controller.pageState, GoalsPageState.set);
    });

    test('Retry from the saved copy loads the served goals', () async {
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 3, 5));
      final controller = await loaded(goals());
      expect(controller.pageState, GoalsPageState.offline);

      when(() => service.fetch()).thenAnswer((_) async {
        connectivity.markNetworkReply();
        return goals(steps: 12000);
      });
      await controller.load();

      expect(controller.offline.value, isFalse);
      expect(controller.value(GoalKind.steps), 12000);
      expect(controller.pageState, GoalsPageState.set);
      expect(controller.editable, isTrue);
    });

    test('a stale saved copy does not replace a newer served read', () async {
      final first = Completer<Goals>();
      final second = Completer<Goals>();
      var calls = 0;
      when(
        () => service.fetch(),
      ).thenAnswer((_) => (calls++ == 0 ? first : second).future);
      final controller = newController();

      final older = controller.load();
      final newer = controller.load();
      second.complete(goals(steps: 12000));
      await newer;
      connectivity.markSavedCopy(DateTime.utc(2026, 12, 3, 5));
      first.complete(goals(steps: 9000));
      await older;

      expect(controller.value(GoalKind.steps), 12000);
      expect(controller.offline.value, isFalse);
      expect(controller.pageState, GoalsPageState.set);
    });
  });
}
