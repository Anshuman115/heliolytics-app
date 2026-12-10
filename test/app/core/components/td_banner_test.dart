// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/widgets/components/td_banner.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/core/theme/td_theme.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';

import '../support/component_harness.dart';

const _banner = TdBanner(
  icon: TdIcons.cloud,
  title: 'Cloud API required',
  subtitle: 'Add URL and key',
  actionLabel: 'Set up',
);

void main() {
  componentGolden('td_banner', {
    'kind action': () => const SizedBox(width: 328, child: _banner),
  });

  penCaptureTests('banner', {
    'kind-action': () => const SizedBox(width: 328, child: _banner),
  });

  Widget app(Widget child) => MaterialApp(
    theme: tdTheme(TdMode.light, TdDayState.on),
    home: Center(child: SizedBox(width: 328, child: child)),
  );

  testWidgets('TdBanner fires onAction', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      app(
        TdBanner(
          icon: TdIcons.cloud,
          title: 'Cloud API required',
          subtitle: 'Add URL and key',
          actionLabel: 'Set up',
          onAction: () => taps++,
        ),
      ),
    );

    await tester.tap(find.text('Set up'));

    expect(taps, 1);
  });

  testWidgets('TdBanner without onAction ignores taps', (tester) async {
    await tester.pumpWidget(app(_banner));

    await tester.tap(find.text('Set up'));

    expect(tester.takeException(), isNull);
  });
}
