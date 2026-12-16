// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/widgets/components/td_toast.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';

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

  testWidgets('the icon colour can be overridden', (tester) async {
    const ink = Color(0xFF556611);
    await tester.pumpWidget(
      MaterialApp(
        theme: tdTheme(TdMode.light, TdDayState.on),
        home: const Center(
          child: SizedBox(
            width: 328,
            child: TdToast(
              icon: TdIcons.check,
              label: 'API settings saved.',
              iconColor: ink,
            ),
          ),
        ),
      ),
    );

    expect(tester.widget<Icon>(find.byIcon(TdIcons.check)).color, ink);
  });
}
