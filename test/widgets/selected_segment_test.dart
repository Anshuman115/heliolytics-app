// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/modules/health_metrics/views/health_metrics_parts.dart';

import '../core/support/component_harness.dart';

void main() {
  testWidgets('only the chosen period is selected', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          MetricPeriodControl(selected: 1, onChanged: (_) {}),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.text('W')),
      isSemantics(label: 'W', isSelected: true),
    );
    expect(
      tester.getSemantics(find.text('M')),
      isSemantics(label: 'M', isSelected: false),
    );
    semantics.dispose();
  });
}
