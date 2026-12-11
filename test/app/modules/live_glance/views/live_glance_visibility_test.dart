// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/workout_session.dart';
import 'package:heliolytics/app/modules/live_glance/controllers/live_glance_controller.dart';
import 'package:heliolytics/app/modules/live_glance/views/live_glance_visibility.dart';

import '../../../../support/getx_test_helpers.dart';
import '../live_glance_test_support.dart';

void main() {
  setUpAll(() => registerFallbackValue(DateTime.utc(2026)));
  tearDown(resetGetx);

  testWidgets('a tick does not switch the page layout', (tester) async {
    final fixture = LiveGlanceFixture.create(recording: glanceRecording());
    Get.put<LiveGlanceController>(fixture.controller);
    addTearDown(fixture.dispose);
    var builds = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: LiveGlanceVisibility(
          builder: (context, showing) {
            builds++;
            return Text('$showing', textDirection: TextDirection.ltr);
          },
        ),
      ),
    );

    expect(find.text('true'), findsOneWidget);
    final before = builds;

    await tester.pump(const Duration(seconds: 2));

    expect(fixture.controller.tick.value, greaterThan(0));
    expect(builds, before);
    expect(find.text('true'), findsOneWidget);

    fixture.recording.value = glanceRecording(
      state: WorkoutSessionState.finished,
    );
    await tester.pump();
    expect(find.text('false'), findsOneWidget);

    fixture.recording.value = glanceRecording();
    await tester.pump();
    expect(find.text('true'), findsOneWidget);
  });
}
