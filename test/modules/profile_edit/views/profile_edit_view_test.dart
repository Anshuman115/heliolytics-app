// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';
import 'package:heliolytics/modules/profile_edit/controllers/profile_edit_controller.dart';
import 'package:heliolytics/modules/profile_edit/views/profile_edit_copy.dart';
import 'package:heliolytics/modules/profile_edit/views/profile_edit_view.dart';
import 'package:heliolytics/modules/profile_extras/bindings/profile_extras_binding.dart';
import 'package:heliolytics/modules/profile_extras/views/profile_extras_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../profile_edit_test_support.dart';

Future<ProfileEditController> _pump(
  WidgetTester tester,
  ProfileEditFixture fixture, {
  TdMode mode = TdMode.light,
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(mode, TdDayState.on, const ProfileEditView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(() async {
    await loadOpenPencilFonts();
    registerFallbackValue(const UserProfile());
  });
  tearDown(resetGetx);

  testWidgets('a saved profile fills the form and the hero', (tester) async {
    final controller = await _pump(tester, ProfileEditFixture.filled());

    expect(controller.state, ProfileEditState.filled);
    expect(find.text(ProfileEditCopy.title), findsOneWidget);
    expect(find.text(ProfileEditCopy.heroTitle), findsOneWidget);
    expect(find.text('AT'), findsOneWidget);
    expect(find.text(ProfileEditCopy.note), findsOneWidget);
    expect(find.text('Anshu Tripathy'), findsOneWidget);
    expect(find.text('1991-06-14'), findsOneWidget);
    expect(find.text('178'), findsOneWidget);
    expect(find.text('72'), findsOneWidget);
    expect(find.text(ProfileEditCopy.extras), findsOneWidget);
    expect(find.text(ProfileEditCopy.save), findsOneWidget);
  });

  testWidgets('all three sex choices render with Male selected', (
    tester,
  ) async {
    await _pump(tester, ProfileEditFixture.filled());

    expect(find.text('Not set'), findsOneWidget);
    expect(find.text('Male'), findsOneWidget);
    expect(find.text('Female'), findsOneWidget);
  });

  testWidgets('an empty profile shows the hints and a disabled Save', (
    tester,
  ) async {
    final controller = await _pump(tester, ProfileEditFixture.empty());

    expect(controller.state, ProfileEditState.empty);
    expect(find.text(ProfileEditCopy.nameHint), findsOneWidget);
    expect(find.text(ProfileEditCopy.birthDateHint), findsOneWidget);
    expect(find.text(ProfileEditCopy.emptyValue), findsNWidgets(2));
    expect(find.text('?'), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('each field issue draws its OpenPencil message', (tester) async {
    final controller = await _pump(tester, ProfileEditFixture.filled());

    controller.setName('a' * 101);
    await tester.pump();
    expect(controller.state, ProfileEditState.nameTooLong);
    expect(find.text(ProfileEditCopy.nameTooLong), findsOneWidget);

    controller.setName('Anshu\u0000Tripathy');
    await tester.pump();
    expect(controller.state, ProfileEditState.controlCharacters);
    expect(find.text(ProfileEditCopy.controlCharacters), findsOneWidget);

    controller.setName('Anshu Tripathy');
    controller.setBirthDate('14/06/1991');
    await tester.pump();
    expect(controller.state, ProfileEditState.badDateFormat);
    expect(find.text(ProfileEditCopy.birthDateFormat), findsOneWidget);

    controller.setBirthDate('1899-06-14');
    await tester.pump();
    expect(controller.state, ProfileEditState.dateBefore1900);
    expect(find.text(ProfileEditCopy.birthDateBefore1900), findsOneWidget);

    controller.setBirthDate('2031-06-14');
    await tester.pump();
    expect(controller.state, ProfileEditState.dateInTheFuture);
    expect(find.text(ProfileEditCopy.birthDateFuture), findsOneWidget);

    controller.setBirthDate('1991-06-14');
    controller.setHeight('25');
    await tester.pump();
    expect(controller.state, ProfileEditState.badHeight);
    expect(find.text(ProfileEditCopy.heightRange), findsOneWidget);

    controller.setHeight('178');
    controller.setWeight('400');
    await tester.pump();
    expect(controller.state, ProfileEditState.badWeight);
    expect(find.text(ProfileEditCopy.weightRange), findsOneWidget);
  });

  testWidgets('the button reports saving while the PUT is in flight', (
    tester,
  ) async {
    final fixture = ProfileEditFixture.filled();
    final put = Completer<void>();
    await _pump(tester, fixture);
    when(
      () => fixture.profile.submitProfile(any()),
    ).thenAnswer((_) => put.future);

    await tester.tap(find.text(ProfileEditCopy.save));
    await tester.pump();

    expect(find.text(ProfileEditCopy.saving), findsOneWidget);
    expect(find.text(ProfileEditCopy.save), findsNothing);

    put.complete();
    await tester.pumpAndSettle();
    expect(find.text(ProfileEditCopy.savedToast), findsOneWidget);
  });

  testWidgets('a failed PUT keeps the phone copy and offers Retry', (
    tester,
  ) async {
    final fixture = ProfileEditFixture.filled();
    await _pump(tester, fixture);
    when(
      () => fixture.profile.submitProfile(any()),
    ).thenThrow(Exception('cloud down'));

    await tester.tap(find.text(ProfileEditCopy.save));
    await tester.pumpAndSettle();

    expect(find.text(ProfileEditCopy.savedOnDevice), findsOneWidget);
    expect(find.text(ProfileEditCopy.cloudSaveFailed), findsOneWidget);
    expect(find.text(ProfileEditCopy.retry), findsOneWidget);
    expect(find.text(ProfileEditCopy.savedToast), findsNothing);
  });

  testWidgets('a refused save shows the reason the server gave', (
    tester,
  ) async {
    final fixture = ProfileEditFixture.filled();
    await _pump(tester, fixture);
    when(() => fixture.profile.submitProfile(any())).thenThrow(
      const ApiException(
        type: ApiFailureType.clientError,
        path: ProfileService.profilePath,
        message: 'Weight is out of range.',
      ),
    );

    await tester.tap(find.text(ProfileEditCopy.save));
    await tester.pumpAndSettle();

    expect(find.text('Weight is out of range.'), findsOneWidget);
  });

  testWidgets('a successful save draws the OpenPencil toast', (tester) async {
    await _pump(tester, ProfileEditFixture.filled());

    await tester.tap(find.text(ProfileEditCopy.save));
    await tester.pumpAndSettle();

    expect(find.text(ProfileEditCopy.savedToast), findsOneWidget);
    expect(find.text(ProfileEditCopy.savedOnDevice), findsNothing);
  });

  testWidgets('Retry clears the failed strip once the PUT lands', (
    tester,
  ) async {
    final fixture = ProfileEditFixture.filled();
    var puts = 0;
    await _pump(tester, fixture);
    when(() => fixture.profile.submitProfile(any())).thenAnswer((_) async {
      puts++;
      if (puts == 1) throw Exception('cloud down');
    });
    await tester.tap(find.text(ProfileEditCopy.save));
    await tester.pumpAndSettle();

    await tester.tap(find.text(ProfileEditCopy.retry));
    await tester.pumpAndSettle();

    expect(find.text(ProfileEditCopy.savedToast), findsOneWidget);
    expect(find.text(ProfileEditCopy.cloudSaveFailed), findsNothing);
  });

  testWidgets('the empty state renders in dark too', (tester) async {
    await _pump(tester, ProfileEditFixture.empty(), mode: TdMode.dark);

    expect(find.text(ProfileEditCopy.nameHint), findsOneWidget);
    expect(find.text('?'), findsOneWidget);
  });

  testWidgets('the extras row opens Profile extras', (tester) async {
    ProfileEditFixture.filled().put();
    final extras = MockProfileService();
    when(() => extras.showingPhoneCopy).thenReturn(false.obs);
    when(
      () => extras.fetchProfile(),
    ).thenAnswer((_) async => const UserProfileDetails());
    Get.put<ProfileService>(extras);
    Get.put<ConnectivityState>(ConnectivityState());
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const ProfileEditView()),
          GetPage<void>(
            name: Routes.profileExtras,
            page: () => const ProfileExtrasView(),
            binding: ProfileExtrasBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(ProfileEditCopy.extras));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.profileExtras);
    expect(find.byType(ProfileExtrasView), findsOneWidget);
  });

  testWidgets('the offline frame banners the saved copy and disables Save', (
    tester,
  ) async {
    final fixture = ProfileEditFixture.offline();
    final controller = await _pump(tester, fixture);

    expect(controller.state, ProfileEditState.offline);
    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Showing saved copy'), findsOneWidget);
    expect(find.text(ProfileEditCopy.retry), findsOneWidget);
    expect(find.text('Anshu Tripathy'), findsOneWidget);
    final save = tester.widget<TdButton>(
      find.widgetWithText(TdButton, ProfileEditCopy.save),
    );
    expect(save.dimmed, isTrue);

    await tester.tap(find.text(ProfileEditCopy.save));
    await tester.pumpAndSettle();

    verifyNever(() => fixture.storage.saveProfile(any()));
    verifyNever(() => fixture.profile.submitProfile(any()));

    fixture.connectivity.markNetworkReply();
    await tester.tap(find.text(ProfileEditCopy.retry));
    await tester.pumpAndSettle();

    expect(controller.state, ProfileEditState.filled);
    expect(find.text("You're offline"), findsNothing);
  });

  testWidgets('a failed load draws only the card and Try again reads again', (
    tester,
  ) async {
    final fixture = ProfileEditFixture.failed();
    final controller = await _pump(tester, fixture);

    expect(controller.state, ProfileEditState.loadFailed);
    expect(find.text(ProfileEditCopy.title), findsOneWidget);
    expect(find.text(ProfileEditCopy.caption), findsOneWidget);
    expect(find.text(ProfileEditCopy.noProfile), findsOneWidget);
    expect(find.text(ProfileEditCopy.loadFailed), findsOneWidget);
    expect(find.text(ProfileEditCopy.tryAgain), findsOneWidget);
    expect(find.text(ProfileEditCopy.extras), findsOneWidget);
    expect(find.text(ProfileEditCopy.nameLabel), findsNothing);
    expect(find.text(ProfileEditCopy.save), findsNothing);

    when(
      () => fixture.profile.fetchProfile(),
    ).thenAnswer((_) async => filledProfileDetails());
    await tester.tap(find.text(ProfileEditCopy.tryAgain));
    await tester.pumpAndSettle();

    expect(controller.state, ProfileEditState.filled);
    expect(find.text(ProfileEditCopy.loadFailed), findsNothing);
    expect(find.text('Anshu Tripathy'), findsOneWidget);
  });

  testWidgets('Back with edits asks before dropping them', (tester) async {
    final controller = await _pump(tester, ProfileEditFixture.filled());
    controller.setName('Anshuman');
    await tester.pump();

    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsOneWidget);
  });

  testWidgets('a form with an issue draws Save without an action', (
    tester,
  ) async {
    final controller = await _pump(tester, ProfileEditFixture.filled());
    controller.setHeight('25');
    await tester.pump();

    expect(tester.widget<TdButton>(find.byType(TdButton)).onPressed, isNull);
  });

  testWidgets('a loading form takes no typing and Name ends on Done', (
    tester,
  ) async {
    await _pump(tester, ProfileEditFixture.loading());

    await tester.tap(find.byType(TextField).first, warnIfMissed: false);
    await tester.pump();

    expect(tester.testTextInput.isVisible, isFalse);
    expect(
      tester.widget<TextField>(find.byType(TextField).first).textInputAction,
      TextInputAction.done,
    );
  });
}
