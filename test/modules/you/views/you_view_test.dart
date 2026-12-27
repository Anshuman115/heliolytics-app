// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/models/app_release.dart';
import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/modules/you/controllers/you_controller.dart';
import 'package:heliolytics/modules/you/views/you_copy.dart';
import 'package:heliolytics/modules/you/views/you_menu_card.dart';
import 'package:heliolytics/modules/you/views/you_strap_card.dart';
import 'package:heliolytics/modules/you/views/you_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/ai_settings.dart';
import '../../../support/getx_test_helpers.dart';
import '../you_test_support.dart';

/// The score values fall back to a bar when today has no score.
final Finder _scoreBars = find.byWidgetPredicate(
  (widget) =>
      widget is Container &&
      widget.constraints?.maxWidth == 26 &&
      widget.constraints?.maxHeight == 7,
);

Future<YouController> _pump(
  WidgetTester tester,
  YouFixture fixture, {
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
        child: themed(mode, TdDayState.on, const YouView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('a baseline and a record are each one spoken item', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final controller = await _pump(tester, YouFixture.loaded());
    expect(
      tester.getSemantics(find.text(YouCopy.hrv)).label,
      '${YouCopy.hrv}\n'
      '${YouCopy.band(controller.hrvBaseline?.low, controller.hrvBaseline?.high)}',
    );
    expect(
      tester.getSemantics(find.text(YouCopy.maxLoad)).label,
      startsWith('${YouCopy.maxLoad}\n${YouCopy.load(controller.maxLoad)}\n'),
    );
    semantics.dispose();
  });

  testWidgets('the About row names a newer version', (tester) async {
    final fixture = YouFixture.loaded();
    await _pump(tester, fixture);
    expect(find.textContaining('available'), findsNothing);

    fixture.releases.latest.value = const AppRelease(version: '1.0.10');
    await tester.pump();

    expect(find.text('1.0.10 available'), findsOneWidget);
  });

  testWidgets('the AI row names the model, or what is missing', (tester) async {
    final fixture = YouFixture.loaded();
    await _pump(tester, fixture);
    expect(find.text('Not enabled'), findsOneWidget);

    fixture.ai.value = aiConfigured();
    await tester.pump();
    expect(find.text('deepseek-v4.1-flash'), findsOneWidget);

    fixture.ai.value = aiConfigured(enabled: false);
    await tester.pump();
    expect(find.text('Turned off'), findsOneWidget);

    fixture.ai.value = aiConfigured(keyReadable: false);
    await tester.pump();
    expect(find.text('Needs attention'), findsOneWidget);

    // A server the page could not ask gets no made-up state.
    fixture.ai.value = null;
    await tester.pump();
    expect(find.text('AI'), findsOneWidget);
    expect(find.text('Not enabled'), findsNothing);
  });

  testWidgets('a long model name fits a narrow phone with large text', (
    tester,
  ) async {
    final fixture = YouFixture.bandOff()
      ..ai.value = aiConfigured(model: 'a-model-with-quite-a-long-name');
    final controller = fixture.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 760);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          Padding(
            padding: const EdgeInsets.all(TdSize.sp16),
            child: YouMenuCard(controller: controller),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.text('a-model-with-quite-a-long-name'), findsOneWidget);
  });

  testWidgets('loaded draws every card and today\'s scores', (tester) async {
    final controller = await _pump(tester, YouFixture.loaded());

    expect(controller.pageState, YouPageState.bandForwarding);
    expect(find.widgetWithText(TdTopBar, 'You'), findsOneWidget);
    expect(find.text('Anshu'), findsOneWidget);
    expect(find.text('34 \u00b7 178 cm \u00b7 72 kg'), findsOneWidget);
    expect(find.text('78'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text('RECOVERY'), findsNWidgets(2));
    expect(find.text('SLEEP'), findsOneWidget);
    expect(_scoreBars, findsNothing);
    expect(find.text('38\u201348'), findsOneWidget);
    expect(find.text('53\u201358'), findsOneWidget);
    expect(find.text('13.6\u201315'), findsOneWidget);
    expect(find.text('\u00b10.3'), findsOneWidget);
    expect(find.text('8h 52m'), findsOneWidget);
    expect(find.text('86%'), findsOneWidget);
    expect(find.text('91'), findsOneWidget);
    expect(find.text('Peak \u00b7 28 Nov'), findsOneWidget);
    expect(find.text('18.6'), findsOneWidget);
    expect(find.text('21 Nov'), findsOneWidget);
    expect(find.text('Active 24/30'), findsOneWidget);
    expect(find.text('Steps 271k'), findsOneWidget);
    expect(find.text('Goals'), findsOneWidget);
    expect(find.text('Habit Age'), findsOneWidget);
    expect(find.text('Helio strap ..A3F2'), findsOneWidget);
    expect(find.text('Forwarding'), findsOneWidget);
    expect(find.text('Saved'), findsOneWidget);
    expect(find.text('84%'), findsNWidgets(2));
    expect(find.text('last read'), findsOneWidget);
    expect(find.text('Diagnostics'), findsOneWidget);
    expect(find.text('Logs'), findsOneWidget);
    expect(find.text('About'), findsOneWidget);
  });

  testWidgets('a linked strap reads battery, not the last read one', (
    tester,
  ) async {
    await _pump(
      tester,
      YouFixture(
        session: const BandSessionSnapshot(linkState: BandLinkState.connected),
      ),
    );

    expect(find.text('battery'), findsOneWidget);
    expect(find.text('last read'), findsNothing);
  });

  testWidgets('a refused key is not shown as saved', (tester) async {
    await _pump(tester, YouFixture(keyRejected: true));

    expect(find.text('Rejected'), findsOneWidget);
    expect(find.text('Saved'), findsNothing);
  });

  testWidgets('a key that could not be read is not shown as missing', (
    tester,
  ) async {
    await _pump(tester, YouFixture(deviceFails: true));

    expect(find.text('Not loaded'), findsWidgets);
    expect(find.text('Required'), findsNothing);
  });

  testWidgets('every settings row is 48 dp high', (tester) async {
    await _pump(tester, YouFixture.loaded());

    for (final label in ['Band alerts', 'Server', 'Auth key', 'About']) {
      final row = find.ancestor(
        of: find.text(label),
        matching: find.byType(TdListRow),
      );
      expect(tester.getSize(row).height, TdTap.minReach, reason: label);
    }
  });

  testWidgets('a short page fills the screen and pins the tab bar', (
    tester,
  ) async {
    YouFixture.profileEmpty().put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 1000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.fromSize(
          size: const Size(360, 1000),
          child: themed(TdMode.light, TdDayState.on, const YouView()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      tester.getSize(find.byType(ColoredBox).first),
      const Size(360, 1000),
    );
    expect(tester.getBottomLeft(find.byType(TdTabBar)).dy, 1000 - 16);
  });

  testWidgets('profile empty draws the add entry and no scores', (
    tester,
  ) async {
    final controller = await _pump(tester, YouFixture.profileEmpty());

    expect(controller.pageState, YouPageState.profileEmpty);
    expect(find.text('Your profile'), findsOneWidget);
    expect(find.text('Add details to start'), findsOneWidget);
    expect(find.text('Add'), findsOneWidget);
    expect(find.text('Anshu'), findsNothing);
    expect(find.text('78'), findsNothing);
    expect(find.text('SLEEP'), findsNothing);
    expect(find.text('RECOVERY'), findsOneWidget);
  });

  testWidgets('scores missing draws a bar in place of each score', (
    tester,
  ) async {
    final controller = await _pump(tester, YouFixture.scoresMissing());

    expect(controller.pageState, YouPageState.scoresMissing);
    expect(find.text('Anshu'), findsOneWidget);
    expect(find.text('RECOVERY'), findsNWidgets(2));
    expect(find.text('SLEEP'), findsOneWidget);
    expect(find.text('78'), findsNothing);
    expect(_scoreBars, findsNWidgets(2));
    expect(find.text('8h 52m'), findsOneWidget);
  });

  testWidgets('no records draws the empty card in place of the tiles', (
    tester,
  ) async {
    final controller = await _pump(tester, YouFixture.noRecords());

    expect(controller.pageState, YouPageState.noRecords);
    expect(find.text('No records yet'), findsOneWidget);
    expect(find.text('Keep wearing the strap'), findsOneWidget);
    expect(find.text('BEST SLEEP'), findsNothing);
    expect(find.text('Steps 271k'), findsNothing);
    expect(find.text('Anshu'), findsOneWidget);
  });

  testWidgets('records loading draws the skeleton card and its line', (
    tester,
  ) async {
    final controller = await _pump(tester, YouFixture.recordsLoading());

    expect(controller.pageState, YouPageState.recordsLoading);
    expect(find.text('Loading records'), findsOneWidget);
    expect(find.text('BEST SLEEP'), findsNothing);
    expect(find.text('No records yet'), findsNothing);
    expect(find.text('Anshu'), findsOneWidget);
  });

  testWidgets('records error draws the retry entry and reads again', (
    tester,
  ) async {
    final fixture = YouFixture.recordsError();
    final controller = await _pump(tester, fixture);

    expect(controller.pageState, YouPageState.recordsError);
    expect(find.text('Records unavailable'), findsOneWidget);
    expect(find.text('Cloud did not answer'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    verify(
      () => fixture.mocks.metrics.fetchRange(
        from: shiftDayKey(youTodayKey, -(YouController.recordDays - 1)),
        to: youTodayKey,
      ),
    ).called(1);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(controller.pageState, YouPageState.recordsError);
    // mocktail counts each call once, so the retry is the one new call.
    verify(
      () => fixture.mocks.metrics.fetchRange(
        from: shiftDayKey(youTodayKey, -(YouController.recordDays - 1)),
        to: youTodayKey,
      ),
    ).called(1);
  });

  testWidgets('band off draws the off status and no banner', (tester) async {
    final controller = await _pump(tester, YouFixture.bandOff());

    expect(controller.pageState, YouPageState.bandOff);
    expect(find.text('Off'), findsOneWidget);
    expect(find.byType(TdBanner), findsNothing);
    expect(find.text('Alerts need setup'), findsNothing);
  });

  testWidgets('band setup draws the alerts banner and the status row', (
    tester,
  ) async {
    final controller = await _pump(tester, YouFixture.bandSetup());

    expect(controller.pageState, YouPageState.bandSetup);
    expect(find.text('Alerts need setup'), findsOneWidget);
    expect(find.text('Grant notification access'), findsOneWidget);
    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Setup required'), findsOneWidget);
    expect(find.text('Forwarding'), findsNothing);
  });

  testWidgets('Open on the alerts banner goes to Band alerts', (tester) async {
    YouFixture.bandSetup().put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const YouView(),
        getPages: [
          GetPage<void>(
            name: Routes.bandAlerts,
            page: () => const Text('band alerts page'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.text('band alerts page'), findsOneWidget);
  });

  testWidgets('band forwarding draws the forwarding status and no banner', (
    tester,
  ) async {
    final controller = await _pump(tester, YouFixture.bandForwarding());

    expect(controller.pageState, YouPageState.bandForwarding);
    expect(find.byType(TdBanner), findsNothing);
    expect(find.text('Forwarding'), findsOneWidget);
  });

  testWidgets('band disconnected draws the away status and no banner', (
    tester,
  ) async {
    final controller = await _pump(tester, YouFixture.bandDisconnected());

    expect(controller.pageState, YouPageState.bandDisconnected);
    expect(find.byType(TdBanner), findsNothing);
    expect(find.text('Disconnected'), findsOneWidget);
  });

  testWidgets('key missing draws the required pill in the auth row', (
    tester,
  ) async {
    final controller = await _pump(tester, YouFixture.keyMissing());

    expect(controller.pageState, YouPageState.keyMissing);
    expect(find.byType(TdBanner), findsNothing);
    expect(find.text('Saved'), findsNothing);
    expect(find.text('Required'), findsOneWidget);
    expect(find.text('Forwarding'), findsOneWidget);
  });

  testWidgets('dark theme draws the loaded page', (tester) async {
    await _pump(tester, YouFixture.loaded(), mode: TdMode.dark);

    expect(find.text('Anshu'), findsOneWidget);
    expect(find.text('Forwarding'), findsOneWidget);
    expect(find.text('Steps 271k'), findsOneWidget);
  });

  testWidgets('the auth key row opens the auth key page', (tester) async {
    final controller = YouFixture.loaded().put();
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(
            name: '/start',
            page: () => Scaffold(body: YouMenuCard(controller: controller)),
          ),
          GetPage<void>(
            name: Routes.authKey,
            page: () => const Text('auth key'),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(YouCopy.authKey));
    await tester.pumpAndSettle();

    expect(find.text('auth key'), findsOneWidget);
  });

  testWidgets('returning from the editor refreshes the weight on You', (
    tester,
  ) async {
    final fixture = YouFixture.loaded();
    fixture.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(name: '/start', page: () => const YouView()),
          GetPage<void>(name: Routes.profileEdit, page: () => const Scaffold()),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('72 kg'), findsOneWidget);
    await tester.tap(find.byIcon(TdIcons.pencil));
    await tester.pumpAndSettle();
    expect(Get.currentRoute, Routes.profileEdit);
    when(() => fixture.mocks.profile.fetchProfile()).thenAnswer(
      (_) async => const UserProfileDetails(name: 'Anshu', weightKg: 73),
    );
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(find.textContaining('73 kg'), findsOneWidget);
    expect(find.textContaining('72 kg'), findsNothing);
  });

  testWidgets('the goals pill opens the goals sheet', (tester) async {
    YouFixture.loaded().put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: '/start',
        getPages: [
          GetPage<void>(
            name: '/start',
            page: () => SizedBox.fromSize(
              size: const Size(360, 760),
              child: themed(TdMode.light, TdDayState.on, const YouView()),
            ),
          ),
          GetPage<void>(name: Routes.goals, page: () => const Text('goals')),
          GetPage<void>(name: Routes.strap, page: () => const Text('strap')),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Goals'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.goals);
    expect(find.text('goals'), findsOneWidget);

    Get.back<void>();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(YouStrapCard));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.strap);
  });

  testWidgets('saved copies draw the banner over the saved values', (
    tester,
  ) async {
    final fixture = YouFixture.offline();
    final controller = await _pump(tester, fixture);

    expect(controller.pageState, YouPageState.offline);
    expect(find.text(YouCopy.offlineTitle), findsOneWidget);
    expect(find.text(YouCopy.offlineSub), findsOneWidget);
    expect(find.text(YouCopy.retry), findsOneWidget);
    expect(find.text('Anshu'), findsOneWidget);
    expect(find.text('BASELINES'), findsOneWidget);

    fixture.connectivity.markNetworkReply();
    await tester.tap(find.text(YouCopy.retry));
    await tester.pumpAndSettle();

    expect(controller.pageState, YouPageState.bandForwarding);
    expect(find.text(YouCopy.offlineTitle), findsNothing);
  });

  testWidgets('a failed profile replaces only the profile card', (
    tester,
  ) async {
    final fixture = YouFixture.profileFailed();
    final controller = await _pump(tester, fixture);

    expect(controller.pageState, YouPageState.profileFailed);
    expect(find.text(YouCopy.profileCaption), findsOneWidget);
    expect(find.text(YouCopy.noProfile), findsOneWidget);
    expect(find.text(YouCopy.profileDidNotLoad), findsOneWidget);
    expect(find.text(YouCopy.tryAgain), findsOneWidget);
    expect(find.text('Anshu'), findsNothing);
    expect(find.byIcon(TdIcons.pencil), findsNothing);
    expect(find.text('BASELINES'), findsOneWidget);
    expect(find.text(YouCopy.records), findsOneWidget);
    expect(find.text(YouCopy.goals), findsOneWidget);
    expect(find.text(YouCopy.bandAlerts), findsOneWidget);

    when(
      () => fixture.mocks.profile.fetchProfile(),
    ).thenAnswer((_) async => youProfileDetails());
    await tester.tap(find.text(YouCopy.tryAgain));
    await tester.pumpAndSettle();

    expect(controller.profileFailed, isFalse);
    expect(find.text(YouCopy.profileDidNotLoad), findsNothing);
    expect(find.text('Anshu'), findsOneWidget);
  });
  testWidgets('a profile still loading is not offered to be added', (
    tester,
  ) async {
    final fixture = YouFixture.loaded();
    final controller = await _pump(tester, fixture);

    controller.profile.value = null;
    controller.profileStatus.value = LoadStatus.loading;
    await tester.pump();

    expect(find.text(YouCopy.addDetails), findsNothing);
    expect(find.text(YouCopy.add), findsNothing);
  });
}

