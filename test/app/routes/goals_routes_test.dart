import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/modules/goals/bindings/badges_binding.dart';
import 'package:heliolytics/app/modules/goals/bindings/goals_and_bests_binding.dart';
import 'package:heliolytics/app/modules/goals/bindings/goals_binding.dart';
import 'package:heliolytics/app/modules/goals/views/badges_view.dart';
import 'package:heliolytics/app/modules/goals/views/goals_and_bests_view.dart';
import 'package:heliolytics/app/modules/goals/views/goals_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

void main() {
  test('the goals route is named and carries its binding', () {
    expect(Routes.goals, '/goals');
    final page = AppPages.pages.firstWhere((page) => page.name == Routes.goals);
    expect(page.binding, isA<GoalsBinding>());
    expect(page.page(), isA<GoalsView>());
  });

  test('the goals and bests route is named and carries its binding', () {
    expect(Routes.goalsBests, '/goals/bests');
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.goalsBests,
    );
    expect(page.binding, isA<GoalsAndBestsBinding>());
    expect(page.page(), isA<GoalsAndBestsView>());
  });

  test('the badges route is named and carries its binding', () {
    expect(Routes.goalsBadges, '/goals/badges');
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.goalsBadges,
    );
    expect(page.binding, isA<BadgesBinding>());
    expect(page.page(), isA<BadgesView>());
  });
}
