// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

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

  final locked = <String, (String, Widget)>{
    'a button with no action': ('Save', const TdButton(label: 'Save')),
    'a dimmed button': (
      'Save',
      TdButton(label: 'Save', dimmed: true, onPressed: () {}),
    ),
    'a busy button': (
      'Saving',
      const TdButton(label: 'Saving', icon: TdIcons.loader),
    ),
    'a stepper at its end': (
      'More',
      const TdStepper(icon: TdIcons.plus, onTap: null, size: 30, iconSize: 14),
    ),
    'a named icon button': (
      'Edit',
      const TdIconButton(icon: TdIcons.pencil, label: 'Edit'),
    ),
  };
  for (final MapEntry(key: name, value: (label, child)) in locked.entries) {
    testWidgets('$name is one disabled button', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: themed(
            TdMode.light,
            TdDayState.on,
            Column(children: [const Text('Beside it'), child]),
          ),
        ),
      );

      expect(find.semantics.byLabel(RegExp(label)), findsOne);
      expect(
        tester.getSemantics(find.bySemanticsLabel(label)),
        isSemantics(
          label: label,
          isButton: true,
          hasEnabledState: true,
          isEnabled: false,
          hasTapAction: false,
        ),
      );
      await tester.pumpWidget(const SizedBox());
      semantics.dispose();
    });
  }
}
