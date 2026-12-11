// ignore_for_file: deprecated_member_use

import 'dart:io';

import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/strap/views/strap_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../strap_test_support.dart';

/// The master is rendered on Linux by the component-goldens CI run; a Mac
/// render differs by 0.3 % to 0.9 % of pixels, so the test stays off until the
/// Linux image is committed (see test/flutter_test_config.dart).
const String _masterPath =
    'test/app/modules/strap/views/goldens/ci/strap_connected.png';

bool get _masterReady =>
    autoUpdateGoldenFiles || File(_masterPath).existsSync();

void main() {
  setUp(() async {
    final fixture = StrapFixture(
      initialLastSyncAt: strapNow.subtract(const Duration(minutes: 12)),
      healthState: healthReady(reported: 85, choice: 85),
    );
    await fixture.putAndLoad();
  });
  tearDown(resetGetx);

  goldenTest(
    'strap connected',
    fileName: 'strap_connected',
    skip: !_masterReady,
    builder: () => GoldenTestGroup(
      columns: 2,
      children: [
        for (final mode in const [TdMode.light, TdMode.dark])
          GoldenTestScenario(
            name: mode.name,
            child: SizedBox(
              width: 360,
              height: 810,
              child: themed(mode, TdDayState.on, const StrapView()),
            ),
          ),
      ],
    ),
  );
}
