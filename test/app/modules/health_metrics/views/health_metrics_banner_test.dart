// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/components/td_pill.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/health_metrics/views/health_metrics_parts.dart';

import '../../../../app/core/support/component_harness.dart';

Future<void> _loadAppFonts() async {
  final manifest =
      json.decode(await rootBundle.loadString('FontManifest.json'))
          as List<dynamic>;
  for (final entry in manifest.cast<Map<String, dynamic>>()) {
    final family = entry['family'] as String;
    if (!const {'Space Grotesk', 'Caveat', 'Space Mono'}.contains(family)) {
      continue;
    }
    final loader = FontLoader(family);
    for (final font
        in (entry['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

void main() {
  setUpAll(_loadAppFonts);

  testWidgets('the prominent banner draws the detail frame sizes', (
    tester,
  ) async {
    var retries = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          Center(
            child: SizedBox(
              width: 328,
              child: HealthMetricsBanner(
                failed: false,
                prominent: true,
                title: 'No night heart rate',
                subtitle: 'Strap off or loose',
                icon: TdIcons.watch,
                actionLabel: 'Strap',
                onRetry: () => retries++,
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.widget<Icon>(find.byIcon(TdIcons.watch)).size, TdSize.sp24);
    expect(
      tester.widget<Text>(find.text('No night heart rate')).style!.fontSize,
      TdSize.fsBody,
    );
    final action = find
        .ancestor(of: find.text('Strap'), matching: find.byType(Container))
        .first;
    expect(tester.getSize(action).height, 37);

    await tester.tap(find.text('Strap'));
    expect(retries, 1);
  });

  testWidgets('the default banner keeps the compact retry pill', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: themed(
          TdMode.light,
          TdDayState.on,
          Center(
            child: SizedBox(
              width: 328,
              child: HealthMetricsBanner(
                failed: true,
                title: "Couldn't load",
                subtitle: 'Contributors',
                onRetry: () {},
              ),
            ),
          ),
        ),
      ),
    );

    expect(tester.widget<Icon>(find.byIcon(TdIcons.triangleAlert)).size, 22);
    expect(
      tester.widget<Text>(find.text("Couldn't load")).style!.fontSize,
      TdSize.fsTitleSm,
    );
    expect(find.byType(TdPill), findsOneWidget);
    expect(tester.getSize(find.byType(TdPill)).height, 28);
  });
}
