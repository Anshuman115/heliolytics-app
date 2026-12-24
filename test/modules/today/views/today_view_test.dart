// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/day_tone.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/models/check_in.dart';
import 'package:heliolytics/data/models/day_bundle.dart';
import 'package:heliolytics/data/models/day_metric.dart';
import 'package:heliolytics/data/models/deleted_sleep.dart';
import 'package:heliolytics/data/models/nudges.dart';
import 'package:heliolytics/data/models/today_layout.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/health/nudges_service.dart';
import 'package:heliolytics/data/services/strap/link/band_radio.dart';
import 'package:heliolytics/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/modules/live_glance/views/live_glance_hero.dart';
import 'package:heliolytics/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/modules/today/controllers/strap_alert_controller.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/today/views/strap_alert_copy.dart';
import 'package:heliolytics/modules/today/views/today_body_card.dart';
import 'package:heliolytics/modules/today/views/today_check_in_card.dart';
import 'package:heliolytics/modules/today/views/today_hero.dart';
import 'package:heliolytics/modules/today/views/today_parts.dart';
import 'package:heliolytics/modules/today/views/today_sleep_steps.dart';
import 'package:heliolytics/modules/today/views/today_strap_alert.dart';
import 'package:heliolytics/modules/today/views/today_stress_card.dart';
import 'package:heliolytics/data/models/edit_workout_request.dart';
import 'package:heliolytics/modules/today/views/today_copy.dart';
import 'package:heliolytics/modules/today/views/today_overlays.dart';
import 'package:heliolytics/modules/today/views/today_view.dart';
import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/models/sleep_day.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/today/views/your_week_card.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../live_glance/live_glance_test_support.dart';
import '../../../support/display_prefs.dart';
import '../../../support/getx_test_helpers.dart';
import '../today_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  TodayFixture fixture, {
  TdMode mode = TdMode.light,
  TdDayState dayState = TdDayState.on,
  VoidCallback? onOpenActivity,
  Size size = const Size(360, 760),
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: size,
        child: themed(
          mode,
          dayState,
          TodayView(onOpenActivity: onOpenActivity),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

class MockNudges extends Mock implements NudgesService {}

class MockCheckIns extends Mock implements CheckInsService {}

class MockPending extends Mock implements CheckInPendingStorage {}

Future<void> _systemBack(WidgetTester tester) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (_) {},
  );
  await tester.pumpAndSettle();
}

/// The pages the cards open, stubbed so a tap can be read back from the route.
final List<GetPage<void>> _routeTargets = [
  GetPage<void>(name: Routes.strap, page: () => const SizedBox()),
  GetPage<void>(name: Routes.allMetrics, page: () => const SizedBox()),
  GetPage<void>(name: Routes.dayPattern, page: () => const SizedBox()),
  GetPage<void>(name: Routes.recoveryPattern, page: () => const SizedBox()),
  GetPage<void>(name: Routes.bodyPattern, page: () => const SizedBox()),
  GetPage<void>(name: Routes.stressPattern, page: () => const SizedBox()),
  GetPage<void>(name: Routes.nightPattern, page: () => const SizedBox()),
  GetPage<void>(name: Routes.activityDayPattern, page: () => const SizedBox()),
  GetPage<void>(name: Routes.healthSteps, page: () => const SizedBox()),
  GetPage<void>(name: Routes.sleepDeleted, page: () => const SizedBox()),
  GetPage<void>(name: Routes.sleepPlan, page: () => const Text('plan page')),
  GetPage<void>(
    name: Routes.windDown,
    page: () => const Text('wind down page'),
  ),
];

Future<void> _pumpRouted(WidgetTester tester, TodayFixture fixture) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  Get.put(fixture.put());
  addTearDown(() => Get.delete<TodayController>(force: true));
  await tester.pumpWidget(
    GetMaterialApp(
      initialRoute: '/',
      getPages: [
        GetPage<void>(
          name: '/',
          page: () => SizedBox.fromSize(
            size: const Size(360, 760),
            child: themed(TdMode.light, TdDayState.on, const TodayView()),
          ),
        ),
        ..._routeTargets,
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() {
    registerFallbackValue(const DayBundle());
  });
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('the roomier supporting cards fit 360 px at 1.3x text', (
    tester,
  ) async {
    const size = Size(360, 760);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    Get.put(openPencilGoodMorning().put());
    addTearDown(() => Get.delete<TodayController>(force: true));
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: child!,
        ),
        home: SizedBox.fromSize(
          size: size,
          child: themed(TdMode.light, TdDayState.on, const TodayView()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SLEEP'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a Push day draws the good morning page', (tester) async {
    await _pump(tester, openPencilGoodMorning());

    expect(find.text('Mon 30 Nov'), findsOneWidget);
    expect(find.text('84%'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
    expect(find.text('84'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('you today'), findsOneWidget);
    expect(find.text('SLEEP'), findsOneWidget);
    expect(find.text('86'), findsOneWidget);
    expect(find.text('7h 46m'), findsOneWidget);
    expect(find.text('22:58 \u2013 06:44'), findsOneWidget);
    expect(find.text('STEPS'), findsOneWidget);
    expect(find.text('11,240'), findsOneWidget);
    expect(find.textContaining('TRIMP'), findsNothing);
    expect(find.text('BODY'), findsOneWidget);
    expect(find.text('All normal'), findsOneWidget);
    expect(find.text('52'), findsOneWidget);
    expect(find.text('97%'), findsOneWidget);
    expect(find.text('STRESS'), findsOneWidget);
    expect(find.text('Low \u00b7 32'), findsOneWidget);
    expect(find.text('DAY'), findsOneWidget);
    expect(find.text('2,480 kcal'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
    expect(find.text('07:10 \u00b7 6.1 km'), findsOneWidget);
    expect(find.text('42m'), findsOneWidget);
    expect(find.text('Walking'), findsOneWidget);
    expect(find.text('18:05 \u00b7 1.2 km'), findsOneWidget);
    expect(find.text('35m'), findsOneWidget);
  });

  testWidgets('each day dot says its day to a screen reader', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, openPencilGoodMorning());

    expect(find.bySemanticsLabel('Mon, Nov 30'), findsOneWidget);
    expect(find.bySemanticsLabel('Sun, Nov 29'), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('a Rest day draws the off morning page', (tester) async {
    await _pump(tester, openPencilOffMorning(), dayState: TdDayState.off);

    expect(find.text('61%'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    expect(find.text('Rest'), findsOneWidget);
    expect(find.text('woke 4\u00d7'), findsOneWidget);
    expect(find.text('2 off'), findsOneWidget);
    expect(find.text('31\u2193'), findsOneWidget);
    expect(find.text('62\u2191'), findsOneWidget);
    expect(find.text('+0.7'), findsOneWidget);
    expect(find.text('16.1'), findsOneWidget);
    expect(find.text('96%'), findsOneWidget);
    expect(find.text('6h 02m'), findsOneWidget);
    expect(find.text('58'), findsOneWidget);
    expect(find.text('00:48 \u2013 06:50'), findsOneWidget);
    expect(find.text('3,410'), findsOneWidget);
    expect(find.text('Med \u00b7 41'), findsOneWidget);
    expect(find.text('1,910 kcal'), findsOneWidget);
    expect(find.text('Walking'), findsOneWidget);
    expect(find.text('12:40'), findsOneWidget);
    expect(find.text('20m'), findsOneWidget);
  });

  testWidgets('a Train day draws the moderate page', (tester) async {
    await _pump(tester, openPencilModerate());

    expect(find.text('72'), findsOneWidget);
    expect(find.text('Train'), findsOneWidget);
    expect(find.text('steady'), findsOneWidget);
    expect(find.text('All normal'), findsOneWidget);
    expect(find.text('Low \u00b7 37'), findsOneWidget);
    expect(find.text('Ride'), findsOneWidget);
    expect(find.text('17:20 \u00b7 12 km'), findsOneWidget);
    expect(find.text('48m'), findsOneWidget);
    expect(find.text('08:05'), findsOneWidget);
    expect(find.text('22m'), findsOneWidget);
  });

  testWidgets('a quiet request draws the loading skeletons', (tester) async {
    final fixture = TodayFixture()..pending = true;
    await _pump(tester, fixture);

    expect(find.text('Mon 30 Nov'), findsOneWidget);
    expect(find.text('\u2026'), findsOneWidget);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
    expect(find.text('syncing'), findsOneWidget);
    expect(find.text('SLEEP'), findsNothing);
    expect(find.text('STEPS'), findsNothing);
    expect(find.text('BODY'), findsOneWidget);
    expect(find.text('Loading'), findsOneWidget);
    expect(find.text('STRESS'), findsNothing);
    expect(find.text('DAY'), findsNothing);
    expect(find.text('All normal'), findsNothing);
  });

  testWidgets('the loading frame fits a short screen under the sync strip', (
    tester,
  ) async {
    final fixture = TodayFixture()
      ..pending = true
      ..syncRun = Rx(
        const SyncRunSnapshot(phase: SyncPhase.fetching, progressPct: 0),
      );
    await _pump(tester, fixture, size: const Size(360, 700));

    expect(find.text('Syncing strap \u00b7 0%'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a long read names the kind, its place and the pages', (
    tester,
  ) async {
    final fixture = TodayFixture()
      ..pending = true
      ..syncRun = Rx(
        const SyncRunSnapshot(
          phase: SyncPhase.fetching,
          progressPct: 14,
          kind: SyncKind.workouts,
          kindPosition: 3,
          kindTotal: 16,
          pages: 12,
          bytes: 1153433,
        ),
      );
    await _pump(tester, fixture, size: const Size(360, 700));

    expect(
      find.text('Reading workouts \u00b7 3 of 16 \u00b7 12 pages'),
      findsOneWidget,
    );
    expect(find.textContaining('14%'), findsNothing);
  });

  testWidgets('a failed load draws the error and last good day cards', (
    tester,
  ) async {
    await _pump(tester, openPencilFailedToLoad());

    expect(find.text('Offline'), findsOneWidget);
    expect(find.text("Couldn't load today"), findsOneWidget);
    expect(find.text('Check your connection.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('WAITING FOR SYNC'), findsOneWidget);
    expect(find.text('2 days'), findsOneWidget);
    expect(find.text('Last good day'), findsOneWidget);
    expect(find.text('Sat 28'), findsOneWidget);
    expect(find.text('RECOVERY'), findsNothing);
    expect(find.text('STRESS'), findsNothing);
  });

  testWidgets('a refused key says so instead of offline', (tester) async {
    await _pump(
      tester,
      openPencilFailedToLoad()..failureType = ApiFailureType.unauthorized,
    );

    expect(find.text('Sign in'), findsNWidgets(2));
    expect(find.text('Offline'), findsNothing);
    expect(find.text('Sign in to your server again.'), findsOneWidget);
    expect(find.text('Check your connection.'), findsNothing);
  });

  testWidgets('the empty day Add asks the shell for the activity tab', (
    tester,
  ) async {
    var opened = false;
    await _pump(
      tester,
      openPencilNoActivities(),
      onOpenActivity: () => opened = true,
      size: const Size(360, 900),
    );

    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();

    expect(opened, isTrue);
  });

  testWidgets('a saved copy shows Offline in the top bar', (tester) async {
    await _pump(tester, openPencilGoodMorning()..offline = true);

    expect(find.text('Offline'), findsNWidgets(2));
    expect(find.text('84%'), findsNothing);
    expect(find.text('84'), findsOneWidget);

    final dot = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(TdTopBar),
            matching: find.byType(Container),
          ),
        )
        .firstWhere(
          (widget) =>
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
        );
    final td = tester.element(find.byType(TodayView)).td;
    expect((dot.decoration! as BoxDecoration).color, td.ink);
    final status = tester.widget<Text>(
      find.descendant(
        of: find.byType(TdTopBar),
        matching: find.text('Offline'),
      ),
    );
    expect(status.style?.color, td.acx);
  });

  testWidgets('Bluetooth off replaces the battery chip with a warning dot', (
    tester,
  ) async {
    await _pump(
      tester,
      openPencilGoodMorning()..bluetooth = BandRadioState.off,
    );

    expect(find.text('Bluetooth off'), findsOneWidget);
    expect(find.text('84%'), findsNothing);
    final dot = tester
        .widgetList<Container>(
          find.descendant(
            of: find.byType(TdTopBar),
            matching: find.byType(Container),
          ),
        )
        .firstWhere(
          (widget) =>
              widget.decoration is BoxDecoration &&
              (widget.decoration! as BoxDecoration).shape == BoxShape.circle,
        );
    final warning = TdColors.of(TdMode.light, TdDayState.off).ac;
    expect((dot.decoration! as BoxDecoration).color, warning);
  });

  testWidgets('the countdown is to the wind down', (tester) async {
    await _pump(tester, openPencilEveningWindDownSoon());

    expect(find.text('WIND DOWN'), findsOneWidget);
    expect(find.text('35'), findsOneWidget);
    expect(find.text('min'), findsOneWidget);
    expect(find.text('to wind down'), findsOneWidget);
    expect(find.text('Lights out 22:45'), findsOneWidget);
    expect(find.text('wind down'), findsOneWidget);
    expect(find.text('STRESS TODAY'), findsOneWidget);
    expect(find.text('18 \u00b7 calm'), findsOneWidget);
    expect(find.text('TODAY'), findsOneWidget);
    expect(find.text('2 activities'), findsOneWidget);
    expect(find.text('LAST NIGHT'), findsOneWidget);
    expect(find.text('95% efficient'), findsOneWidget);
  });

  testWidgets('lights out draws the wind down now and the debt', (
    tester,
  ) async {
    await _pump(tester, openPencilEveningWindDownNow());

    expect(find.text('Wind down'), findsOneWidget);
    expect(find.text('Now'), findsOneWidget);
    expect(find.text('Lights out now'), findsOneWidget);
    expect(find.text('debt pending'), findsNothing);
    expect(find.text('SLEEP DEBT'), findsOneWidget);
    expect(find.text('Off'), findsOneWidget);
    expect(find.text('1h 55m'), findsOneWidget);
    expect(find.text('behind'), findsOneWidget);
    expect(find.text('Sleep 6h 02m \u00b7 woke 4\u00d7'), findsOneWidget);
    expect(find.text('00:48 \u2013 06:50'), findsOneWidget);
    expect(find.text('catch up'), findsOneWidget);
    expect(find.text('1 activity'), findsOneWidget);
    expect(find.text('LAST NIGHT'), findsNothing);
  });

  testWidgets('the evening loading frame draws its skeleton and plan entry', (
    tester,
  ) async {
    await _pump(tester, openPencilEveningLoading());

    expect(find.text('EVENING'), findsOneWidget);
    expect(find.text('Getting tonight ready'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('84%'), findsOneWidget);
    expect(find.text('RECOVERY'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('\u2026'), findsNothing);
  });

  testWidgets('the evening failed frame notices and retries', (tester) async {
    final fixture = openPencilEveningFailedToLoad();
    await _pump(tester, fixture);

    expect(find.text('Evening unavailable'), findsOneWidget);
    expect(find.text('Could not load your day.'), findsOneWidget);
    expect(find.text('No evening data'), findsOneWidget);
    expect(find.text('Try loading your day again.'), findsOneWidget);
    expect(find.text("Couldn't load today"), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    verify(() => fixture.metrics.fetchDay(any())).called(2);
  });

  testWidgets('the evening no-data frame offers the plan', (tester) async {
    await _pump(tester, openPencilEveningNoData());

    expect(find.text('EVENING'), findsOneWidget);
    expect(find.text('Quiet tonight'), findsOneWidget);
    expect(find.text('No day data yet.'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('No data yet'), findsNothing);
    expect(find.text('Sync now'), findsOneWidget);
  });

  testWidgets('the evening offline frame shows the saved plan', (tester) async {
    await _pump(tester, openPencilEveningOffline());

    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Last plan on this phone.'), findsOneWidget);
    expect(find.text('Plan'), findsOneWidget);
    expect(find.text('Saved plan'), findsOneWidget);
    expect(find.text('Lights out \u00b7 22:45'), findsOneWidget);
    expect(find.text('Showing your saved day.'), findsNothing);
    expect(find.text('84%'), findsOneWidget);
  });

  testWidgets('the evening plan pill opens the sleep plan', (tester) async {
    await _pumpRouted(tester, openPencilEveningWindDownSoon());

    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();

    expect(find.text('plan page'), findsOneWidget);
  });

  testWidgets('the empty evening plan entry opens the sleep plan', (
    tester,
  ) async {
    await _pumpRouted(tester, openPencilEveningNoData());

    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();

    expect(find.text('plan page'), findsOneWidget);
  });

  testWidgets('the evening skeleton plan entry opens the sleep plan', (
    tester,
  ) async {
    await _pumpRouted(tester, openPencilEveningLoading());

    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();

    expect(find.text('plan page'), findsOneWidget);
  });

  testWidgets('the offline plan action opens the sleep plan', (tester) async {
    await _pumpRouted(tester, openPencilEveningOffline());

    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();

    expect(find.text('plan page'), findsOneWidget);
  });

  testWidgets('a low strap draws the battery notice over the day', (
    tester,
  ) async {
    await _pump(tester, openPencilBatteryLow());

    expect(find.text('Battery low'), findsOneWidget);
    expect(find.text('15% on the strap.'), findsOneWidget);
    expect(find.text('Battery'), findsOneWidget);
    expect(find.text('15%'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
  });

  testWidgets('the offline notice retries the load', (tester) async {
    final fixture = openPencilOffline();
    await _pump(tester, fixture);

    expect(find.text('Offline'), findsNWidgets(2));
    expect(find.text('Showing your saved day.'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    verify(() => fixture.metrics.fetchDay(any())).called(2);
  });

  testWidgets('an empty day draws the sync card and its preview', (
    tester,
  ) async {
    await _pump(tester, openPencilNoData());

    expect(find.text('Mon 30 Nov'), findsOneWidget);
    expect(find.text('—'), findsOneWidget);
    expect(find.text('no data'), findsOneWidget);
    expect(find.text('No data yet'), findsOneWidget);
    expect(find.text('Sync to fill this day.'), findsOneWidget);
    expect(find.text('Sync now'), findsOneWidget);
    expect(find.text('AFTER SYNC'), findsOneWidget);
    expect(find.text('3 cards'), findsOneWidget);
    expect(find.text('Sleep'), findsOneWidget);
    expect(find.text('Recovery'), findsOneWidget);
    expect(find.text('Body'), findsOneWidget);
    expect(find.text('RECOVERY'), findsOneWidget);
    expect(find.text('SLEEP'), findsNothing);
  });

  testWidgets('a learning baseline draws the nights and the chip', (
    tester,
  ) async {
    await _pump(tester, openPencilBaselineLearning());

    expect(find.text('3 of 14'), findsOneWidget);
    expect(find.text('Learning'), findsOneWidget);
    expect(find.text('Calibrating'), findsOneWidget);
    expect(find.text('Baseline · 14 nights'), findsOneWidget);
    expect(find.text('learning you'), findsOneWidget);
    expect(find.text('SLEEP'), findsOneWidget);
    expect(find.text('STRESS'), findsOneWidget);
  });

  testWidgets('a withheld score draws the placeholder and the chip', (
    tester,
  ) async {
    await _pump(tester, openPencilNoReadiness());

    expect(find.text('Today'), findsOneWidget);
    expect(find.text('No score'), findsOneWidget);
    expect(find.text('no score'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
    expect(find.text('SLEEP'), findsOneWidget);
    expect(find.text('STRESS'), findsOneWidget);
    expect(find.text('Low · 32'), findsOneWidget);
  });

  testWidgets('the dark mode draws the same page', (tester) async {
    await _pump(tester, openPencilGoodMorning(), mode: TdMode.dark);

    expect(find.text('84'), findsOneWidget);
    expect(find.text('Push'), findsOneWidget);
    expect(find.text('All normal'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);
    expect(find.text('Fair'), findsOneWidget);
    expect(find.text('Low'), findsOneWidget);
  });

  testWidgets('before 05:00 a missing night is not yet, not unworn', (
    tester,
  ) async {
    await _pump(tester, openPencilNoSleep()..now = istAt(2, 50));

    expect(find.text('Not yet'), findsOneWidget);
    expect(find.text('Shows after you wake'), findsOneWidget);
    expect(find.text('No sleep'), findsNothing);
  });

  testWidgets('after 05:00 with no sync since, the night is not yet', (
    tester,
  ) async {
    await _pump(
      tester,
      openPencilNoSleep()
        ..now = istAt(9, 40)
        ..lastSyncedAt = istAt(2, 30),
    );

    expect(find.text('Not yet'), findsOneWidget);
    expect(find.text('No sleep'), findsNothing);
  });

  testWidgets('a night without a session says so on the sleep card', (
    tester,
  ) async {
    await _pump(tester, openPencilNoSleep());

    expect(find.text('\u2014'), findsOneWidget);
    expect(find.text('No sleep'), findsOneWidget);
    expect(find.text('No session'), findsOneWidget);
    expect(find.text('7h 46m'), findsNothing);
    expect(find.text('22:58 \u2013 06:44'), findsNothing);
    expect(find.text('no night'), findsOneWidget);
  });

  testWidgets('a day with only a nap does not say the strap was off', (
    tester,
  ) async {
    final nap = defaultSleep().main!;
    await _pump(
      tester,
      openPencilNoSleep()..sleep = SleepDay(dayKey: todayKey, naps: [nap]),
    );

    expect(find.text('No night sleep'), findsOneWidget);
    expect(find.text('No sleep'), findsNothing);
  });

  for (final (name, fixture) in [
    ('with activities', openPencilGoodMorning),
    ('without activities', openPencilNoActivities),
  ]) {
    testWidgets('Start opens the sport chooser $name at large text', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      tester.platformDispatcher.textScaleFactorTestValue = 1.3;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      Get.put(fixture().put());
      addTearDown(() => Get.delete<TodayController>(force: true));
      await tester.pumpWidget(
        GetMaterialApp(
          getPages: [
            GetPage<void>(
              name: Routes.workoutSportChooser,
              page: () => const Text('chooser'),
            ),
          ],
          home: themed(TdMode.light, TdDayState.on, const TodayView()),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Start'));
      await tester.pumpAndSettle();

      expect(find.text('chooser'), findsOneWidget);
    });
  }

  testWidgets('a past day has no Start', (tester) async {
    await _pump(tester, openPencilPastDay());

    expect(find.text('Start'), findsNothing);
  });

  testWidgets('Start goes while a workout runs and returns when it ends', (
    tester,
  ) async {
    final fixture = openPencilGoodMorning();
    await _pump(tester, fixture);
    expect(find.text('Start'), findsOneWidget);

    fixture.recording.value = glanceRecording();
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsNothing);

    fixture.recording.value = null;
    await tester.pumpAndSettle();
    expect(find.text('Start'), findsOneWidget);
  });

  for (final (detection, line) in [
    (false, 'Auto-detect is off'),
    (null, null),
  ]) {
    testWidgets('an empty day says detection is $detection', (tester) async {
      await _pump(tester, openPencilNoActivities()..autoDetect = detection);

      expect(find.text('No activities'), findsOneWidget);
      expect(
        find.textContaining('Auto-detect'),
        line == null ? findsNothing : findsOneWidget,
      );
      if (line != null) expect(find.text(line), findsOneWidget);
    });
  }

  testWidgets('a day without a workout offers to add one', (tester) async {
    await _pump(tester, openPencilNoActivities(), onOpenActivity: () {});

    expect(find.text('DAY'), findsOneWidget);
    expect(find.text('No activities'), findsOneWidget);
    expect(find.text('Auto-detect is on'), findsOneWidget);
    expect(find.text('Add'), findsOneWidget);
    expect(find.text('Running'), findsNothing);
    expect(find.text('2,480 kcal'), findsOneWidget);
  });

  testWidgets('missing overnight readings are counted on the hero and body', (
    tester,
  ) async {
    await _pump(tester, openPencilPartialSignals());

    expect(find.text('3 signals'), findsOneWidget);
    expect(find.text('74'), findsOneWidget);
    expect(find.text('Train'), findsOneWidget);
    expect(find.text('2 missing'), findsOneWidget);
    expect(find.text('HRV'), findsOneWidget);
    expect(find.text('SpO2'), findsOneWidget);
    expect(find.text('57'), findsOneWidget);
    expect(find.text('14.8'), findsOneWidget);
    expect(find.text('\u2014'), findsNWidgets(2));
  });

  testWidgets('a stale day says how old it is and drops the stress strip', (
    tester,
  ) async {
    await _pump(tester, openPencilStale());

    expect(find.text('2d ago'), findsOneWidget);
    expect(find.text('Not synced 2 days'), findsOneWidget);
    expect(find.text('Showing Sat 28'), findsOneWidget);
    expect(find.text('Sync'), findsOneWidget);
    expect(find.text('Stale'), findsOneWidget);
    expect(find.text('stale'), findsOneWidget);
    expect(find.text('STRESS'), findsNothing);
    expect(find.text('Low \u00b7 32'), findsNothing);
    expect(find.text('HRV'), findsOneWidget);
    expect(find.text('49'), findsOneWidget);
    expect(find.text('Sat 28'), findsWidgets);
  });

  testWidgets('a past day offers a way back to today and says ACTIVITIES', (
    tester,
  ) async {
    await _pump(tester, openPencilPastDay());

    expect(find.text('Sat 28 Nov'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.text('ACTIVITIES'), findsOneWidget);
    expect(find.text('2,240 kcal'), findsOneWidget);
    expect(find.text('07:40 \u00b7 6.0 km'), findsOneWidget);
    expect(find.text('18:30'), findsOneWidget);
    expect(find.textContaining('5.2 km'), findsNothing);

    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();

    expect(find.text('Mon 30 Nov'), findsOneWidget);
  });

  testWidgets('a past day redraws its body card when the read lands', (
    tester,
  ) async {
    await _pump(tester, openPencilPastDay());
    final controller = Get.find<TodayController>();
    expect(find.byType(TodayBodySkeleton), findsNothing);

    // The page's own Obx does not read the body status on a past day, so
    // only the card's own subscription can redraw it.
    controller.bodyStatus.value = TodayBodyStatus.loading;
    await tester.pump();
    expect(find.byType(TodayBodySkeleton), findsOneWidget);

    controller.bodyStatus.value = TodayBodyStatus.ready;
    await tester.pump();
    expect(find.byType(TodayBodySkeleton), findsNothing);
  });

  testWidgets('a 12 h and imperial choice redraws the past day rows', (
    tester,
  ) async {
    await chooseDisplayPrefs(units: 'imperial', timeFormat: '12h');
    await _pump(tester, openPencilPastDay());

    expect(find.text('7:40 am \u00b7 3.7 mi'), findsOneWidget);
    expect(find.text('6:30 pm'), findsOneWidget);
    expect(find.text('07:40 \u00b7 6.0 km'), findsNothing);
  });

  testWidgets('a Sunday week start leads the calendar sheet with Sunday', (
    tester,
  ) async {
    await chooseDisplayPrefs(weekStart: 'sunday');
    await _pump(tester, openPencilCalendarSheet());

    final initials = find
        .descendant(
          of: find.byType(TodayCalendarSheet),
          matching: find.byType(Text),
        )
        .evaluate()
        .map((element) => element.widget as Text)
        .where((text) => RegExp(r'^[A-Z]$').hasMatch(text.data ?? ''))
        .toList();
    initials.sort(
      (a, b) => tester
          .getCenter(find.byWidget(a))
          .dx
          .compareTo(tester.getCenter(find.byWidget(b)).dx),
    );

    expect(
      [for (final text in initials) text.data],
      ['S', 'M', 'T', 'W', 'T', 'F', 'S'],
    );
  });

  testWidgets('the calendar sheet closes with Done', (tester) async {
    await _pump(tester, openPencilCalendarSheet());

    expect(find.text('December 2026'), findsOneWidget);
    expect(find.text('31'), findsOneWidget);
    expect(find.text('Future days disabled'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.text('December 2026'), findsNothing);
    expect(find.text('Future days disabled'), findsNothing);
  });

  testWidgets('the Bluetooth dialog closes with Later', (tester) async {
    await _pump(tester, openPencilBluetoothOff());

    expect(find.text('Bluetooth is off'), findsOneWidget);
    expect(find.text('Turn on Bluetooth to sync.'), findsOneWidget);
    expect(find.text('Turn on'), findsOneWidget);

    await tester.tap(find.text('Later'));
    await tester.pumpAndSettle();

    expect(find.text('Bluetooth is off'), findsNothing);
  });

  testWidgets('the system back closes the calendar sheet', (tester) async {
    await _pump(tester, openPencilCalendarSheet());

    expect(find.text('December 2026'), findsOneWidget);

    await _systemBack(tester);

    expect(find.text('December 2026'), findsNothing);
    expect(find.text('Future days disabled'), findsNothing);
  });

  testWidgets('the system back closes the Bluetooth dialog', (tester) async {
    await _pump(tester, openPencilBluetoothOff());

    expect(find.text('Bluetooth is off'), findsOneWidget);

    await _systemBack(tester);

    expect(find.text('Bluetooth is off'), findsNothing);
  });

  testWidgets('the body card shows its own skeleton while it loads', (
    tester,
  ) async {
    await _pump(tester, openPencilBodyLoading());

    expect(find.text('BODY'), findsOneWidget);
    expect(find.text('Loading'), findsOneWidget);
    expect(find.text('All normal'), findsNothing);
    expect(find.text('HRV'), findsNothing);
    expect(find.text('STRESS'), findsOneWidget);
    expect(find.text('Running'), findsOneWidget);
  });

  testWidgets('a failed body section offers a retry', (tester) async {
    await _pump(tester, openPencilBodyError());

    expect(find.text('BODY'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text("Couldn't load body"), findsOneWidget);
    expect(find.text('All normal'), findsNothing);
    expect(find.text('HRV'), findsNothing);
    expect(find.text('STRESS'), findsOneWidget);
  });

  testWidgets('the sleep debt reminder chip opens the wind down page', (
    tester,
  ) async {
    await _pumpRouted(tester, openPencilEveningWindDownNow());

    await tester.tap(find.text('Off'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.windDown);
  });

  testWidgets('the low battery notice opens the strap page', (tester) async {
    await _pumpRouted(tester, openPencilBatteryLow());

    await tester.tap(find.text('Battery'));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.strap);
  });

  testWidgets('the recovery hero opens the page for the shown day', (
    tester,
  ) async {
    await _pumpRouted(tester, openPencilPastDay());

    await tester.tap(find.text(TodayCopy.recovery));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.recovery(savedKey));
  });

  testWidgets('a dot tap opens that day', (tester) async {
    await _pumpRouted(tester, openPencilGoodMorning());

    await tester.tap(find.byType(TdDot).first);
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.day(shiftDayKey(todayKey, -28)));
  });

  testWidgets('a dot long press opens the calendar sheet', (tester) async {
    final fixture = openPencilGoodMorning();
    await _pumpRouted(tester, fixture);

    await tester.longPress(find.byType(TdDot).first);
    await tester.pumpAndSettle();

    expect(fixture.controller.state, TodayPageState.calendarSheet);
    expect(find.text(TodayCopy.futureDaysDisabled), findsOneWidget);
  });

  testWidgets('the body card opens the page for the shown day', (tester) async {
    await _pumpRouted(tester, openPencilGoodMorning());

    await tester.ensureVisible(find.byType(TodayBodyCard));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TodayBodyCard));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.body(todayKey));
  });

  testWidgets('the ‹ arrow shows the day before; › is inert on today', (
    tester,
  ) async {
    await _pump(tester, openPencilGoodMorning());
    final controller = Get.find<TodayController>();

    await tester.tap(find.byIcon(TdIcons.chevronRight).first);
    await tester.pumpAndSettle();
    expect(controller.isTodaySelected, isTrue);

    await tester.tap(find.byIcon(TdIcons.chevronLeft).first);
    await tester.pumpAndSettle();
    expect(controller.selectedDayKey.value, shiftDayKey(todayKey, -1));
  });

  testWidgets('the All metrics row after the cards opens All metrics', (
    tester,
  ) async {
    await _pumpRouted(tester, openPencilGoodMorning());

    final row = find.text('All metrics');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.allMetricsFor(todayKey));
  });

  testWidgets('All metrics opens on the past day the page shows', (
    tester,
  ) async {
    final past = shiftDayKey(todayKey, -3);
    await _pumpRouted(tester, openPencilGoodMorning()..initialDayKey = past);

    final row = find.text('All metrics');
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.allMetricsFor(past));
  });

  testWidgets('the sleep card opens the night page for the shown day', (
    tester,
  ) async {
    await _pumpRouted(tester, openPencilGoodMorning());

    await tester.ensureVisible(find.byType(TodaySleepSteps));
    await tester.pumpAndSettle();
    await tester.tap(
      find
          .descendant(
            of: find.byType(TodaySleepSteps),
            matching: find.byType(Text),
          )
          .first,
    );
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.night(todayKey));
  });

  testWidgets('the steps half opens the steps page, not the night', (
    tester,
  ) async {
    await _pumpRouted(tester, openPencilGoodMorning());

    await tester.ensureVisible(find.byType(TodaySleepSteps));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(TodaySleepSteps),
        matching: find.text(TodayCopy.stepsCaption),
      ),
    );
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.steps(todayKey));
  });

  testWidgets('a deleted night says so and opens the deleted sleep list', (
    tester,
  ) async {
    final fixture = openPencilNoSleep()
      ..deleted = DeletedSleepList(
        count: 1,
        items: [
          DeletedSleep(
            id: 'sleep-1',
            deletedAt: istAt(9, 0),
            restoreUntil: istAt(9, 0, month: 12, day: 7),
            dayKey: todayKey,
          ),
        ],
      );
    await _pumpRouted(tester, fixture);

    expect(find.text(TodayCopy.sleepDeleted), findsOneWidget);
    expect(find.text(TodayCopy.noSleep), findsNothing);
    expect(find.text(TodayCopy.noSession), findsNothing);

    await tester.ensureVisible(find.byType(TodaySleepSteps));
    await tester.pumpAndSettle();
    await tester.tap(find.text(TodayCopy.sleepDeleted));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.sleepDeleted);
  });

  testWidgets('a night with no data and nothing deleted opens the night', (
    tester,
  ) async {
    await _pumpRouted(tester, openPencilNoSleep());

    expect(find.text(TodayCopy.noSleep), findsOneWidget);
    expect(find.text(TodayCopy.sleepDeleted), findsNothing);

    await tester.ensureVisible(find.byType(TodaySleepSteps));
    await tester.pumpAndSettle();
    await tester.tap(find.text(TodayCopy.noSleep));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.night(todayKey));
  });

  testWidgets('the stress card opens the page for the shown day', (
    tester,
  ) async {
    await _pumpRouted(tester, openPencilGoodMorning());

    await tester.ensureVisible(find.byType(TodayStressCard));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TodayStressCard));
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.stress(todayKey));
  });

  testWidgets('an activity row opens the page for the shown day', (
    tester,
  ) async {
    await _pumpRouted(tester, openPencilGoodMorning());

    await tester.ensureVisible(find.byType(TodayActivityRow).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(TodayActivityRow).first);
    await tester.pumpAndSettle();

    expect(Get.currentRoute, Routes.activityDay(todayKey));
  });

  testWidgets('an activity row opens the page on that row\'s activity', (
    tester,
  ) async {
    await _pumpRouted(tester, openPencilGoodMorning());
    final rows = find.byType(TodayActivityRow);
    expect(rows, findsAtLeastNWidgets(2));
    final tapped = tester.widget<TodayActivityRow>(rows.last).activity;

    await tester.ensureVisible(rows.last);
    await tester.pumpAndSettle();
    await tester.tap(rows.last);
    await tester.pumpAndSettle();

    expect(Get.arguments, same(tapped));
  });

  testWidgets('pinned cards come first and hidden cards stay away', (
    tester,
  ) async {
    final fixture = openPencilGoodMorning()
      ..initialLayout = const TodayLayout(
        pinned: [TodayCardId.body],
        hidden: [TodayCardId.stress],
      );
    await _pump(tester, fixture);

    expect(find.text('All normal'), findsOneWidget);
    expect(find.text('STRESS'), findsNothing);
    expect(
      tester.getTopLeft(find.text('BODY')).dy,
      lessThan(tester.getTopLeft(find.text('SLEEP')).dy),
    );
  });

  testWidgets('pinned steps come first in the row with sleep', (tester) async {
    await _pump(
      tester,
      openPencilGoodMorning()
        ..initialLayout = const TodayLayout(pinned: [TodayCardId.load]),
    );
    final steps = tester.getTopLeft(find.text('STEPS'));
    final sleep = tester.getTopLeft(find.text('SLEEP'));
    expect(steps.dx, lessThan(sleep.dx));
    expect((steps.dy - sleep.dy).abs(), lessThan(8));
  });

  testWidgets('a card pinned between steps and sleep parts them', (
    tester,
  ) async {
    await _pump(
      tester,
      openPencilGoodMorning()
        ..initialLayout = const TodayLayout(
          pinned: [TodayCardId.load, TodayCardId.body],
        ),
    );
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('STEPS'), lessThan(top('BODY')));
    expect(top('BODY'), lessThan(top('SLEEP')));
  });

  /// One real pull on the page's scroll view, ended with a release.
  Future<void> pull(WidgetTester tester, TodayFixture fixture) async {
    final content = find.byType(SingleChildScrollView).first;
    final gesture = await tester.startGesture(tester.getCenter(content));
    for (var step = 0; step < 6; step++) {
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
    }
    expect(fixture.controller.pullArmed, isTrue);
    await gesture.up();
    await tester.pump();
  }

  testWidgets('a header swipe past the threshold moves one day', (
    tester,
  ) async {
    final fixture = TodayFixture();
    await _pump(tester, fixture);
    final controller = fixture.controller;
    final bar = find.byKey(const ValueKey('today-header-swipe'));
    final detector = tester.element(bar);
    final gesture = await tester.startGesture(tester.getCenter(bar));

    await gesture.moveBy(const Offset(24, 0));
    await tester.pump();
    final armed = controller.headerSwipe.value;
    expect(armed, greaterThan(0));

    await gesture.moveBy(const Offset(24, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(24, 0));
    await tester.pump();
    // Later moves still reach the recognizer the first one started.
    expect(controller.headerSwipe.value, greaterThan(armed));
    expect(tester.element(bar), same(detector));

    await gesture.up();
    await tester.pumpAndSettle();

    expect(controller.selectedDayKey.value, yesterdayKey);
  });

  testWidgets('a short header swipe moves no day', (tester) async {
    final fixture = TodayFixture();
    await _pump(tester, fixture);
    final controller = fixture.controller;
    final bar = find.byKey(const ValueKey('today-header-swipe'));
    final gesture = await tester.startGesture(tester.getCenter(bar));

    await gesture.moveBy(const Offset(10, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(10, 0));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    expect(controller.selectedDayKey.value, todayKey);
    expect(controller.headerSwipe.value, 0);
  });

  testWidgets('a slight drag shows nothing and a pull taken back is dropped', (
    tester,
  ) async {
    final fixture = TodayFixture();
    await _pump(tester, fixture, size: const Size(360, 420));
    final content = find.byType(SingleChildScrollView).first;
    final gesture = await tester.startGesture(tester.getCenter(content));
    await gesture.moveBy(const Offset(0, 30));
    await gesture.moveBy(const Offset(0, 30));
    await tester.pump();
    expect(find.text(TodayCopy.keepPulling), findsNothing);

    await gesture.moveBy(const Offset(0, 40));
    await tester.pump();
    expect(find.text(TodayCopy.keepPulling), findsOneWidget);
    expect(find.text(TodayCopy.releaseToSync), findsNothing);

    await gesture.moveBy(const Offset(0, 60));
    await tester.pump();
    expect(find.text(TodayCopy.releaseToSync), findsOneWidget);

    await gesture.moveBy(const Offset(0, -20));
    await tester.pump();
    expect(find.text(TodayCopy.releaseToSync), findsNothing);
    await gesture.up();
    await tester.pump();
    verifyNever(() => fixture.sync.manualSync());
  });

  testWidgets('two pull releases start one sync', (tester) async {
    final fixture = TodayFixture();
    final pending = Completer<SyncRunOutcome>();
    // A short window makes the day long enough to scroll, which the pull
    // needs so the page reports its overscroll.
    await _pump(tester, fixture, size: const Size(360, 420));
    when(() => fixture.sync.manualSync()).thenAnswer((_) => pending.future);

    await pull(tester, fixture);
    await pull(tester, fixture);
    await tester.pump();

    verify(() => fixture.sync.manualSync()).called(1);
  });

  testWidgets('a pull starts a sync when the day fits on the screen', (
    tester,
  ) async {
    final fixture = TodayFixture();
    final pending = Completer<SyncRunOutcome>();
    // A tall window: the day does not scroll, the pull must still work.
    await _pump(tester, fixture, size: const Size(360, 2000));
    when(() => fixture.sync.manualSync()).thenAnswer((_) => pending.future);

    await pull(tester, fixture);
    await tester.pump();

    verify(() => fixture.sync.manualSync()).called(1);
  });

  testWidgets('a pull release and a button tap start one sync', (tester) async {
    final fixture = openPencilStale();
    final pending = Completer<SyncRunOutcome>();
    await _pump(tester, fixture, size: const Size(360, 420));
    when(() => fixture.sync.manualSync()).thenAnswer((_) => pending.future);

    await pull(tester, fixture);
    await tester.tap(find.text(TodayCopy.sync));
    await tester.pump();

    verify(() => fixture.sync.manualSync()).called(1);
  });

  testWidgets('a sync that throws draws the failed banner', (tester) async {
    final fixture = TodayFixture();
    await _pump(tester, fixture);
    when(() => fixture.sync.manualSync()).thenThrow(StateError('strap gone'));

    await fixture.controller.syncNow();
    await tester.pump();

    expect(fixture.controller.syncFailed, TodaySyncFailure.other);
    expect(find.text(TodayCopy.couldNotSync), findsOneWidget);
  });

  group('kept day on failure', () {
    testWidgets('night-gated vitals keep their waiting cell', (tester) async {
      final fixture = TodayFixture()
        ..metric = ((key) => dayMetric(
          key,
          hrv: null,
          restingHr: null,
          temp: null,
          breath: null,
        ));
      await _pump(tester, fixture);

      expect(find.text('\u2014'), findsNWidgets(4));
      expect(find.text('97%'), findsOneWidget);
      expect(find.text('4 missing'), findsOneWidget);
      expect(find.text("Couldn't sync"), findsNothing);
      expect(find.text('RECOVERY'), findsOneWidget);
    });

    testWidgets('a cold offline restart draws the saved day', (tester) async {
      final fixture = TodayFixture()
        ..offline = true
        ..failing = true
        ..newestSaved = todayKey
        ..cachedBundles = {
          todayKey: DayBundle(
            day: dayMetric(todayKey),
            sleep: defaultSleep(),
            activities: defaultActivities(),
          ),
        };
      await _pump(tester, fixture);

      expect(find.text(TodayCopy.showingSavedDay), findsOneWidget);
      expect(find.text('52'), findsOneWidget);
      expect(find.text('54'), findsOneWidget);
      expect(find.text('7h 46m'), findsOneWidget);
      expect(find.text("Couldn't sync"), findsNothing);
    });

    testWidgets('a never-synced account draws the waiting body', (
      tester,
    ) async {
      final fixture = TodayFixture()
        ..noLastFetch = true
        ..metric = ((key) => DayMetric(dayKey: key))
        ..sleep = null
        ..activities = [];
      await _pump(tester, fixture);

      expect(find.text('On strap'), findsOneWidget);
      expect(find.text('Waiting'), findsOneWidget);
      expect(find.text('\u2014'), findsNWidgets(5));
      expect(find.text("Couldn't sync"), findsNothing);
    });

    testWidgets('the banner Retry runs the manual sync once', (tester) async {
      final fixture = openPencilSyncFailedKeptDay();
      await _pump(tester, fixture);
      clearInteractions(fixture.sync);
      expect(find.text(TodayCopy.retryAction), findsOneWidget);

      await tester.tap(find.text(TodayCopy.retryAction));
      await tester.pumpAndSettle();

      verify(() => fixture.sync.manualSync()).called(1);
      expect(find.text("Couldn't sync"), findsOneWidget);
      expect(find.text('52'), findsOneWidget);
    });
  });

  group('conditional cards', () {
    Future<void> pumpWithControllers(
      WidgetTester tester,
      TodayFixture fixture, {
      List<Nudge> alerts = const [],
      CheckIn? checkIn,
      bool checkInRegistered = true,
      bool strapAlertRegistered = true,
      bool editing = false,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      Get.put(fixture.put());
      addTearDown(() => Get.delete<TodayController>(force: true));
      if (strapAlertRegistered) {
        final nudges = MockNudges();
        when(
          () => nudges.fetchHealthDay(any(), allowFixture: false),
        ).thenAnswer((_) async => Nudges(items: alerts));
        Get.put<StrapAlertController>(
          StrapAlertController(
            nudges: nudges,
            notes: fixture.controller.dayNotes,
            selectedDay: fixture.controller.selectedDayKey,
          ),
        );
        addTearDown(() => Get.delete<StrapAlertController>(force: true));
      }
      if (checkInRegistered) {
        final service = MockCheckIns();
        final pending = MockPending();
        when(
          () => pending.read(),
        ).thenAnswer((_) async => const <String, int>{});
        when(() => pending.save(any(), any())).thenAnswer((_) async {});
        when(() => pending.clear(any())).thenAnswer((_) async {});
        when(
          () => service.fetchDay(any()),
        ).thenAnswer((_) async => checkIn ?? const CheckIn(dayKey: todayKey));
        Get.put<CheckInController>(
          CheckInController(
            service: service,
            connectivity: fixture.connectivity,
            pending: pending,
            now: () => fixture.now ?? fixedNow(),
          ),
        );
        addTearDown(() => Get.delete<CheckInController>(force: true));
      }
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox.fromSize(
            size: const Size(360, 760),
            child: themed(
              TdMode.light,
              TdDayState.on,
              TodayView(editing: editing),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    double top(WidgetTester tester, Finder finder) =>
        tester.getTopLeft(finder).dy;

    testWidgets('the check-in sits between the hero and the sleep card', (
      tester,
    ) async {
      final fixture = openPencilGoodMorning()..now = istAt(6, 52);
      await pumpWithControllers(tester, fixture);

      expect(find.byType(TodayCheckInCard), findsOneWidget);
      expect(
        top(tester, find.byType(TodayCheckInCard)),
        greaterThan(top(tester, find.byType(TodayHero))),
      );
      expect(
        top(tester, find.byType(TodayCheckInCard)),
        lessThan(top(tester, find.text('SLEEP'))),
      );
    });

    testWidgets('no check-in card after noon', (tester) async {
      final fixture = openPencilGoodMorning()..now = istAt(13, 0);
      await pumpWithControllers(tester, fixture);
      expect(find.byType(TodayCheckInCard), findsNothing);
    });

    testWidgets('no check-in card on a past day', (tester) async {
      final fixture = openPencilPastDay()..now = istAt(6, 52);
      await pumpWithControllers(tester, fixture);
      expect(find.byType(TodayCheckInCard), findsNothing);
    });

    testWidgets('the strap alert draws above the check-in', (tester) async {
      final fixture = openPencilGoodMorning()..now = istAt(6, 52);
      await pumpWithControllers(
        tester,
        fixture,
        alerts: [
          Nudge(
            id: 'ndg_hr',
            type: 'highHeartRate',
            at: istAt(6, 40),
            value: 128,
            unit: 'bpm',
            atRest: true,
          ),
        ],
      );

      expect(find.byType(StrapAlertCard), findsOneWidget);
      expect(find.text('High heart rate, 128 bpm'), findsOneWidget);
      expect(
        top(tester, find.byType(StrapAlertCard)),
        lessThan(top(tester, find.byType(TodayCheckInCard))),
      );
    });

    testWidgets('no alerts draws no strap alert row', (tester) async {
      final fixture = openPencilGoodMorning()..now = istAt(6, 52);
      await pumpWithControllers(tester, fixture);
      // The row draws the shield line when the day has no alerts.
      expect(find.text(StrapAlertCopy.noneTitle), findsOneWidget);
      expect(find.text('High heart rate, 128 bpm'), findsNothing);
    });

    testWidgets('editing hides both cards', (tester) async {
      final fixture = openPencilGoodMorning()..now = istAt(6, 52);
      await pumpWithControllers(
        tester,
        fixture,
        editing: true,
        alerts: [
          Nudge(
            id: 'ndg_hr',
            type: 'highHeartRate',
            at: istAt(6, 40),
            value: 128,
            unit: 'bpm',
          ),
        ],
      );

      expect(find.byType(TodayCheckInCard), findsNothing);
      expect(find.byType(StrapAlertCard), findsNothing);
    });
  });

  group('live workout hero', () {
    Future<void> pumpLive(
      WidgetTester tester,
      TodayFixture fixture,
      LiveGlanceFixture glance, {
      bool editing = false,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      Get.put(fixture.put());
      addTearDown(() => Get.delete<TodayController>(force: true));
      Get.put<LiveGlanceController>(glance.controller);
      addTearDown(glance.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox.fromSize(
            size: const Size(360, 760),
            child: themed(
              TdMode.light,
              TdDayState.on,
              TodayView(editing: editing),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    double top(WidgetTester tester, Finder finder) =>
        tester.getTopLeft(finder).dy;

    testWidgets('the hero sits above the Recovery hero while recording', (
      tester,
    ) async {
      final clock = GlanceClock(istAt(7, 34, second: 36));
      final glance = LiveGlanceFixture.create(
        clock: clock,
        recording: glanceRecording(clock: clock),
      );
      await pumpLive(tester, openPencilGoodMorning(), glance);

      expect(find.byType(LiveGlanceHero), findsOneWidget);
      expect(
        top(tester, find.byType(LiveGlanceHero)),
        lessThan(top(tester, find.byType(TodayHero))),
      );
    });

    testWidgets('the hero disappears when the workout is gone', (tester) async {
      final clock = GlanceClock(istAt(7, 34, second: 36));
      final glance = LiveGlanceFixture.create(
        clock: clock,
        recording: glanceRecording(clock: clock),
      );
      await pumpLive(tester, openPencilGoodMorning(), glance);
      expect(find.byType(LiveGlanceHero), findsOneWidget);

      glance.recording.value = null;
      await tester.pump();

      expect(find.byType(LiveGlanceHero), findsNothing);
      expect(find.byType(TodayHero), findsOneWidget);
    });

    testWidgets('editing draws no live hero', (tester) async {
      final clock = GlanceClock(istAt(7, 34, second: 36));
      final glance = LiveGlanceFixture.create(
        clock: clock,
        recording: glanceRecording(clock: clock),
      );
      await pumpLive(tester, openPencilGoodMorning(), glance, editing: true);

      expect(find.byType(LiveGlanceHero), findsNothing);
    });

    testWidgets('the evening draws no live hero', (tester) async {
      final clock = GlanceClock(istAt(21, 35));
      final glance = LiveGlanceFixture.create(
        clock: clock,
        recording: glanceRecording(clock: clock),
      );
      await pumpLive(tester, openPencilEveningWindDownSoon(), glance);

      expect(find.byType(LiveGlanceHero), findsNothing);
    });
  });

  group('your week on the evening', () {
    Future<void> pumpEvening(
      WidgetTester tester,
      TodayFixture fixture, {
      void Function()? beforeLoad,
    }) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      final controller = fixture.put();
      beforeLoad?.call();
      Get.put(controller);
      addTearDown(() => Get.delete<TodayController>(force: true));
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox.fromSize(
            size: const Size(360, 760),
            child: themed(TdMode.light, TdDayState.on, const TodayView()),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    TodayFixture sundayEvening() => openPencilEveningWindDownSoon()
      ..now = istAt(21, 35, day: 29)
      ..initialDayKey = '2026-11-29';

    testWidgets('a Sunday evening draws Your week above Last night', (
      tester,
    ) async {
      await pumpEvening(tester, sundayEvening());

      expect(find.byType(YourWeekCard), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(YourWeekCard)).dy,
        lessThan(tester.getTopLeft(find.text('LAST NIGHT')).dy),
      );
    });

    testWidgets('a Monday evening draws no Your week', (tester) async {
      await pumpEvening(
        tester,
        openPencilEveningWindDownSoon()
          ..now = istAt(21, 35, day: 30)
          ..initialDayKey = '2026-11-30',
      );
      expect(find.byType(YourWeekCard), findsNothing);
    });

    testWidgets('a Sunday without a week summary draws no Your week', (
      tester,
    ) async {
      final fixture = sundayEvening();
      await pumpEvening(
        tester,
        fixture,
        beforeLoad: () => when(
          () => fixture.weekService.fetchWeek(any()),
        ).thenThrow(StateError('week failed')),
      );
      expect(find.byType(YourWeekCard), findsNothing);
    });
  });

  testWidgets('a sync that fails on an empty day says so', (tester) async {
    final fixture = openPencilNoData();
    await _pump(tester, fixture);
    when(() => fixture.sync.manualSync()).thenThrow(StateError('strap gone'));

    await tester.tap(find.text(TodayCopy.syncNow));
    await tester.pumpAndSettle();

    expect(find.text(TodayCopy.couldNotSync), findsOneWidget);
    expect(find.text(TodayCopy.retryAction), findsOneWidget);
  });

  testWidgets('offline Retry shows it is trying, then that it is offline', (
    tester,
  ) async {
    final fixture = openPencilOffline();
    await _pump(tester, fixture);
    final reply = Completer<DayMetric?>();
    when(() => fixture.metrics.fetchDay(any())).thenAnswer((_) => reply.future);

    await tester.tap(find.text(TodayCopy.retryAction));
    await tester.pump();
    expect(find.text(TodayCopy.trying), findsOneWidget);
    await tester.tap(find.text(TodayCopy.trying));
    await tester.pump();

    reply.complete(dayMetric(todayKey));
    await tester.pumpAndSettle();
    expect(find.text(TodayCopy.stillOffline), findsOneWidget);
    expect(find.text(TodayCopy.retryAction), findsOneWidget);
  });

  testWidgets('a past day that failed to load offers Today', (tester) async {
    final fixture = openPencilFailedToLoad()
      ..initialDayKey = shiftDayKey(todayKey, -1);
    await _pump(tester, fixture);

    // The nav tab reads Today too; the pill is the first, in the top bar.
    await tester.tap(find.text('Today').first);
    await tester.pumpAndSettle();

    expect(fixture.controller.selectedDayKey.value, todayKey);
  });

  testWidgets('an evening without day data syncs by button and by pull', (
    tester,
  ) async {
    final fixture = openPencilEveningNoData();
    await _pump(tester, fixture);

    await tester.tap(find.text(TodayCopy.syncNow));
    await tester.pumpAndSettle();
    await tester.drag(find.text('Quiet tonight'), const Offset(0, 300));
    await tester.pumpAndSettle();

    verify(() => fixture.sync.manualSync()).called(2);
  });

  testWidgets('Add on an empty past day adds a workout to that day', (
    tester,
  ) async {
    final fixture = openPencilPastDay()..activities = [];
    var started = false;
    Object? request;
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 2000);
    addTearDown(tester.view.reset);
    Get.put(fixture.put());
    addTearDown(() => Get.delete<TodayController>(force: true));
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: '/',
        getPages: [
          GetPage<void>(
            name: '/',
            page: () => themed(
              TdMode.light,
              TdDayState.on,
              TodayView(onOpenActivity: () => started = true),
            ),
          ),
          GetPage<void>(
            name: Routes.editWorkout,
            page: () {
              request = Get.arguments;
              return const SizedBox();
            },
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text(TodayCopy.add));
    await tester.pumpAndSettle();

    expect(started, isFalse);
    expect(
      (request! as EditWorkoutRequest).dayKey,
      fixture.controller.displayedDayKey,
    );
  });

  testWidgets('a tap outside the calendar closes it', (tester) async {
    final fixture = openPencilCalendarSheet();
    await _pump(tester, fixture);

    await tester.tapAt(const Offset(180, 60));
    await tester.pumpAndSettle();

    expect(find.byType(TodayCalendarSheet), findsNothing);
  });

  testWidgets('Back closes the alerts sheet, not the app', (tester) async {
    final fixture = openPencilGoodMorning();
    Get.put(fixture.put());
    addTearDown(() => Get.delete<TodayController>(force: true));
    final nudges = MockNudges();
    when(() => nudges.fetchHealthDay(any(), allowFixture: false)).thenAnswer(
      (_) async => Nudges(
        items: [
          Nudge(id: 'n', type: 'highStress', at: istAt(11, 0), value: 82),
        ],
      ),
    );
    final alerts = Get.put(
      StrapAlertController(
        nudges: nudges,
        notes: fixture.controller.dayNotes,
        selectedDay: fixture.controller.selectedDayKey,
      ),
    );
    addTearDown(() => Get.delete<StrapAlertController>(force: true));
    await tester.pumpWidget(
      MaterialApp(home: themed(TdMode.light, TdDayState.on, const TodayView())),
    );
    await tester.pumpAndSettle();
    alerts.openSheet();
    await tester.pumpAndSettle();
    expect(find.text(StrapAlertCopy.done), findsOneWidget);

    await _systemBack(tester);

    expect(find.text(StrapAlertCopy.done), findsNothing);
    expect(find.byType(TodayView), findsOneWidget);
  });

  testWidgets('a running workout stays reachable on a stale day', (
    tester,
  ) async {
    final fixture = openPencilStale()
      ..liveGlance = LiveGlanceFixture.create(recording: glanceRecording());
    await _pump(tester, fixture);
    addTearDown(fixture.liveGlance!.dispose);

    expect(find.text('Run \u00b7 24:36'), findsOneWidget);
  });
}
