// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:get/get.dart';

import 'package:heliolytics/data/models/day_bundle.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_stepper.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/trend_summaries.dart';
import 'package:heliolytics/modules/body/views/body_view.dart';
import 'package:heliolytics/modules/today/controllers/today_controller.dart';
import 'package:heliolytics/modules/today/views/today_view.dart';
import 'package:heliolytics/modules/trends/controllers/trends_controller.dart';

import 'package:heliolytics/modules/trends/views/trends_view.dart';
import 'package:heliolytics/modules/you/views/you_view.dart';

import '../core/support/component_harness.dart';
import '../modules/body/body_test_support.dart';
import '../modules/today/today_test_support.dart';
import '../modules/trends/views/trends_metric_fixtures.dart';
import '../modules/you/you_test_support.dart';
import '../support/getx_test_helpers.dart';

/// The tappable nodes a screen reader would reach without a name.
List<String> _unnamedTaps(WidgetTester tester) {
  final unnamed = <String>[];
  void visit(SemanticsNode node) {
    final data = node.getSemanticsData();
    if (data.hasAction(SemanticsAction.tap) &&
        data.label.isEmpty &&
        data.value.isEmpty) {
      unnamed.add('${node.id} at ${node.rect}');
    }
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  visit(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return unnamed;
}

void main() {
  setUpAll(() => registerFallbackValue(const DayBundle()));
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  final pages = <String, Future<Widget> Function()>{
    'Today': () async {
      Get.put<TodayController>(TodayFixture().put());
      addTearDown(() => Get.delete<TodayController>(force: true));
      return const TodayView();
    },
    'Trends': () async {
      await metricController(
        metric: TrendsMetric.calories,
        period: TrendPeriod.week,
      );
      return const TrendsView();
    },
    'You': () async {
      YouFixture.loaded().put();
      return const YouView();
    },
    'Body': () async {
      (BodyFixture()..latest()).put();
      return const BodyView();
    },
    'steppers': () async => Column(
      children: [
        TdStepper(icon: TdIcons.minus, size: 30, iconSize: 14, onTap: () {}),
        TdStepper(icon: TdIcons.plus, size: 30, iconSize: 14, onTap: () {}),
      ],
    ),
  };

  for (final MapEntry(key: name, value: build) in pages.entries) {
    testWidgets('every tap target on $name has a name', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(800, 2400);
      addTearDown(tester.view.reset);

      final page = await build();
      await tester.pumpWidget(
        MaterialApp(home: themed(TdMode.light, TdDayState.on, page)),
      );
      await tester.pumpAndSettle();

      expect(_unnamedTaps(tester), isEmpty);
      semantics.dispose();
    });
  }
}
