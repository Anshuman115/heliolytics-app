// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/modules/workouts/views/ready_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../workouts_ready_support.dart';

const String _masterDir = 'test/app/modules/workouts/views/goldens/ci';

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

void main() {
  setUpAll(() async {
    registerReadyFallbacks();
    await _loadAppFonts();
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    final master = '$_masterDir/ready-00-${mode.name}.png';
    testWidgets(
      'Ready 00 distance goal ${mode.name}',
      skip: !Platform.isLinux && !File(master).existsSync(),
      (tester) async {
        ReadyScreenFixture.distance().put();
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 760);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: SizedBox.fromSize(
              size: const Size(360, 760),
              child: themed(mode, TdDayState.on, const ReadyView()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(
          find.byType(ReadyView),
          matchesGoldenFile('goldens/ci/ready-00-${mode.name}.png'),
        );
      },
    );
  }
}
