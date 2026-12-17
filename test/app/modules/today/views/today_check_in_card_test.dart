// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/app/core/widgets/td_icons.dart';
import 'package:heliolytics/app/data/models/check_in.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/check_ins_service.dart';
import 'package:heliolytics/app/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/app/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/app/modules/today/views/today_check_in_card.dart';
import 'package:heliolytics/app/modules/today/views/today_check_in_copy.dart';

import '../../../../app/core/support/component_harness.dart';
import '../../../../support/getx_test_helpers.dart';
import '../today_test_support.dart';

class MockCheckIns extends Mock implements CheckInsService {}

class MockPending extends Mock implements CheckInPendingStorage {}

void main() {
  setUpAll(loadOpenPencilFonts);
  setUp(() {
    registerFallbackValue(const CheckIn(dayKey: todayKey));
  });
  tearDown(resetGetx);

  CheckInController build(
    WidgetTester tester, {
    required DateTime now,
    CheckIn? answer,
    bool offline = false,
    Future<CheckIn> Function()? fetch,
    Future<void> Function()? save,
  }) {
    final service = MockCheckIns();
    final pending = MockPending();
    when(() => pending.read()).thenAnswer((_) async => null);
    when(() => pending.save(any(), any())).thenAnswer((_) async {});
    when(() => pending.clear()).thenAnswer((_) async {});
    when(() => service.fetchDay(any())).thenAnswer(
      (_) async =>
          fetch == null ? answer ?? const CheckIn(dayKey: todayKey) : fetch(),
    );
    when(() => service.save(any(), any())).thenAnswer((_) async {
      if (save != null) await save();
    });
    final connectivity = ConnectivityState();
    connectivity.offline.value = offline;
    final controller = CheckInController(
      service: service,
      connectivity: connectivity,
      pending: pending,
      now: () => now,
    );
    Get.put(controller);
    addTearDown(() => Get.delete<CheckInController>(force: true));
    return controller;
  }

  Future<CheckInController> pumpCard(
    WidgetTester tester,
    CheckInController controller,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 240);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox.fromSize(
          size: const Size(360, 240),
          child: themed(
            TdMode.light,
            TdDayState.on,
            Padding(
              padding: const EdgeInsets.all(16),
              child: TodayCheckInCard(controller: controller),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('no answer draws the Feel scale', (tester) async {
    await pumpCard(
      tester,
      build(tester, now: istAt(6, 52)),
    );

    expect(find.byType(TodayCheckInCard), findsOneWidget);
    expect(find.text(TodayCheckInCopy.checkInCaption), findsOneWidget);
    expect(find.text(TodayCheckInCopy.notScored), findsOneWidget);
    for (final choice in TodayCheckInCopy.scale) {
      expect(find.text(choice.$2), findsOneWidget);
    }
  });

  testWidgets('an answer draws the saved time and Edit', (tester) async {
    await pumpCard(
      tester,
      build(
        tester,
        now: istAt(6, 55),
        answer: CheckIn(
          dayKey: todayKey,
          score: 4,
          answeredAt: istAt(6, 55),
        ),
      ),
    );

    expect(find.text('${TodayCheckInCopy.savedPrefix} 06:55'), findsOneWidget);
    expect(find.text(TodayCheckInCopy.edit), findsOneWidget);
  });

  testWidgets('Edit opens the scale with Cancel and Save', (tester) async {
    final controller = await pumpCard(
      tester,
      build(
        tester,
        now: istAt(7, 10),
        answer: CheckIn(
          dayKey: todayKey,
          score: 4,
          answeredAt: istAt(6, 55),
        ),
      ),
    );
    controller.beginEdit();
    await tester.pumpAndSettle();

    expect(find.text(TodayCheckInCopy.cancel), findsOneWidget);
    expect(find.text(TodayCheckInCopy.save), findsOneWidget);
  });

  testWidgets('an old answer draws the dimmed YOU FELT row', (tester) async {
    await pumpCard(
      tester,
      build(
        tester,
        now: istAt(8, 30),
        answer: CheckIn(
          dayKey: todayKey,
          score: 4,
          answeredAt: istAt(6, 55),
        ),
      ),
    );

    expect(find.byType(TodayCheckInDone), findsOneWidget);
    expect(find.text(TodayCheckInCopy.youFeltCaption), findsOneWidget);
    expect(find.text('Good · 06:55'), findsOneWidget);
  });

  testWidgets('a failed save says Not saved and Retry', (tester) async {
    final controller = await pumpCard(
      tester,
      build(
        tester,
        now: istAt(6, 56),
        save: () => Future<void>.error(StateError('offline save failed')),
      ),
    );
    controller.answer(4);
    await tester.pumpAndSettle();

    expect(find.text(TodayCheckInCopy.notSaved), findsOneWidget);
    expect(find.text(TodayCheckInCopy.retry), findsOneWidget);
  });

  testWidgets('a slow save says Saving', (tester) async {
    final controller = await pumpCard(
      tester,
      build(tester, now: istAt(6, 55), save: () => Completer<void>().future),
    );
    controller.answer(4);
    await tester.pump();

    expect(find.text(TodayCheckInCopy.saving), findsOneWidget);
  });

  testWidgets('a failed read draws the load-failed card and Retry re-reads', (
    tester,
  ) async {
    var fail = true;
    await pumpCard(
      tester,
      build(
        tester,
        now: istAt(6, 52),
        fetch: () async {
          if (fail) {
            throw const ApiException(
              type: ApiFailureType.serverError,
              path: '/api/check-ins',
            );
          }
          return const CheckIn(dayKey: todayKey);
        },
      ),
    );

    expect(find.text(TodayCheckInCopy.checkInCaption), findsOneWidget);
    expect(find.text(TodayCheckInCopy.loadFailed), findsOneWidget);
    expect(find.text(TodayCheckInCopy.retry), findsOneWidget);
    expect(find.byIcon(TdIcons.cloudOff), findsOneWidget);
    expect(find.text(TodayCheckInCopy.notScored), findsNothing);

    fail = false;
    await tester.tap(find.text(TodayCheckInCopy.retry));
    await tester.pumpAndSettle();

    expect(find.text(TodayCheckInCopy.notScored), findsOneWidget);
    expect(find.text(TodayCheckInCopy.loadFailed), findsNothing);
  });

  testWidgets('an offline answer says it sends when online', (tester) async {
    final controller = await pumpCard(
      tester,
      build(tester, now: istAt(6, 55), offline: true),
    );
    controller.answer(4);
    await tester.pumpAndSettle();

    expect(find.text(TodayCheckInCopy.sendsWhenOnline), findsOneWidget);
  });
}
