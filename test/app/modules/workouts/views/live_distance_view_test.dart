// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/services/strap/live_hr/live_hr_service.dart';
import 'package:heliolytics/app/modules/workouts/views/live_distance_view.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../live_distance_test_support.dart';

Future<void> _loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _pump(
  WidgetTester tester,
  LiveDistanceFixture fixture, {
  Future<void> Function(LiveDistanceFixture fixture)? setup,
}) async {
  fixture.put();
  await fixture.controller.load();
  if (setup != null) {
    await setup(fixture);
  }
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 760),
        child: themed(TdMode.light, TdDayState.on, const LiveDistanceView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    registerFallbackValue(liveFallbackSession());
    await _loadAppFonts();
  });
  tearDown(resetGetx);

  testWidgets('the recording frame draws the pace, average and route hint', (
    tester,
  ) async {
    await _pump(tester, LiveDistanceFixture.create());

    expect(find.text('Run'), findsOneWidget);
    expect(find.text('REC'), findsOneWidget);
    expect(find.text('PACE NOW'), findsOneWidget);
    expect(find.text('5:42'), findsOneWidget);
    expect(find.text('/km'), findsOneWidget);
    expect(find.text('AVG 5:41 /KM'), findsOneWidget);
    expect(find.text('KM 4 OF 8'), findsOneWidget);
    expect(find.text('4.32 km'), findsOneWidget);
    expect(find.text('24:36'), findsOneWidget);
    expect(find.text('Route'), findsOneWidget);
    expect(find.text('GPS from your phone'), findsOneWidget);
    expect(find.text('smooth'), findsOneWidget);
    expect(find.text('Lap'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Hold to stop'), findsOneWidget);
  });

  testWidgets('the paused frame counts the pause and shows the drop', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(),
      setup: (fixture) async {
        await fixture.controller.pause();
        fixture.live.value = LiveHrState(
          phase: LiveHrPhase.fresh,
          bpm: 118,
          sampledAt: fixture.clock.now,
        );
        fixture.clock.advance(const Duration(seconds: 84));
      },
    );

    expect(find.text('PAUSED'), findsOneWidget);
    expect(find.text('PAUSED FOR'), findsOneWidget);
    expect(find.text('1:24'), findsOneWidget);
    expect(find.text('24:36'), findsOneWidget);
    expect(find.text('KEPT OUT OF AVERAGES'), findsOneWidget);
    expect(find.text('118 · down 34'), findsOneWidget);
    expect(find.text('breathe'), findsOneWidget);
    expect(find.text('Resume'), findsOneWidget);
    expect(find.text('Hold to end'), findsOneWidget);
    expect(find.text('PACE NOW'), findsNothing);
  });

  testWidgets('the resume button returns to the recording frame', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(fixture: recordingFixture(stillSinceSec: 60)),
      setup: (fixture) async {
        await fixture.controller.pause();
      },
    );

    await tester.tap(find.text('Resume'));
    await tester.pumpAndSettle();

    expect(find.text('PACE NOW'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
  });

  testWidgets('marking a lap draws the pauses card and the toast', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(),
      setup: (fixture) async {
        await fixture.controller.lap();
      },
    );

    expect(find.text('LAPS'), findsOneWidget);
    expect(find.text('Lap 4 marked · 1:00'), findsOneWidget);
    expect(find.text('Lap 2'), findsOneWidget);
    expect(find.text('Lap 4'), findsOneWidget);
    expect(find.text('Route'), findsNothing);
  });

  testWidgets('holding to stop draws the filling stop bar', (tester) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(),
      setup: (fixture) async {
        await fixture.controller.beginHold();
        fixture.controller.holdProgress.value = 0.6;
      },
    );

    expect(find.text('Let go to keep running'), findsOneWidget);
    expect(find.text('Ending run'), findsOneWidget);
    expect(find.text('Hold 1 s'), findsOneWidget);
    expect(find.text('60%'), findsOneWidget);
    expect(find.text('REC'), findsOneWidget);
  });

  testWidgets('a weak fix draws the banner and the steps estimate', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(fixture: recordingFixture(accuracyM: 48)),
    );

    expect(find.text('GPS signal weak'), findsOneWidget);
    expect(find.text('Distance from steps for now'), findsOneWidget);
    expect(find.text('PACE · ESTIMATED'), findsOneWidget);
    expect(find.text('FROM STEPS, ±10%'), findsOneWidget);
    expect(find.text('5:50'), findsOneWidget);
    expect(find.text('≈ 4.3 km'), findsOneWidget);
    expect(find.text('weak GPS'), findsOneWidget);
    expect(find.text('Route gap'), findsOneWidget);
  });

  testWidgets('the still sheet offers ending or keeping going', (tester) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(
        bpm: 96,
        clock: TestClock(DateTime.utc(2026, 12, 11, 2, 24, 2)),
      ),
    );

    expect(find.text('AUTO-PAUSED'), findsOneWidget);
    expect(find.text('Looks like you stopped'), findsOneWidget);
    expect(find.text('STILL FOR'), findsOneWidget);
    expect(find.text('8:02'), findsOneWidget);
    expect(find.text('near resting heart rate'), findsOneWidget);
    expect(find.text('End at 07:46'), findsOneWidget);
    expect(find.text('Keep going'), findsOneWidget);
  });

  testWidgets('keeping going dismisses the still sheet', (tester) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(
        bpm: 96,
        clock: TestClock(DateTime.utc(2026, 12, 11, 2, 24, 2)),
      ),
    );

    await tester.tap(find.text('Keep going'));
    await tester.pumpAndSettle();

    expect(find.text('Looks like you stopped'), findsNothing);
    expect(find.text('PACE NOW'), findsOneWidget);
  });

  testWidgets('the finding frame waits for GPS and offers steps', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(
        fixture: recordingFixture(finding: true),
        bpm: 141,
      ),
    );

    expect(find.text('STARTING'), findsOneWidget);
    expect(find.text('TIME'), findsOneWidget);
    expect(find.text('DISTANCE WAITS FOR GPS'), findsOneWidget);
    expect(find.text('FINDING GPS'), findsOneWidget);
    expect(find.text('Use steps'), findsOneWidget);
    expect(find.text('Phone near open sky'), findsOneWidget);
    expect(find.text('almost there'), findsOneWidget);
    expect(find.text('0:42'), findsWidgets);
  });

  testWidgets('the offline frame says the upload waits', (tester) async {
    await _pump(tester, LiveDistanceFixture.create(offline: true));

    expect(find.text('Offline'), findsOneWidget);
    expect(find.text('Offline · strap 84%'), findsOneWidget);
    expect(find.text('Saved on phone, uploads later'), findsOneWidget);
  });

  testWidgets('a failed upload draws the not saved strip', (tester) async {
    await _pump(tester, LiveDistanceFixture.create(uploadFails: true));

    expect(find.text('Not saved yet'), findsOneWidget);
    expect(find.text('Still recording'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('PACE NOW'), findsOneWidget);
  });

  testWidgets('the map view draws the route card and the panel', (
    tester,
  ) async {
    await _pump(
      tester,
      LiveDistanceFixture.create(),
      setup: (fixture) async {
        fixture.controller.toggleMap();
      },
    );

    expect(find.text('Route only'), findsOneWidget);
    expect(find.text('Km'), findsOneWidget);
    expect(find.text('Time'), findsOneWidget);
    expect(find.text('4.32'), findsOneWidget);
    expect(find.text('Route'), findsNothing);
    expect(find.text('Lap'), findsOneWidget);
  });

  testWidgets('location off draws the permission strip and the steps note', (
    tester,
  ) async {
    await _pump(tester, LiveDistanceFixture.create(locationAllowed: false));

    expect(find.text('Location is off'), findsOneWidget);
    expect(find.text('Distance from steps'), findsOneWidget);
    expect(find.text('Turn on'), findsOneWidget);
    expect(find.text("phone can't see you"), findsOneWidget);
    expect(find.text('Strap 84% · no location'), findsOneWidget);
  });
}
