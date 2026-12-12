// ignore_for_file: deprecated_member_use

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/modules/night/views/night_view.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../night_test_support.dart';

class _DeletedStub extends StatelessWidget {
  const _DeletedStub();

  @override
  Widget build(BuildContext context) => const Text('deleted stub');
}

class _AdjustStub extends StatelessWidget {
  const _AdjustStub();

  @override
  Widget build(BuildContext context) => Text('adjust ${Get.parameters['id']}');
}

Future<void> _pumpDeleted(WidgetTester tester) async {
  NightFixture.deleted().put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 864);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 864),
        child: themed(TdMode.light, TdDayState.on, const NightView()),
      ),
      getPages: [
        GetPage(name: Routes.sleepDeleted, page: () => const _DeletedStub()),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _pump(WidgetTester tester, NightFixture fixture) async {
  fixture.put();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 864);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      home: SizedBox.fromSize(
        size: const Size(360, 864),
        child: themed(TdMode.light, TdDayState.on, const NightView()),
      ),
      getPages: [
        GetPage(name: Routes.sleepAdjust, page: () => const _AdjustStub()),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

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
  tearDown(resetGetx);

  testWidgets('the pencil opens Sleep times on the night session', (
    tester,
  ) async {
    await _pump(tester, NightFixture.goodWithSession('slp_01J'));

    await tester.tap(find.byIcon(TdIcons.pencil));
    await tester.pumpAndSettle();

    expect(find.text('adjust slp_01J'), findsOneWidget);
  });

  testWidgets('the deleted pill opens the deleted list', (tester) async {
    await _pumpDeleted(tester);

    await tester.tap(find.text('Deleted sleep'));
    await tester.pumpAndSettle();

    expect(find.text('deleted stub'), findsOneWidget);
  });

  testWidgets('a night without a session leaves the pencil inert', (
    tester,
  ) async {
    await _pump(tester, NightFixture.good());

    await tester.tap(find.byIcon(TdIcons.pencil));
    await tester.pumpAndSettle();

    expect(find.textContaining('adjust'), findsNothing);
    expect(find.byType(NightView), findsOneWidget);
  });
}
