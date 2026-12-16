// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';

import 'package:heliolytics/app/data/models/rewards.dart';

import '../../../core/support/screen_harness.dart';
import '../badges_view_test_support.dart';
import '../goals_screen_test_support.dart';
import '../goals_test_support.dart';

Widget _groups() => BadgeScreen.captured().view();

Widget _badgeSheet() => BadgeScreen.captured(open: 'flag').view();

Widget _lockedSheet() => BadgeScreen.captured(
  value: openPencilCatalog(workouts100Have: 64),
  open: 'workouts100',
).view();

Widget _justEarned() {
  final catalog = openPencilCatalog(routeEarned: true);
  final route = catalog.badges.firstWhere((badge) => badge.id == 'route');
  return BadgeScreen.captured(
    value: catalog,
    lastSeen: DateTime.utc(2026, 11, 12, 7, 10),
    justEarned: [route],
    toast: route,
  ).view();
}

Widget _bestSheet() {
  final screen = BestsScreen(
    bestKind: BestKind.fastest5k,
    bestValue: bestEntry(
      BestKind.fastest5k,
      1600,
      unit: 's',
      dayKey: '2026-11-12',
      label: 'morning run',
      how: 'Quickest 5 km inside any run',
    ),
  );
  screen.controller.openBest(BestKind.fastest5k);
  return screen.view();
}

Widget _bestNotSet() {
  final screen = BestsScreen(bestKind: BestKind.fastest10k);
  screen.controller.openBest(BestKind.fastest10k);
  return screen.view();
}

void main() {
  screenCaptureTests('goals-recaps/badges', {
    '00-groups': _groups,
    '01-badge-sheet': _badgeSheet,
    '02-locked-sheet': _lockedSheet,
    '03-just-earned': _justEarned,
    '04-best-sheet': _bestSheet,
    '05-best-not-set': _bestNotSet,
    '06-loading': () => BadgeScreen(pending: true).view(),
    '07-failed': () => BadgeScreen(fails: true).view(),
  });
}
