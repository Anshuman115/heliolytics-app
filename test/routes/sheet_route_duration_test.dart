// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/routes/app_pages.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../support/getx_test_helpers.dart';

void main() {
  tearDown(resetGetx);

  for (final name in [
    Routes.sleepDelete,
    Routes.sleepGoal,
    Routes.goals,
    Routes.editWorkout,
  ]) {
    testWidgets('$name opens and closes in 180 ms', (tester) async {
      final page = AppPages.pages.firstWhere((page) => page.name == name);
      await tester.pumpWidget(
        GetMaterialApp(
          initialRoute: '/start',
          getPages: [
            GetPage<void>(name: '/start', page: () => const Text('start')),
            // The route as the app has it, over a page that needs no services.
            GetPage<void>(
              name: '/sheet',
              page: () => const Text('sheet'),
              opaque: page.opaque,
              transition: page.transition,
              transitionDuration: page.transitionDuration,
              fullscreenDialog: page.fullscreenDialog,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      Get.toNamed<void>('/sheet');
      await tester.pump();
      await tester.pump();
      final route = ModalRoute.of(tester.element(find.text('sheet')))!;
      await tester.pump(const Duration(milliseconds: 170));
      expect(route.animation!.isCompleted, isFalse);
      await tester.pump(const Duration(milliseconds: 11));
      expect(route.animation!.isCompleted, isTrue);

      Get.back<void>();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 170));
      expect(find.text('sheet'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 11));
      await tester.pump();
      expect(find.text('sheet'), findsNothing);
    });
  }
}
