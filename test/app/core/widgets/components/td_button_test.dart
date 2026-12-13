// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

import '../../support/component_harness.dart';

void main() {
  testWidgets('TdButton loader turns over time', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          const TdButton(label: 'Saving', icon: TdIcons.loader),
        ),
      ),
    );
    final before = tester.widget<RotationTransition>(
      find.byType(RotationTransition),
    );
    final first = before.turns.value;
    await tester.pump(const Duration(milliseconds: 250));
    final after = tester.widget<RotationTransition>(
      find.byType(RotationTransition),
    );
    expect(after.turns.value, isNot(first));
    await tester.pumpWidget(const SizedBox());
  });
}
