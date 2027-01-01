// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/services/app/usage_service.dart';
import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';
import 'package:heliolytics/routes/usage_observer.dart';
import 'package:mocktail/mocktail.dart';

import '../support/getx_test_helpers.dart';

class _MockUsage extends Mock implements UsageService {}

void main() {
  tearDown(resetGetx);

  test('every page is named by its own pattern', () {
    for (final page in AppPages.pages) {
      expect(UsageObserver.patternOf(page.name), page.name);
    }
  });

  test('a link with a day or a workout in it loses both', () {
    for (final (link, pattern) in [
      (Routes.night('2026-11-30'), Routes.nightPattern),
      (Routes.sleepScoreFor('2026-11-30'), Routes.sleepScore),
      (Routes.steps('2026-11-30'), Routes.healthSteps),
      (Routes.compare('hrv', '2026-11-30'), Routes.healthCompare),
      (Routes.adjustSleep('sleep_01', '2026-11-30'), Routes.sleepAdjust),
      (Routes.workoutSummary('act_01J'), Routes.workoutSummaryPattern),
      (Routes.workoutSummaryLocal('w_1'), Routes.workoutSummaryLocalPattern),
      (Routes.routeMap('act_01J'), Routes.routeMapPattern),
    ]) {
      expect(UsageObserver.patternOf(link), pattern);
    }
    expect(UsageObserver.patternOf('/nowhere/2026-11-30'), isNull);
  });

  testWidgets('follows pages forward and back, not dialogs', (tester) async {
    final usage = _MockUsage();
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: Routes.home,
        navigatorObservers: [UsageObserver(usage)],
        getPages: [
          GetPage<void>(name: Routes.home, page: () => const Text('home')),
          GetPage<void>(
            name: Routes.nightPattern,
            page: () => const Scaffold(body: Text('night')),
          ),
        ],
      ),
    );
    unawaited(Get.toNamed<void>(Routes.night('2026-11-30')));
    await tester.pumpAndSettle();
    unawaited(Get.dialog<void>(const Text('dialog')));
    await tester.pumpAndSettle();
    Get.back<void>();
    await tester.pumpAndSettle();
    Get.back<void>();
    await tester.pumpAndSettle();

    verifyInOrder([
      () => usage.openScreen(Routes.home),
      () => usage.openScreen(Routes.nightPattern),
      () => usage.openScreen(Routes.home),
    ]);
    verifyNoMoreInteractions(usage);
  });
}
