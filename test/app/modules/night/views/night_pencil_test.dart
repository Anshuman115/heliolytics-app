// ignore_for_file: deprecated_member_use


import 'package:flutter/material.dart';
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

class _DeleteStub extends StatelessWidget {
  const _DeleteStub();

  @override
  Widget build(BuildContext context) => Text(
    'delete ${Get.parameters[Routes.idParam]} ${Get.parameters[Routes.dayKeyParam]}',
  );
}

class _PlanStub extends StatelessWidget {
  const _PlanStub();

  @override
  Widget build(BuildContext context) => const Text('plan stub');
}

class _ScoreStub extends StatelessWidget {
  const _ScoreStub();

  @override
  Widget build(BuildContext context) =>
      Text('score ${Get.parameters[Routes.dayKeyParam]}');
}

class _MorningStub extends StatelessWidget {
  const _MorningStub();

  @override
  Widget build(BuildContext context) =>
      Text('morning ${Get.parameters[Routes.dayKeyParam]}');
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
        GetPage(name: Routes.sleepDelete, page: () => const _DeleteStub()),
        GetPage(name: Routes.sleepPlan, page: () => const _PlanStub()),
        GetPage(name: Routes.sleepScore, page: () => const _ScoreStub()),
        GetPage(name: Routes.sleepMorning, page: () => const _MorningStub()),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('the pencil opens Sleep times on the night session', (
    tester,
  ) async {
    await _pump(tester, NightFixture.goodWithSession('slp_01J'));

    await tester.tap(find.byIcon(TdIcons.pencil));
    await tester.pumpAndSettle();

    expect(find.text('adjust slp_01J'), findsOneWidget);
  });

  testWidgets('the trash opens Delete sleep on the night session', (
    tester,
  ) async {
    await _pump(tester, NightFixture.goodWithSession('slp_01J'));

    await tester.tap(find.byIcon(TdIcons.trash2));
    await tester.pumpAndSettle();

    expect(find.text('delete slp_01J $nightDayKey'), findsOneWidget);
  });

  testWidgets('the Plan pill opens Sleep plan', (tester) async {
    await _pump(tester, NightFixture.good());

    await tester.tap(find.text('Plan'));
    await tester.pumpAndSettle();

    expect(find.text('plan stub'), findsOneWidget);
  });

  testWidgets('What shaped it opens the sleep score for the day', (
    tester,
  ) async {
    await _pump(tester, NightFixture.good());

    await tester.ensureVisible(find.text('What shaped it'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('What shaped it'));
    await tester.pumpAndSettle();

    expect(find.text('score $nightDayKey'), findsOneWidget);
  });

  testWidgets('Morning opens Morning summary for the day', (tester) async {
    await _pump(tester, NightFixture.good());

    await tester.ensureVisible(find.text('Morning'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Morning'));
    await tester.pumpAndSettle();

    expect(find.text('morning $nightDayKey'), findsOneWidget);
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

  testWidgets('a night without a session hides the trash', (tester) async {
    await _pump(tester, NightFixture.good());

    expect(find.byIcon(TdIcons.pencil), findsOneWidget);
    expect(find.byIcon(TdIcons.trash2), findsNothing);
  });
}
