// ignore_for_file: deprecated_member_use

import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/modules/workouts/views/ready_view.dart';

import '../../../core/support/screen_harness.dart';
import '../workouts_ready_support.dart';

void main() {
  setUpAll(registerReadyFallbacks);
  // The older Ready frames draw goals and plans the app no longer has.
  screenCaptureTests('workouts/ready', {
    '23-free': () {
      ReadyScreenFixture.free().put();
      return const ReadyView();
    },
  });
}
