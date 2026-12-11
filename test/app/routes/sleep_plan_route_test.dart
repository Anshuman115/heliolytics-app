// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/modules/sleep_plan/bindings/sleep_plan_binding.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/sleep_plan_view.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../modules/sleep_plan/views/sleep_plan_view_support.dart';
import '../../support/getx_test_helpers.dart';

class _Onboarded extends OnboardingNotifier {
  @override
  OnboardingState build() =>
      const OnboardingState(onboardingComplete: true, profile: null);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  setUp(() {
    container = ProviderContainer(
      overrides: [onboardingProvider.overrideWith(_Onboarded.new)],
    );
    Get.put(SetupStateService(container), permanent: true);
  });

  tearDown(() {
    resetGetx();
    container.dispose();
  });

  Future<void> openPlan(WidgetTester tester) async {
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.sleepPlan,
    );
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          page,
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.sleepPlan);
    await tester.pumpAndSettle();
  }

  testWidgets('the sleep plan route opens the plan over the services', (
    tester,
  ) async {
    SleepPlanFixture.set().put();

    await openPlan(tester);

    expect(find.byType(SleepPlanView), findsOneWidget);
    expect(find.text('22:45'), findsOneWidget);
    expect(find.text('6h 30m'), findsNothing);
  });

  testWidgets('the route is registered with the plan binding', (tester) async {
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.sleepPlan,
    );

    expect(page.binding, isA<SleepPlanBinding>());
  });

  testWidgets('the back action returns to the page that opened the plan', (
    tester,
  ) async {
    SleepPlanFixture.set().put();
    await openPlan(tester);

    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();

    expect(find.text('start'), findsOneWidget);
    expect(find.byType(SleepPlanView), findsNothing);
  });
}
