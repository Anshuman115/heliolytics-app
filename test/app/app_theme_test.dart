// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/theme/day_tone.dart';
import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/main.dart';

import '../support/getx_test_helpers.dart';

const Key _probeKey = ValueKey('td-bg');

/// A page with no DayTone of its own, reading the theme like every routed
/// page does.
class _ProbePage extends StatelessWidget {
  const _ProbePage();

  @override
  Widget build(BuildContext context) =>
      Text('${context.td.bg}', key: _probeKey);
}

class _LeadingProbe extends StatelessWidget {
  const _LeadingProbe();

  static const Key probeKey = ValueKey('td-leading');

  @override
  Widget build(BuildContext context) => Text(
    '${DefaultTextHeightBehavior.maybeOf(context)?.leadingDistribution}',
    key: probeKey,
  );
}

class _HomePage extends StatelessWidget {
  const _HomePage();

  static const Key openKey = ValueKey('open-probe');

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        key: openKey,
        onPressed: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const _ProbePage()));
        },
        child: const Text('open'),
      ),
    ),
  );
}

void main() {
  tearDown(resetGetx);

  testWidgets('the app draws text with even leading', (tester) async {
    await tester.pumpWidget(
      buildApp(themeMode: ThemeMode.light, home: const _LeadingProbe()),
    );

    expect(find.text('${TextLeadingDistribution.even}'), findsOneWidget);
  });

  for (final (mode, expected) in [
    (ThemeMode.light, TdColors.lightOn),
    (ThemeMode.dark, TdColors.darkOn),
  ]) {
    testWidgets('a pushed page reads TdColors in ${mode.name} mode', (
      tester,
    ) async {
      await tester.pumpWidget(
        buildApp(themeMode: mode, home: const _HomePage()),
      );

      await tester.tap(find.byKey(_HomePage.openKey));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byKey(_probeKey), findsOneWidget);
      expect(find.text('${expected.bg}'), findsOneWidget);
    });
  }
}
