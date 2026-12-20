// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../core/support/screen_harness.dart';
import '../live_distance_test_support.dart';
import 'live_modes_scenes.dart';

void main() {
  setUpAll(() => registerFallbackValue(liveFallbackSession()));

  screenCaptureTests('workouts/live-modes', {
    for (final stem in liveModesStems)
      stem: () => LiveModesSceneView(liveModesScenes()[stem]!),
  });
}
