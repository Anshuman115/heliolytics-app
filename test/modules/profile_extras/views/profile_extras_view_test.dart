// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/profile_extras/controllers/profile_extras_controller.dart';
import 'package:heliolytics/modules/profile_extras/views/profile_extras_copy.dart';
import 'package:heliolytics/modules/profile_extras/views/profile_extras_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../profile_extras_test_support.dart';

Future<void> _tapSave(WidgetTester tester) async {
  await tester.ensureVisible(find.text(ProfileExtrasCopy.save));
  await tester.pump();
  await tester.tap(find.text(ProfileExtrasCopy.save));
}

Future<ProfileExtrasController> _pump(
  WidgetTester tester,
  ProfileExtrasFixture fixture, {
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
        child: themed(mode, TdDayState.on, const ProfileExtrasView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('a profile with no extras draws the unset frame', (tester) async {
    final controller = await _pump(tester, ProfileExtrasFixture.defaults());

    expect(controller.state, ProfileExtrasState.view);
    expect(find.text(ProfileExtrasCopy.title), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.notSet), findsNWidgets(2));
    expect(find.text(ProfileExtrasCopy.optionalChip), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.subOptional), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.activityCaption), findsOneWidget);
    for (final word in ['None', 'Light', 'Low', 'Mid', 'High']) {
      expect(find.text(word), findsOneWidget);
    }
    expect(find.text(ProfileExtrasCopy.betaBlockers), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.zonesAdjust), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.pregnant), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.pausesVo2Max), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.sleepCaption), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.needDefault), findsOneWidget);
    expect(find.text('8h'), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.defaultForAdults), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.needLowLabel), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.needHighLabel), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('choosing a level edits the hero and enables Save', (
    tester,
  ) async {
    final controller = await _pump(tester, ProfileExtrasFixture.defaults());

    await tester.tap(find.text('Mid'));
    await tester.pump();

    expect(controller.isDirty, isTrue);
    expect(find.text(ProfileExtrasCopy.unsavedChip), findsOneWidget);
    expect(find.text('Mid aerobic'), findsOneWidget);
    expect(find.text('Usual activity \u00b7 mid aerobic'), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isFalse);
  });

  testWidgets('the need stepper draws the choice and Use default clears it', (
    tester,
  ) async {
    await _pump(tester, ProfileExtrasFixture.defaults());

    await tester.tap(find.byIcon(TdIcons.minus));
    await tester.pump();

    expect(find.text('7h 30m'), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.needYourChoice), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.useDefault), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.defaultForAdults), findsNothing);

    await tester.tap(find.text(ProfileExtrasCopy.useDefault));
    await tester.pump();

    expect(find.text('8h'), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.needDefault), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.defaultForAdults), findsOneWidget);
  });

  testWidgets('pregnancy draws the paused hero over the level', (tester) async {
    await _pump(tester, ProfileExtrasFixture.filled());

    await tester.tap(find.byType(TdToggle).at(1));
    await tester.pump();

    expect(find.text(ProfileExtrasCopy.pausedWord), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.vo2MaxChip), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.subPaused), findsOneWidget);
  });

  testWidgets('a save draws the saved report and disables Save', (
    tester,
  ) async {
    final fixture = ProfileExtrasFixture.defaults();
    final controller = await _pump(tester, fixture);
    controller.selectActivityLevel('mid');
    await tester.pump();

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(controller.state, ProfileExtrasState.saved);
    expect(find.text(ProfileExtrasCopy.savedChip), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.savedToast), findsOneWidget);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('the saving state shows the saving label and blocks Save', (
    tester,
  ) async {
    final fixture = ProfileExtrasFixture.defaults();
    final pending = Completer<void>();
    await _pump(tester, fixture);
    when(
      () => fixture.profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).thenAnswer((_) => pending.future);
    final controller = Get.find<ProfileExtrasController>();
    controller.selectActivityLevel('mid');
    await tester.pump();

    await _tapSave(tester);
    await tester.pump();

    expect(controller.state, ProfileExtrasState.saving);
    expect(find.text(ProfileExtrasCopy.saving), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.save), findsNothing);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);

    pending.complete();
    await tester.pumpAndSettle();
    expect(find.text(ProfileExtrasCopy.savedToast), findsOneWidget);
  });

  testWidgets('a failed save keeps the draft and Retry sends it again', (
    tester,
  ) async {
    final fixture = ProfileExtrasFixture.defaults();
    var attempts = 0;
    await _pump(tester, fixture);
    final controller = Get.find<ProfileExtrasController>();
    controller.selectActivityLevel('mid');
    when(
      () => fixture.profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    ).thenAnswer((_) async {
      attempts++;
      if (attempts == 1) {
        throw const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/profile',
        );
      }
    });
    await tester.pump();

    await _tapSave(tester);
    await tester.pumpAndSettle();

    expect(controller.state, ProfileExtrasState.saveFailed);
    expect(find.text(ProfileExtrasCopy.failedTitle), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.failedSub), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.retry), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.subNotSaved), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.unsavedChip), findsOneWidget);

    await tester.ensureVisible(find.text(ProfileExtrasCopy.retry));
    await tester.pump();
    await tester.tap(find.text(ProfileExtrasCopy.retry));
    await tester.pumpAndSettle();

    expect(controller.state, ProfileExtrasState.saved);
    expect(find.text(ProfileExtrasCopy.savedToast), findsOneWidget);
    expect(attempts, 2);
  });

  for (final mode in TdMode.values) {
    testWidgets('${mode.name}: each activity level says what it asks, at 2x', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await _pump(tester, ProfileExtrasFixture.filled(), mode: mode);

      for (final level in ProfileExtrasController.activityLevelOptions) {
        expect(find.text(ProfileExtrasCopy.levelDetail(level)), findsOneWidget);
      }
    });
  }

  testWidgets('a failed load draws only the card and Try again reads again', (
    tester,
  ) async {
    final fixture = ProfileExtrasFixture.failed();
    final controller = await _pump(tester, fixture);

    expect(controller.state, ProfileExtrasState.failed);
    expect(find.text(ProfileExtrasCopy.title), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.detailsCaption), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.notLoaded), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.loadFailed), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.tryAgain), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.activityCaption), findsNothing);
    expect(find.text(ProfileExtrasCopy.sleepCaption), findsNothing);
    expect(find.text(ProfileExtrasCopy.save), findsNothing);

    when(
      () => fixture.profile.fetchProfile(),
    ).thenAnswer((_) async => const UserProfileDetails());
    await tester.tap(find.text(ProfileExtrasCopy.tryAgain));
    await tester.pumpAndSettle();

    expect(controller.state, ProfileExtrasState.view);
    expect(find.text(ProfileExtrasCopy.loadFailed), findsNothing);
    expect(find.text(ProfileExtrasCopy.notSet), findsNWidgets(2));
  });

  testWidgets('the offline frame banners the saved copy and disables Save', (
    tester,
  ) async {
    final fixture = ProfileExtrasFixture.offline();
    final controller = await _pump(tester, fixture);

    expect(controller.state, ProfileExtrasState.offline);
    expect(find.text("You're offline"), findsOneWidget);
    expect(find.text('Showing saved copy'), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.retry), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.activityCaption), findsOneWidget);
    final save = tester.widget<TdButton>(find.byType(TdButton));
    expect(save.label, ProfileExtrasCopy.save);
    expect(save.dimmed, isTrue);

    controller.setBetaBlockers(true);
    await tester.pumpAndSettle();
    await _tapSave(tester);
    await tester.pumpAndSettle();

    verifyNever(
      () => fixture.profile.submitProfileExtras(
        activityLevel: any(named: 'activityLevel'),
        onBetaBlockers: any(named: 'onBetaBlockers'),
        pregnant: any(named: 'pregnant'),
        sleepNeedMin: any(named: 'sleepNeedMin'),
      ),
    );

    fixture.connectivity.markNetworkReply();
    await tester.ensureVisible(find.text(ProfileExtrasCopy.retry));
    await tester.pump();
    await tester.tap(find.text(ProfileExtrasCopy.retry));
    await tester.pumpAndSettle();

    expect(controller.state, ProfileExtrasState.view);
    expect(find.text("You're offline"), findsNothing);
  });

  testWidgets('the loading frame reads the profile', (tester) async {
    await _pump(tester, ProfileExtrasFixture.loading());

    expect(find.text(ProfileExtrasCopy.subReading), findsOneWidget);
    expect(find.text(ProfileExtrasCopy.notSet), findsNothing);
    expect(tester.widget<TdButton>(find.byType(TdButton)).disabled, isTrue);
  });

  testWidgets('the unset frame renders in dark too', (tester) async {
    await _pump(tester, ProfileExtrasFixture.defaults(), mode: TdMode.dark);

    expect(find.text(ProfileExtrasCopy.optionalChip), findsOneWidget);
    expect(find.text('8h'), findsOneWidget);
  });

  testWidgets('Back with edits asks, and the stepper stops at its ends', (
    tester,
  ) async {
    final controller = await _pump(tester, ProfileExtrasFixture.defaults());
    for (var i = 0; i < 20; i++) {
      controller.decreaseNeed();
    }
    await tester.pump();

    final minus = find.ancestor(
      of: find.byIcon(TdIcons.minus),
      matching: find.byType(TdTap),
    );
    expect(tester.widget<TdTap>(minus.first).onTap, isNull);

    await tester.tap(find.byIcon(TdIcons.chevronLeft));
    await tester.pumpAndSettle();

    expect(find.text('Discard changes?'), findsOneWidget);
  });
}
