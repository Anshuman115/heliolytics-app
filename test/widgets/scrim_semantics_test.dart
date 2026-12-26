// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/td_modal_layer.dart';
import 'package:heliolytics/modules/stress/views/stress_info_sheet.dart';

import '../core/support/component_harness.dart';

void main() {
  testWidgets('the dim layer behind a sheet is not an unnamed button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var closed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          TdModalLayer(
            label: 'Stress',
            onDismiss: () => closed++,
            child: StressInfoSheet(onClose: () => closed++),
          ),
        ),
      ),
    );

    final unnamed = <SemanticsNode>[];
    void visit(SemanticsNode node) {
      final data = node.getSemanticsData();
      if (data.hasAction(SemanticsAction.tap) && data.label.isEmpty) {
        unnamed.add(node);
      }
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(tester.getSemantics(find.byType(MaterialApp)));
    expect(unnamed, isEmpty);

    // A finger on it still closes the sheet.
    await tester.tapAt(const Offset(10, 10));
    expect(closed, 1);
    semantics.dispose();
  });
}
