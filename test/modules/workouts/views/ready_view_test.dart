// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/sport.dart';
import 'package:heliolytics/data/models/workout_setup.dart';
import 'package:heliolytics/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/modules/workouts/controllers/ready_controller.dart';
import 'package:heliolytics/modules/workouts/views/ready_buzz_sheet.dart';
import 'package:heliolytics/modules/workouts/views/ready_setup_card.dart';
import 'package:heliolytics/modules/workouts/views/ready_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../workouts_ready_support.dart';

Future<ReadyController> _pump(
  WidgetTester tester,
  ReadyScreenFixture fixture, {
  TdMode mode = TdMode.light,
  Size size = const Size(360, 760),
  double textScale = 1,
}) async {
  final controller = fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(resetGetx);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: size,
        child: themeWithoutMaterial(mode, TdDayState.on, const ReadyView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  setUpAll(() async {
    registerReadyFallbacks();
    await loadOpenPencilFonts();
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    testWidgets('a game is free: no goal, period or break to set', (
      tester,
    ) async {
      await _pump(tester, ReadyScreenFixture.free(), mode: mode);

      expect(find.text('Badminton'), findsOneWidget);
      expect(find.text('64 bpm · 84%'), findsOneWidget);
      expect(find.text('counts up'), findsOneWidget);
      expect(find.text('Just play'), findsOneWidget);
      expect(find.text('Ends when you stop it'), findsOneWidget);
      expect(find.text('Mon 30 Nov'), findsOneWidget);
      expect(find.text('42:18'), findsOneWidget);
      expect(find.text('148'), findsOneWidget);
      expect(find.text('176'), findsOneWidget);
      expect(find.text('beat monday?'), findsOneWidget);
      expect(find.text('Start badminton'), findsOneWidget);
      expect(find.byType(TdToggle), findsNothing);
      expect(find.text('Buzz above'), findsOneWidget);
      expect(find.text('Off'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a run adds distance, pace and the Outdoor switch', (
      tester,
    ) async {
      await _pump(tester, ReadyScreenFixture.run(), mode: mode);

      expect(find.text('Just run'), findsOneWidget);
      expect(find.text('6.9 km'), findsOneWidget);
      expect(find.text('6:08'), findsOneWidget);
      expect(find.text('412'), findsOneWidget);
      expect(find.text("Route from your phone's GPS"), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a missing strap offers Connect and Start anyway', (
      tester,
    ) async {
      await _pump(tester, ReadyScreenFixture.strapNotConnected(), mode: mode);

      expect(find.text('Strap not connected'), findsOneWidget);
      expect(find.text('Connect'), findsOneWidget);
      expect(find.text('No strap'), findsOneWidget);
      expect(find.text('Start anyway'), findsOneWidget);
    });

    testWidgets('a strap still linking says so, not that there is none', (
      tester,
    ) async {
      final fixture = ReadyScreenFixture.strapNotConnected();
      final linked = Completer<void>();
      when(
        () => fixture.harness.liveHr.startMonitoring(),
      ).thenAnswer((_) => linked.future);
      await _pump(tester, fixture, mode: mode);

      expect(find.text('No strap'), findsNothing);
      expect(find.text('Connecting…'), findsNWidgets(2));

      linked.complete();
      await tester.pumpAndSettle();
      expect(find.text('No strap'), findsOneWidget);
    });

    testWidgets('loading keeps Start ready', (tester) async {
      await _pump(tester, ReadyScreenFixture.loading(), mode: mode);

      expect(find.text('Just run'), findsOneWidget);
      expect(find.text('LAST TIME'), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
    });

    testWidgets('a failed read says so and still starts', (tester) async {
      await _pump(tester, ReadyScreenFixture.error(), mode: mode);

      expect(find.text("Last time didn't load"), findsOneWidget);
      expect(find.text('You can still start'), findsOneWidget);
      expect(find.text('Retry'), findsOneWidget);
      expect(find.text('not loaded'), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
    });

    testWidgets('location off offers to turn it on', (tester) async {
      await _pump(tester, ReadyScreenFixture.locationOff(), mode: mode);

      expect(find.text('Location is off'), findsNWidgets(2));
      expect(find.text('No route or GPS distance'), findsOneWidget);
      expect(find.text('Turn on'), findsOneWidget);
    });

    testWidgets('offline says the upload waits', (tester) async {
      await _pump(tester, ReadyScreenFixture.offline(), mode: mode);

      expect(find.text("You're offline"), findsOneWidget);
      expect(find.text('Saved on phone, uploads later'), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
    });

    testWidgets('a low strap battery warns and still starts', (tester) async {
      await _pump(tester, ReadyScreenFixture.strapBatteryLow(), mode: mode);

      expect(find.text('Strap battery 18%'), findsOneWidget);
      expect(find.text('Start run'), findsOneWidget);
    });
  }

  testWidgets('Outdoor off reads as a treadmill run', (tester) async {
    await _pump(tester, ReadyScreenFixture.run());

    await tester.tap(find.byType(TdToggle));
    await tester.pumpAndSettle();

    expect(find.text('Distance from your steps'), findsOneWidget);
    expect(find.text('Start treadmill run'), findsOneWidget);
  });

  testWidgets('Buzz above opens its sheet and Done saves the limit', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final fixture = ReadyScreenFixture.run();
    await _pump(tester, fixture);

    await tester.tap(find.text('Buzz above'));
    await tester.pumpAndSettle();
    final toggle = find.descendant(
      of: find.byType(ReadyBuzzSheet),
      matching: find.byType(TdToggle),
    );
    expect(tester.getSemantics(toggle).label, 'Buzz my strap');

    // Switched off, the stepper does not react.
    await tester.tap(find.byIcon(TdIcons.plus));
    await tester.pumpAndSettle();
    expect(find.text('160'), findsOneWidget);

    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(TdIcons.plus));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(TdIcons.x));
    await tester.pumpAndSettle();
    expect(find.byType(ReadyBuzzSheet), findsNothing);
    expect(find.text('Off'), findsOneWidget);
    expect(fixture.harness.savedSetup, isNull);

    await tester.tap(find.text('Buzz above'));
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(TdIcons.plus));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    expect(find.byType(ReadyBuzzSheet), findsNothing);
    expect(find.text('165 bpm'), findsOneWidget);
    expect(fixture.harness.savedSetup?.buzzAbove, 165);
    semantics.dispose();
  });

  for (final width in [320.0, 360.0]) {
    for (final (name, fixture) in [
      ('run', ReadyScreenFixture.run),
      ('free', ReadyScreenFixture.free),
      ('no strap', ReadyScreenFixture.strapNotConnected),
      ('loading', ReadyScreenFixture.loading),
      ('failed', ReadyScreenFixture.error),
      ('location off', ReadyScreenFixture.locationOff),
      ('offline', ReadyScreenFixture.offline),
    ]) {
      testWidgets('double-size text fits at $width: $name', (tester) async {
        await _pump(tester, fixture(), size: Size(width, 760), textScale: 2);

        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('the row and the sheet fit 360 px at twice the text size', (
    tester,
  ) async {
    final fixture = ReadyScreenFixture.run(
      setup: const WorkoutSetup(outdoor: true, buzzAbove: 160),
    );
    final controller = fixture.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    addTearDown(resetGetx);
    await controller.load();

    Future<void> pumpLarge(Widget child) async {
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, app) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: app!,
          ),
          home: themeWithoutMaterial(
            TdMode.dark,
            TdDayState.on,
            Material(child: child),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpLarge(
      Center(
        child: SizedBox(
          width: 328,
          child: ReadySetupCard(controller: controller),
        ),
      ),
    );
    expect(find.text('160 bpm'), findsOneWidget);
    expect(tester.takeException(), isNull);

    controller.openBuzzSheet();
    await pumpLarge(ReadyBuzzSheet(controller: controller));
    expect(find.text('Done'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sport picked in the chooser replaces the one shown', (
    tester,
  ) async {
    final fixture = ReadyScreenFixture.run()..put();
    addTearDown(resetGetx);
    await tester.pumpWidget(
      GetMaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        initialRoute: Routes.workoutReady,
        getPages: [
          GetPage<void>(
            name: Routes.workoutReady,
            page: () => const ReadyView(),
          ),
          GetPage<void>(
            name: Routes.workoutSportChooser,
            page: () => TextButton(
              onPressed: () => Get.back<Sport>(result: sportById('badminton')),
              child: const Text('pick'),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Run'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('pick'));
    await tester.pumpAndSettle();

    expect(find.text('Badminton'), findsOneWidget);
    expect(find.text('Just play'), findsOneWidget);
    expect(find.text('Start badminton'), findsOneWidget);
    // The last run's distance does not stay on a badminton page.
    expect(find.text('6.9 km'), findsNothing);
    verify(() => fixture.harness.storage.read('badminton')).called(1);
  });

  testWidgets('Connect shows Connecting, then why it failed', (tester) async {
    final fixture = ReadyScreenFixture.strapNotConnected();
    await _pump(tester, fixture);
    final reply = Completer<void>();
    when(
      () => fixture.harness.liveHr.startMonitoring(),
    ).thenAnswer((_) => reply.future);

    await tester.tap(find.text('Connect'));
    await tester.pump();
    expect(find.text('Connecting\u2026'), findsNWidgets(2));

    fixture.harness.liveHr.state.value = const LiveHrState(
      errorMessage: 'Bluetooth is off. Turn it on to connect to your strap.',
    );
    reply.complete();
    await tester.pumpAndSettle();
    expect(find.textContaining('Bluetooth is off'), findsOneWidget);
    expect(find.text('Connect'), findsOneWidget);
  });

  testWidgets('coming back with location allowed clears the banner', (
    tester,
  ) async {
    final fixture = ReadyScreenFixture.locationOff();
    await _pump(tester, fixture);
    expect(find.text('Turn on'), findsOneWidget);

    fixture.harness.locationAllowed = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Turn on'), findsNothing);
  });
}
