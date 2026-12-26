// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/components/td_tap.dart';
import 'package:heliolytics/core/widgets/components/td_toast.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';

import '../support/component_harness.dart';

void main() {
  componentGolden('td_toast', {
    'kind plain': () => const SizedBox(
      width: 328,
      child: TdToast(icon: TdIcons.bluetoothOff, label: 'Strap not connected'),
    ),
  });

  openPencilCaptureTests('toast', {
    'kind-plain': () => const SizedBox(
      width: 328,
      child: TdToast(icon: TdIcons.bluetoothOff, label: 'Strap not connected'),
    ),
  });

  testWidgets('compact toast is the 35 px strap row', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const Center(
          child: SizedBox(
            width: 328,
            child: TdToast(
              icon: TdIcons.check,
              label: 'Upload complete',
              size: TdToastSize.compact,
            ),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(TdToast)).height, 35);
  });

  testWidgets('card toast is the 40 px live notice', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const Center(
          child: SizedBox(
            width: 328,
            child: TdToast(
              icon: TdIcons.flag,
              label: 'Lap 3 marked',
              size: TdToastSize.card,
            ),
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(TdToast)).height, 40);
  });

  testWidgets('the icon can be read in every theme', (tester) async {
    for (final mode in TdMode.values) {
      for (final state in TdDayState.values) {
        await tester.pumpWidget(
          MaterialApp(
            key: ValueKey((mode, state)),
            home: themed(
              mode,
              state,
              const TdToast(icon: TdIcons.check, label: 'Saved'),
            ),
          ),
        );

        final icon = tester.widget<Icon>(find.byIcon(TdIcons.check)).color!;
        final surface = TdColors.of(mode, state).ink;
        final light = [icon.computeLuminance(), surface.computeLuminance()]
          ..sort();
        expect(
          (light.last + 0.05) / (light.first + 0.05),
          greaterThan(3),
          reason: '$mode $state',
        );
      }
    }
  });

  /// Every node a screen reader announces by itself.
  List<SemanticsNode> liveNodes(WidgetTester tester) {
    final live = <SemanticsNode>[];
    void visit(SemanticsNode node) {
      if (node.getSemanticsData().flagsCollection.isLiveRegion) live.add(node);
      node.visitChildren((child) {
        visit(child);
        return true;
      });
    }

    visit(
      tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
    return live;
  }

  Widget app(Widget toast) => MaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    home: Center(child: SizedBox(width: 328, child: toast)),
  );

  testWidgets('a toast is announced once and its action stays a button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    var undone = 0;
    await tester.pumpWidget(
      app(
        TdToast(
          icon: TdIcons.check,
          label: 'Workout deleted',
          action: TdPill(label: 'Undo', onTap: () => undone++),
        ),
      ),
    );

    expect(liveNodes(tester).map((node) => node.label), ['Workout deleted']);
    final undo = tester.getSemantics(find.text('Undo'));
    expect(
      undo,
      isSemantics(
        label: 'Undo',
        isButton: true,
        hasTapAction: true,
        isLiveRegion: false,
      ),
    );
    undo.owner!.performAction(undo.id, SemanticsAction.tap);
    expect(undone, 1);
    semantics.dispose();
  });

  testWidgets('a toast that can be tapped is announced under its own name', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      app(TdTap(onTap: () {}, child: const TdToast(label: 'Zones saved'))),
    );

    expect(
      liveNodes(tester).single,
      isSemantics(label: 'Zones saved', isButton: true, hasTapAction: true),
    );
    semantics.dispose();
  });
}
