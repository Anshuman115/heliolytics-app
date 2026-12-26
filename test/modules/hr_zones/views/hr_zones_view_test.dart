// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/utils/hr_zones.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/hr_zones/controllers/hr_zones_controller.dart';
import 'package:heliolytics/modules/hr_zones/views/hr_zones_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../hr_zones_test_support.dart';

Future<HrZonesScreen> _pump(
  WidgetTester tester,
  HrZonesScreen screen, {
  TdMode mode = TdMode.light,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  screen.put();
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: SizedBox.fromSize(
            size: const Size(360, 760),
            child: themed(mode, TdDayState.on, screen.view()),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return screen;
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  group('the nine drawn states render in light and dark', () {
    final states = <({
      String name,
      String anchor,
      HrZonesScreen Function() screen,
      Future<void> Function(HrZonesController controller) open,
    })>[
      (
        name: '00 five zones',
        anchor: 'MAX HEART RATE',
        screen: () => HrZonesScreen(),
        open: (_) async {},
      ),
      (
        name: '01 editing an edge',
        anchor: 'Move its edges',
        screen: () => HrZonesScreen(),
        open: (controller) async => controller.openEdgeSheet(3),
      ),
      (
        name: '02 reset confirm',
        anchor: 'Back to usual zones?',
        screen: () => HrZonesScreen(profile: openPencilCustomHrZones),
        open: (controller) async => controller.openResetConfirm(),
      ),
      (
        name: '03 saved',
        anchor: 'Zones saved',
        screen: () => HrZonesScreen(profile: openPencilCustomHrZones),
        open: (controller) async => controller.saved.value = true,
      ),
      (
        name: '04 set max sheet',
        anchor: 'Your max heart rate',
        screen: () => HrZonesScreen(),
        open: (controller) async => controller.openMaxSheet(),
      ),
      (
        name: '05 saving',
        anchor: 'Saving\u2026',
        screen: () => HrZonesScreen(),
        open: (controller) async {
          controller.openEdgeSheet(3);
          controller.saving.value = true;
        },
      ),
      (
        name: '06 save failed',
        anchor: "Couldn't save",
        screen: () => HrZonesScreen(),
        open: (controller) async {
          controller.openEdgeSheet(3);
          controller.saveFailed.value = true;
        },
      ),
      (
        name: '07 loading',
        anchor: 'Heart zones',
        screen: () => HrZonesScreen(pending: true),
        open: (_) async {},
      ),
      (
        name: '08 load error',
        anchor: "Zones didn't load",
        screen: () => HrZonesScreen(fails: true),
        open: (_) async {},
      ),
    ];

    for (final mode in TdMode.values) {
      for (final state in states) {
        testWidgets('${state.name} renders in ${mode.name}', (tester) async {
          final screen = await _pump(tester, state.screen(), mode: mode);
          await state.open(screen.controller);
          await tester.pumpAndSettle();

          expect(find.text('Heart zones'), findsOneWidget);
          expect(find.text(state.anchor), findsOneWidget);
          if (state.name == '07 loading') {
            expect(find.byType(TdSkeleton), findsWidgets);
          }
          if (state.name == '08 load error') {
            expect(find.text('Try again'), findsOneWidget);
            expect(find.text('nothing to show yet'), findsOneWidget);
          }
          expect(tester.takeException(), isNull);
        });
      }
    }
  });

  testWidgets('the five zones page shows the hero and five zone rows', (
    tester,
  ) async {
    await _pump(tester, HrZonesScreen());

    expect(find.text('MAX HEART RATE'), findsOneWidget);
    expect(find.text('Your age, for now'), findsOneWidget);
    expect(find.text('Set max'), findsOneWidget);
    expect(find.text('Learn it again'), findsOneWidget);
    expect(find.text('ZONES'), findsOneWidget);
    expect(find.text('Tap to move edges'), findsOneWidget);
    expect(find.text('ZONE 1'), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);
    expect(find.text('Aerobic'), findsOneWidget);
    expect(find.text('Tempo'), findsOneWidget);
    expect(find.text('Threshold'), findsOneWidget);
    expect(find.text('Max'), findsOneWidget);
    expect(find.text('93\u2013111'), findsOneWidget);
    expect(find.text('112\u2013130'), findsOneWidget);
    expect(find.text('131\u2013148'), findsOneWidget);
    expect(find.text('149\u2013167'), findsOneWidget);
    expect(find.text('168+'), findsOneWidget);
    expect(
      find.text('Same for every sport. Load uses them.'),
      findsOneWidget,
    );
    expect(find.text('Back to usual zones'), findsNothing);
  });

  testWidgets('a custom page shows Custom and Back to usual zones', (
    tester,
  ) async {
    await _pump(tester, HrZonesScreen(profile: openPencilCustomHrZones));

    expect(find.text('Custom'), findsOneWidget);
    expect(find.text('Back to usual zones'), findsOneWidget);
    expect(find.text('112\u2013139'), findsOneWidget);
    expect(find.text('140\u2013148'), findsOneWidget);
  });

  testWidgets('moving Z2 upper edge to 135 saves Z3 start as 73 percent', (
    tester,
  ) async {
    final screen = await _pump(tester, HrZonesScreen());

    await tester.tap(find.text('Aerobic'));
    await tester.pumpAndSettle();
    expect(find.text('Move its edges'), findsOneWidget);
    expect(find.text('ZONE 2 \u00b7 AEROBIC'), findsOneWidget);
    expect(find.text('Starts at'), findsOneWidget);
    expect(find.text('Ends at'), findsOneWidget);
    expect(find.text('130'), findsOneWidget);

    final pluses = find.byIcon(TdIcons.plus);
    expect(pluses, findsNWidgets(2));
    for (var i = 0; i < 3; i++) {
      await tester.tap(pluses.at(1));
      await tester.pump();
    }
    expect(find.text('135'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(screen.saves.single.zoneStartsPct, [50, 60, 73, 80, 90]);
    expect(screen.saves.single.maxHrBpm, isNull);
    expect(find.text('Zones saved'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);
    expect(find.text('136\u2013148'), findsOneWidget);
  });

  testWidgets('Set max steps to 185 and saves a manual max', (tester) async {
    final screen = await _pump(tester, HrZonesScreen());

    await tester.tap(find.text('Set max'));
    await tester.pumpAndSettle();
    expect(find.text('Your max heart rate'), findsOneWidget);
    expect(
      find.text('From a test or a flat-out race.'),
      findsOneWidget,
    );
    expect(find.text('Set by you'), findsOneWidget);

    await tester.tap(find.byIcon(TdIcons.minus));
    await tester.pump();
    expect(find.text('185'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(screen.saves.single.maxHrBpm, 185);
    expect(screen.saves.single.zoneStartsPct, isNull);
    expect(screen.controller.profile.value?.maxHr, 185);
    expect(screen.controller.profile.value?.source, MaxHrSource.manual);
    expect(find.text('Zones saved'), findsOneWidget);
    expect(find.text('Set by you'), findsOneWidget);
  });

  testWidgets('a 4xx keeps the draft and shows the server message', (
    tester,
  ) async {
    final screen = await _pump(
      tester,
      HrZonesScreen(
        saveError: const ApiException(
          type: ApiFailureType.clientError,
          path: '/api/hr-zones',
          statusCode: 422,
          code: 'invalid_zone_starts',
          message: 'Zone starts must be at least 2 bpm apart',
        ),
      ),
    );

    await tester.tap(find.text('Tempo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(TdIcons.plus).first);
    await tester.pump();
    expect(find.text('133'), findsOneWidget);

    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't save"), findsOneWidget);
    expect(
      find.text('Zone starts must be at least 2 bpm apart'),
      findsOneWidget,
    );
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Save again'), findsOneWidget);
    expect(find.text('133'), findsOneWidget);
    expect(screen.controller.draftStartBpm, 133);
    expect(
      screen.controller.saveErrorMessage,
      'Zone starts must be at least 2 bpm apart',
    );
  });

  testWidgets('Reset in the confirm dialog saves the usual zones', (
    tester,
  ) async {
    final screen = await _pump(
      tester,
      HrZonesScreen(profile: openPencilCustomHrZones),
    );

    await tester.tap(find.text('Back to usual zones'));
    await tester.pumpAndSettle();
    expect(find.text('Back to usual zones?'), findsOneWidget);
    expect(find.text('Edges follow your max again.'), findsOneWidget);
    expect(find.text('Keep mine'), findsOneWidget);

    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    expect(screen.saves.single.maxHrBpm, isNull);
    expect(screen.saves.single.zoneStartsPct, isNull);
    expect(find.text('Zones saved'), findsOneWidget);
    expect(find.text('Custom'), findsNothing);
    expect(find.text('Tap to move edges'), findsOneWidget);
  });

  testWidgets('Keep mine closes the confirm dialog without saving', (
    tester,
  ) async {
    final screen = await _pump(
      tester,
      HrZonesScreen(profile: openPencilCustomHrZones),
    );

    await tester.tap(find.text('Back to usual zones'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep mine'));
    await tester.pumpAndSettle();

    expect(find.text('Back to usual zones?'), findsNothing);
    expect(screen.saves, isEmpty);
    expect(find.text('Custom'), findsOneWidget);
  });

  testWidgets('saving shows Saving then the saved toast', (tester) async {
    final screen = HrZonesScreen()..saveGate = Completer<void>();
    screen.put();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: SizedBox.fromSize(
              size: const Size(360, 760),
              child: themed(TdMode.light, TdDayState.on, screen.view()),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tempo'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Saving\u2026'), findsOneWidget);
    expect(find.text('Move its edges'), findsOneWidget);

    screen.saveGate!.complete();
    await tester.pumpAndSettle();
    expect(find.text('Zones saved'), findsOneWidget);
    expect(find.text('Move its edges'), findsNothing);
  });

  for (final (name, open) in [
    ('max', (HrZonesController controller) => controller.openMaxSheet()),
    ('edge', (HrZonesController controller) => controller.openEdgeSheet(3)),
  ]) {
    testWidgets('the leaving $name sheet keeps Saving', (tester) async {
      final screen = HrZonesScreen()..saveGate = Completer<void>();
      final controller = screen.put();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 760);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: themed(TdMode.light, TdDayState.on, screen.view()),
        ),
      );
      await tester.pumpAndSettle();
      open(controller);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.tap(find.text('Save'));
      await tester.pump();

      screen.saveGate!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.text('Saving\u2026'), findsOneWidget);
      expect(find.text('Save'), findsNothing);

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump();
      expect(find.text('Saving\u2026'), findsNothing);
      controller.dismissSaved();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('a failed Learn it again says so and can be retried', (
    tester,
  ) async {
    final screen = await _pump(
      tester,
      HrZonesScreen(
        saveError: const ApiException(
          type: ApiFailureType.serverError,
          path: '/api/hr-zones',
          statusCode: 503,
        ),
      ),
    );
    screen.saveGate = Completer<void>();

    await tester.tap(find.text('Learn it again'));
    await tester.pump();
    expect(find.text('Learning\u2026'), findsOneWidget);

    screen.saveGate!.complete();
    screen.saveGate = null;
    await tester.pumpAndSettle();
    expect(find.text("Couldn't save"), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(screen.saves, hasLength(2));
    expect(screen.saves.last.maxHrBpm, isNull);
  });

  testWidgets('the saved toast goes away on its own', (tester) async {
    await _pump(tester, HrZonesScreen());
    await tester.tap(find.text('Learn it again'));
    await tester.pumpAndSettle();
    expect(find.text('Zones saved'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    expect(find.text('Zones saved'), findsNothing);
  });

  testWidgets('back closes the edge sheet, not the page', (tester) async {
    final screen = await _pump(tester, HrZonesScreen());
    await tester.tap(find.text('Aerobic'));
    await tester.pumpAndSettle();

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(screen.controller.editingZone.value, isNull);
    expect(find.text('Move its edges'), findsNothing);
    expect(find.byType(HrZonesView), findsOneWidget);
  });
}
