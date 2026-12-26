// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

import '../core/support/component_harness.dart';
import 'getx_test_helpers.dart';

/// Pumps [page] on a phone [width] dp wide with its text at [scale].
Future<void> pumpAtTextScale(
  WidgetTester tester,
  Widget page, {
  required double width,
  required double scale,
  TdMode mode = TdMode.light,
  Key? boundary,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 760);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(scale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: RepaintBoundary(
        key: boundary,
        child: themed(mode, TdDayState.on, page),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens every page of [pages] on a narrow and a usual phone with enlarged
/// text. An overflow is an exception, which fails the test.
void largeTextTests(Map<String, Widget Function()> pages) {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);
  for (final MapEntry(key: name, value: page) in pages.entries) {
    for (final width in const [320.0, 360.0]) {
      for (final scale in const [1.3, 2.0]) {
        testWidgets('$name fits $width dp at $scale text', (tester) async {
          await pumpAtTextScale(tester, page(), width: width, scale: scale);
          expect(tester.takeException(), isNull);
        });
      }
    }
  }
}
