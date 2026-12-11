// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/onboarding_provider_state.dart';
import 'package:heliolytics/app/data/services/storage/setup_state_service.dart';
import 'package:heliolytics/app/modules/sleep_plan/bindings/wind_down_reminder_binding.dart';
import 'package:heliolytics/app/modules/sleep_plan/controllers/wind_down_reminder_controller.dart';
import 'package:heliolytics/app/modules/sleep_plan/views/wind_down_reminder_view.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';
import 'package:heliolytics/profile/onboarding_provider.dart';

import '../modules/sleep_plan/views/wind_down_test_support.dart';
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
      overrides: [
        authKeyStatusProvider.overrideWith((ref) async => true),
        onboardingProvider.overrideWith(_Onboarded.new),
      ],
    );
    Get.put(SetupStateService(container), permanent: true);
  });

  tearDown(() {
    resetGetx();
    container.dispose();
  });

  Future<void> openWindDown(WidgetTester tester) async {
    final windDown = AppPages.pages.firstWhere(
      (page) => page.name == Routes.windDown,
    );
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const Text('start')),
          windDown,
        ],
      ),
    );
    await tester.pumpAndSettle();

    Get.toNamed<void>(Routes.windDown);
    await tester.pumpAndSettle();
  }

  testWidgets('the wind down route opens the reminder over the services', (
    tester,
  ) async {
    WindDownFixture.on().registerServices();

    await openWindDown(tester);

    expect(find.byType(WindDownReminderView), findsOneWidget);
    final controller = Get.find<WindDownReminderController>();
    expect(controller.lightsOut, '22:45');
    expect(controller.buzzAt, '22:00');
    expect(controller.pageState, WindDownPageState.on);
    expect(find.text('45'), findsOneWidget);
    expect(find.text('Tonight at 22:00'), findsOneWidget);
    expect(find.text('Reminder on \u00b7 22:00'), findsNothing);
  });

  testWidgets('the route is registered with the wind down binding', (
    tester,
  ) async {
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.windDown,
    );

    expect(page.binding, isA<WindDownReminderBinding>());
  });

  testWidgets('the back action returns to the page that opened wind down', (
    tester,
  ) async {
    WindDownFixture.on().registerServices();
    await openWindDown(tester);

    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();

    expect(find.text('start'), findsOneWidget);
    expect(find.byType(WindDownReminderView), findsNothing);
  });
}
