// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/widgets/components/components.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

void main() {
  componentGolden('td_toggle', {
    for (final value in [true, false])
      (value ? 'on' : 'off'): () =>
          TdToggle(value: value, onChanged: (_) {}),
  });

  openPencilCaptureTests('toggle', {
    'state-on': () => TdToggle(value: true, onChanged: (_) {}),
    'state-off': () => TdToggle(value: false, onChanged: (_) {}),
  });

  testWidgets('TdToggle tap reports the flipped value', (tester) async {
    bool? reported;
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          TdToggle(value: false, onChanged: (value) => reported = value),
        ),
      ),
    );
    await tester.tap(find.byType(TdToggle));
    expect(reported, isTrue);
  });

  testWidgets('TdToggle reports false when tapped while on', (tester) async {
    bool? reported;
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          TdToggle(value: true, onChanged: (value) => reported = value),
        ),
      ),
    );
    await tester.tap(find.byType(TdToggle));
    expect(reported, isFalse);
  });
}
