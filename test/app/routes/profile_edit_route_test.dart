// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';
import 'package:heliolytics/app/modules/profile_edit/bindings/profile_edit_binding.dart';
import 'package:heliolytics/app/modules/profile_edit/views/profile_edit_view.dart';
import 'package:heliolytics/app/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/app/modules/you/views/you_profile_hero.dart';
import 'package:heliolytics/app/routes/app_pages.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../support/getx_test_helpers.dart';
import '../modules/profile_edit/profile_edit_test_support.dart';

class _MockYouController extends Mock implements YouController {}

void main() {
  tearDown(resetGetx);

  test('the profile edit route lives under You', () {
    expect(Routes.profileEdit, '/you/profile');
  });

  test('the app registers the editor page', () {
    final page = AppPages.pages.firstWhere(
      (page) => page.name == Routes.profileEdit,
    );
    expect(page.page(), isA<ProfileEditView>());
  });

  testWidgets('the You profile row opens the editor', (tester) async {
    final you = _MockYouController();
    when(() => you.profileEmpty).thenReturn(false);
    when(() => you.name).thenReturn('Anshu Tripathy');
    when(() => you.age).thenReturn(34);
    when(() => you.heightCm).thenReturn(178);
    when(() => you.weightKg).thenReturn(72);
    when(() => you.todayRecovery).thenReturn(78);
    when(() => you.todaySleepScore).thenReturn(86);

    final profile = MockProfileService();
    when(
      () => profile.fetchProfile(),
    ).thenAnswer((_) async => filledProfileDetails());
    Get.put<ProfileService>(profile);
    Get.put<ConnectivityState>(ConnectivityState());
    Get.put<UserProfileStorage>(MockUserProfileStorage());

    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(
            name: '/start',
            page: () => Scaffold(body: YouProfileHero(controller: you)),
          ),
          GetPage<void>(
            name: Routes.profileEdit,
            page: () => const ProfileEditView(),
            binding: ProfileEditBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(TdIcons.pencil));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.profileEdit);
    expect(find.byType(ProfileEditView), findsOneWidget);
    expect(find.text('Anshu Tripathy'), findsOneWidget);
    expect(find.byType(YouProfileHero), findsNothing);
  });
}
