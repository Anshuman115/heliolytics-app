// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/models/workout_session.dart';
import 'package:heliolytics/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/modules/live_glance/views/live_glance_copy.dart';
import 'package:heliolytics/modules/live_glance/views/live_glance_hero.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../live_glance_test_support.dart';

Future<LiveGlanceFixture> _pump(
  WidgetTester tester,
  LiveGlanceFixture fixture, {
  bool routed = false,
  NavigatorObserver? observer,
  double width = 360,
  double textScale = 1,
}) async {
  Get.put<LiveGlanceController>(fixture.controller);
  addTearDown(fixture.dispose);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 760);
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final hero = SizedBox(
    width: width,
    child: const Padding(padding: EdgeInsets.all(16), child: LiveGlanceHero()),
  );
  await tester.pumpWidget(
    routed
        ? GetMaterialApp(
            theme: tdTheme(TdMode.light, TdDayState.on),
            home: hero,
            navigatorObservers: [if (observer != null) observer],
            getPages: [
              GetPage(
                name: '/workouts/live',
                page: () => const Scaffold(body: Text('live')),
              ),
            ],
          )
        : MaterialApp(
            theme: tdTheme(TdMode.light, TdDayState.on),
            home: hero,
          ),
  );
  await tester.pump();
  return fixture;
}

void main() {
  setUpAll(() {
    registerFallbackValue(DateTime.utc(2026));
  });
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('draws nothing without a live workout', (tester) async {
    final fixture = LiveGlanceFixture.create(recording: null);
    await _pump(tester, fixture);

    expect(fixture.controller.state, LiveGlanceState.none);
    expect(find.text(LiveGlanceCopy.pause), findsNothing);
    expect(find.text(LiveGlanceCopy.backToWorkout), findsNothing);
  });

  testWidgets('recording draws the run, clock and signals', (tester) async {
    final fixture = LiveGlanceFixture.create(recording: glanceRecording());
    await _pump(tester, fixture);

    expect(fixture.controller.state, LiveGlanceState.recording);
    expect(find.text('Run'), findsOneWidget);
    expect(find.text('24:36'), findsOneWidget);
    expect(find.text('5:42'), findsOneWidget);
    expect(find.text('148'), findsOneWidget);
    expect(find.text('238'), findsOneWidget);
    expect(find.text('152'), findsOneWidget);
    expect(find.text(LiveGlanceCopy.pause), findsOneWidget);
    expect(find.text(LiveGlanceCopy.backToWorkout), findsOneWidget);
  });

  testWidgets('a clock past an hour stays inside the card', (tester) async {
    final fixture = LiveGlanceFixture.create(
      recording: glanceRecording(),
      elapsedNow: 5078,
    );
    await _pump(tester, fixture);

    final clock = find.text('1:24:38');
    expect(tester.getTopRight(clock).dx, lessThanOrEqualTo(360 - 20));
  });

  testWidgets('Pause calls the controller', (tester) async {
    final fixture = LiveGlanceFixture.create(recording: glanceRecording());
    await _pump(tester, fixture);

    await tester.tap(find.text(LiveGlanceCopy.pause));

    verify(() => fixture.recorder.pause()).called(1);
  });

  testWidgets('paused draws Resume and calls the controller', (tester) async {
    final fixture = LiveGlanceFixture.create(
      recording: glanceRecording(
        state: WorkoutSessionState.paused,
        pauses: [
          WorkoutPause(startedAt: DateTime.utc(2026, 12, 11, 8, 58, 36)),
        ],
      ),
    );
    await _pump(tester, fixture);

    expect(fixture.controller.state, LiveGlanceState.paused);
    expect(find.text(LiveGlanceCopy.pause), findsNothing);
    expect(find.text(LiveGlanceCopy.resume), findsOneWidget);

    await tester.tap(find.text(LiveGlanceCopy.resume));

    verify(() => fixture.recorder.resume()).called(1);
  });

  testWidgets('the actions share a row while their words fit', (tester) async {
    await _pump(tester, LiveGlanceFixture.create(recording: glanceRecording()));

    expect(
      tester.getCenter(find.text(LiveGlanceCopy.backToWorkout)).dy,
      tester.getCenter(find.text(LiveGlanceCopy.pause)).dy,
    );
  });

  testWidgets('each figure is read as one item', (tester) async {
    final semantics = tester.ensureSemantics();
    await _pump(tester, LiveGlanceFixture.create(recording: glanceRecording()));

    expect(find.bySemanticsLabel('Pace\n5:42'), findsOneWidget);
    expect(find.bySemanticsLabel('Avg HR\n148'), findsOneWidget);
    semantics.dispose();
  });

  for (final (width, textScale) in [(320.0, 1.6), (320.0, 2.0), (360.0, 2.0)]) {
    testWidgets('the card fits whole words at $width and $textScale text', (
      tester,
    ) async {
      final fixture = LiveGlanceFixture.create(
        recording: glanceRecording(
          state: WorkoutSessionState.paused,
          pauses: [
            WorkoutPause(startedAt: DateTime.utc(2026, 12, 11, 8, 58, 36)),
          ],
        ),
      );
      await _pump(tester, fixture, width: width, textScale: textScale);

      for (final label in [
        LiveGlanceCopy.resume,
        LiveGlanceCopy.backToWorkout,
      ]) {
        final text = tester.renderObject<RenderParagraph>(
          find.descendant(
            of: find.text(label),
            matching: find.byType(RichText),
          ),
        );
        expect(
          text.size.width,
          greaterThanOrEqualTo(text.getMinIntrinsicWidth(double.infinity)),
          reason: label,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Back to workout opens the live route for the sport', (tester) async {
    final fixture = LiveGlanceFixture.create(recording: glanceRecording());
    final logged = <RouteSettings>[];
    await _pump(tester, fixture, routed: true, observer: _RouteSpy(logged));

    await tester.tap(find.text(LiveGlanceCopy.backToWorkout));
    await tester.pumpAndSettle();

    expect(logged.map((s) => s.name), contains(startsWith('/workouts/live')));
    expect(logged.last.name, contains('sport=run'));
    expect(find.text('live'), findsOneWidget);
  });

  testWidgets('a modes session draws a dash for pace', (tester) async {
    final fixture = LiveGlanceFixture.create(
      recording: glanceRecording(
        sportId: 'strength',
        family: WorkoutSportFamily.strength,
        distanceM: null,
        paceSecPerKm: null,
      ),
    );
    await _pump(tester, fixture);

    expect(find.text(LiveGlanceCopy.paceLabel), findsOneWidget);
    expect(find.text(LiveGlanceCopy.dash), findsOneWidget);
  });

  testWidgets('a finished workout not saved shows the retry row', (
    tester,
  ) async {
    final fixture = LiveGlanceFixture.create(
      recording: glanceRecording(state: WorkoutSessionState.finished),
    );
    fixture.answers.notSaved.value = true;
    await _pump(tester, fixture);

    expect(fixture.controller.state, LiveGlanceState.none);
    expect(find.text(LiveGlanceCopy.notSaved), findsOneWidget);
    expect(find.text(LiveGlanceCopy.notSavedCheck), findsOneWidget);
    expect(find.text(LiveGlanceCopy.retry), findsOneWidget);

    await tester.tap(find.text(LiveGlanceCopy.retry));

    verify(() => fixture.recorder.retryUpload()).called(1);
  });
}

class _RouteSpy extends NavigatorObserver {
  _RouteSpy(this.logged);

  final List<RouteSettings> logged;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previous) {
    logged.add(route.settings);
    super.didPush(route, previous);
  }
}
