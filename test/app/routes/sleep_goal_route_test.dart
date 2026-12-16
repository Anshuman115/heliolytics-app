// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/modules/sleep_plan/bindings/sleep_goal_binding.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/sleep_goal_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../modules/sleep_plan/sleep_plan_test_support.dart';
import '../modules/sleep_plan/views/sleep_goal_view_support.dart';
import '../../support/getx_test_helpers.dart';
import '../../support/setup_state_support.dart';

class _StubGoals extends GoalsService {
  _StubGoals() : super(ApiConfigStorage(MemoryKeyStore()));

  final List<GoalTargets> saved = [];

  @override
  Future<Goals> fetch() async => goalFixture();

  @override
  Future<void> save(GoalTargets targets) async => saved.add(targets);
}

class _StubProfile extends ProfileService {
  _StubProfile()
    : super(
        ApiConfigStorage(MemoryKeyStore()),
        phone: UserProfileStorage(MemoryKeyStore()),
      );

  @override
  Future<UserProfileDetails> fetchProfile() async => profileFixture(
    birthDate: DateTime.utc(1992, 4, 12),
    sleepNeedMin: 450,
    sleepNeedSource: 'age',
    sleepNeedAgeRangeMin: 420,
    sleepNeedAgeRangeMax: 540,
  );
}

void main() {

  setUp(() {
    Get.put(setupStateFor(), permanent: true);
  });

  tearDown(() {
    resetGetx();
  });

  test('the sleep goal route is a sheet over the page that opened it', () {
    expect(Routes.sleepGoal, '/sleep/goal');
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.sleepGoal,
    );
    expect(page.binding, isA<SleepGoalBinding>());
    expect(page.page(), isA<SleepGoalView>());
    expect(page.opaque, isFalse);
    expect(page.transition, Transition.noTransition);
  });

  testWidgets('the route opens the goal sheet and Cancel returns', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    Get.put<ConnectivityState>(ConnectivityState());
    Get.put<GoalsService>(_StubGoals());
    Get.put<ProfileService>(_StubProfile());
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          AppPages.pages.firstWhere((page) => page.name == Routes.sleepGoal),
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.sleepGoal);
    await tester.pumpAndSettle();

    expect(find.text('SLEEP GOAL'), findsOneWidget);
    expect(find.text('8h 00m'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('start'), findsOneWidget);
    expect(find.byType(SleepGoalView), findsNothing);
  });
}
