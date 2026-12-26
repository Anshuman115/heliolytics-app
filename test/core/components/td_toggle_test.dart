// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

void main() {
  componentGolden('td_toggle', {
    for (final value in [true, false])
      (value ? 'on' : 'off'): () =>
          TdToggle(label: 'Sync', value: value, onChanged: (_) {}),
  });

  openPencilCaptureTests('toggle', {
    'state-on': () => TdToggle(label: 'Sync', value: true, onChanged: (_) {}),
    'state-off': () => TdToggle(label: 'Sync', value: false, onChanged: (_) {}),
  });

  testWidgets('TdToggle tap reports the flipped value', (tester) async {
    bool? reported;
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          TdToggle(
            label: 'Sync',
            value: false,
            onChanged: (value) => reported = value,
          ),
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
          TdToggle(
            label: 'Sync',
            value: true,
            onChanged: (value) => reported = value,
          ),
        ),
      ),
    );
    await tester.tap(find.byType(TdToggle));
    expect(reported, isFalse);
  });

  testWidgets('TdToggle says its name and whether it is on', (tester) async {
    final semantics = tester.ensureSemantics();
    for (final value in [true, false]) {
      await tester.pumpWidget(
        MaterialApp(
          home: themed(
            TdMode.light,
            TdDayState.on,
            TdToggle(label: 'Sync', value: value, onChanged: (_) {}),
          ),
        ),
      );
      expect(
        tester.getSemantics(find.byType(TdToggle)),
        isSemantics(label: 'Sync', isToggled: value, hasTapAction: true),
      );
    }
    semantics.dispose();
  });

  Widget app(Widget child, {bool reduced = false}) => MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: themed(TdMode.light, TdDayState.on, Center(child: child)),
    ),
  );

  Color trackOf(WidgetTester tester) =>
      (tester
                  .widget<Container>(
                    find
                        .descendant(
                          of: find.byType(TdToggle),
                          matching: find.byType(Container),
                        )
                        .first,
                  )
                  .decoration!
              as BoxDecoration)
          .color!;

  double knobOf(WidgetTester tester) => tester
      .getCenter(
        find
            .descendant(
              of: find.byType(TdToggle),
              matching: find.byType(Container),
            )
            .last,
      )
      .dx;

  testWidgets('the track fills as the knob moves, and a turn back starts from '
      'where it is', (tester) async {
    Widget toggle(bool value) =>
        app(TdToggle(label: 'Sync', value: value, onChanged: (_) {}));
    await tester.pumpWidget(toggle(false));
    final off = knobOf(tester);
    expect(trackOf(tester), TdColors.lightOn.well);

    await tester.pumpWidget(toggle(true));
    await tester.pump(const Duration(milliseconds: 60));
    final midway = knobOf(tester);
    expect(midway, greaterThan(off));
    expect(trackOf(tester), isNot(TdColors.lightOn.well));
    expect(trackOf(tester), isNot(TdColors.lightOn.ac));

    await tester.pumpWidget(toggle(false));
    expect(knobOf(tester), midway);
    await tester.pumpAndSettle();
    expect(knobOf(tester), off);
    expect(trackOf(tester), TdColors.lightOn.well);
  });

  testWidgets('with reduced motion the switch is at its new end at once', (
    tester,
  ) async {
    Widget toggle(bool value) => app(
      TdToggle(label: 'Sync', value: value, onChanged: (_) {}),
      reduced: true,
    );
    await tester.pumpWidget(toggle(false));
    final off = knobOf(tester);
    await tester.pumpWidget(toggle(true));
    expect(knobOf(tester), off + 16);
    expect(trackOf(tester), TdColors.lightOn.ac);
    await tester.pump();
    expect(tester.binding.transientCallbackCount, 0);
  });

  testWidgets('a locked switch keeps its value and says it is disabled', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    for (final value in [true, false]) {
      await tester.pumpWidget(
        app(
          TdToggle(
            key: ValueKey(value),
            label: 'Sync',
            value: value,
            onChanged: null,
          ),
        ),
      );
      expect(
        tester.getSemantics(find.byType(TdToggle)),
        isSemantics(
          label: 'Sync',
          isToggled: value,
          hasEnabledState: true,
          isEnabled: false,
          isButton: false,
          hasTapAction: false,
        ),
      );
      expect(
        trackOf(tester),
        value ? TdColors.lightOn.ac : TdColors.lightOn.well,
      );
      final dim = tester.widget<Opacity>(
        find.descendant(
          of: find.byType(TdToggle),
          matching: find.byType(Opacity),
        ),
      );
      expect(dim.opacity, lessThan(1));
    }
    semantics.dispose();
  });
}
