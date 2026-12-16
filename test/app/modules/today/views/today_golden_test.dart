// ignore_for_file: deprecated_member_use

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/data/models/day_bundle.dart';
import 'package:heliolytics/app/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_view.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../today_test_support.dart';

const String _masterDir = 'test/app/modules/today/views/goldens/ci';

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
    registerFallbackValue(const DayBundle());
    await _loadAppFonts();
  });
  tearDown(resetGetx);

  for (final mode in TdMode.values) {
    final master = '$_masterDir/today-00-${mode.name}.png';
    testWidgets(
      'Today 00 good morning ${mode.name}',
      skip: !Platform.isLinux && !File(master).existsSync(),
      (tester) async {
        Get.put(openPencilGoodMorning().put());
        addTearDown(() => Get.delete<TodayController>(force: true));
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = const Size(360, 760);
        addTearDown(tester.view.reset);

        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: SizedBox.fromSize(
              size: const Size(360, 760),
              child: themed(mode, TdDayState.on, const TodayView()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await expectLater(
          find.byType(TodayView),
          matchesGoldenFile('goldens/ci/today-00-${mode.name}.png'),
        );
      },
    );
  }
}
