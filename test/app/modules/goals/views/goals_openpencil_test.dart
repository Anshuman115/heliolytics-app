// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/goals.dart';

import '../../../core/support/screen_harness.dart';
import '../goals_screen_test_support.dart';
import '../goals_test_support.dart';

Widget _noStoredSuggestions() => goalsOverYou(
  GoalsScreen.captured(
    value: noGoals(
      suggested: const GoalSuggestions(
        steps: 10000,
        sleepMin: 465,
        activeHours: 10,
        workoutsPerWeek: 3,
        activeKcal: 450,
      ),
    ),
  ).view(),
);

Widget _setSheet() => goalsOverYou(
  GoalsScreen.captured(
    value: goals(
      suggested: const GoalSuggestions(
        steps: 11000,
        sleepMin: 465,
        activeHours: 10,
        workoutsPerWeek: 4,
        activeKcal: 450,
      ),
    ),
  ).view(),
);

Widget _editingSteps() {
  final screen = GoalsScreen.captured(value: goals(suggested: null));
  screen.controller.openEditor(GoalKind.steps);
  screen.controller.setValue(GoalKind.steps, 12500);
  return goalsOverYou(screen.view());
}

Widget _outOfRange() {
  final screen = GoalsScreen.captured(value: goals(suggested: null));
  screen.controller.openEditor(GoalKind.steps);
  screen.controller.setValue(GoalKind.steps, 60000);
  return goalsOverYou(screen.view());
}

Widget _saving() {
  final screen = GoalsScreen.captured(value: goals(suggested: null));
  screen.controller.saving.value = true;
  return goalsOverYou(screen.view());
}

Widget _saveFailed() {
  final screen = GoalsScreen.captured(value: goals(suggested: null));
  screen.controller.saveFailed.value = true;
  return goalsOverYou(screen.view());
}

Widget _saved() {
  final screen = GoalsScreen.captured();
  screen.controller.saved.value = true;
  return goalsOverYou(screen.view());
}

Widget _offline() => goalsOverYou(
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
    savedCopy: true,
  ).view(),
);

Widget _loadFailed() => goalsOverYou(GoalsScreen(fails: true).view());

Widget _bests() => BestsScreen().view();

Widget _nextBadge() => ScrolledTo(
  offset: 5000,
  child: BestsScreen(note: 'eight more for fifty').view(),
);

Widget _empty() => BestsScreen(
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
).view();

Widget _aboutSheet() {
  final screen = BestsScreen();
  screen.controller.openInfo();
  return screen.view();
}

void main() {
  screenCaptureTests('goals-recaps/goals', {
    '00-none-set': _noStoredSuggestions,
    '01-set': _setSheet,
    '02-editing-steps': _editingSteps,
    '03-saved': _saved,
    '04-out-of-range': _outOfRange,
    '05-saving': _saving,
    '06-save-failed': _saveFailed,
    '07-offline': _offline,
    '08-load-failed': _loadFailed,
  });
  screenCaptureTests('goals-recaps/goals-and-bests', {
    '00-week-and-bests': _bests,
    '01-next-badge': _nextBadge,
    '02-empty': _empty,
    '03-loading': () => BestsScreen(pending: true).view(),
    '04-failed': () => BestsScreen(fails: true).view(),
    '05-offline': () =>
        BestsScreen(savedCopyAt: DateTime.utc(2026, 11, 29)).view(),
    '06-about-sheet': _aboutSheet,
  });
}
