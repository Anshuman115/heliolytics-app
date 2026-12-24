// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/data/models/check_in.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/health/check_ins_service.dart';
import 'package:heliolytics/data/services/storage/check_in_pending_storage.dart';
import 'package:heliolytics/modules/today/controllers/check_in_controller.dart';
import 'package:heliolytics/modules/today/views/today_check_in_card.dart';
import 'package:heliolytics/modules/today/views/today_check_in_copy.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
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
    Future<void> Function(int score)? save,
  }) {
    final service = MockCheckIns();
    final pending = MockPending();
    final stored = <String, int>{};
    when(() => pending.read()).thenAnswer((_) async => Map.of(stored));
    when(() => pending.save(any(), any())).thenAnswer((invocation) async {
      stored[invocation.positionalArguments[0] as String] =
          invocation.positionalArguments[1] as int;
    });
    when(() => pending.clear(any())).thenAnswer((invocation) async {
      stored.remove(invocation.positionalArguments[0] as String);
    });
    when(() => service.fetchDay(any())).thenAnswer(
      (_) async =>
          fetch == null ? answer ?? const CheckIn(dayKey: todayKey) : fetch(),
    );
    when(() => service.save(any(), any())).thenAnswer((invocation) async {
      if (save != null) {
        await save(invocation.positionalArguments[1] as int);
      }
    });
    final connectivity = ConnectivityState(
      check: () async => [
        if (offline) ConnectivityResult.none else ConnectivityResult.wifi,
      ],
    );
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
              child: TodayCheckInCard(
                controller: controller,
                onRetry: controller.retryLoad,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return controller;
  }

  testWidgets('no answer draws the Feel scale', (tester) async {
    await pumpCard(tester, build(tester, now: istAt(6, 52)));

    expect(find.byType(TodayCheckInCard), findsOneWidget);
    expect(find.text(TodayCheckInCopy.checkInCaption), findsOneWidget);
    expect(find.text(TodayCheckInCopy.notScored), findsOneWidget);
    for (final choice in TodayCheckInCopy.scale) {
      expect(find.text(choice.$2), findsOneWidget);
    }
  });

  testWidgets('an answer draws the saved time and the full scale', (
    tester,
  ) async {
    await pumpCard(
      tester,
      build(
        tester,
        now: istAt(6, 55),
        answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
      ),
    );

    expect(find.text('${TodayCheckInCopy.savedPrefix} 06:55'), findsOneWidget);
    expect(find.text(TodayCheckInCopy.checkInCaption), findsOneWidget);
    for (final choice in TodayCheckInCopy.scale) {
      expect(find.text(choice.$2), findsOneWidget);
    }
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Save'), findsNothing);
  });

  testWidgets('a tap changes the answer with no Edit or Save', (tester) async {
    final writes = <int>[];
    final controller = await pumpCard(
      tester,
      build(
        tester,
        now: istAt(7, 10),
        answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
        save: (score) async => writes.add(score),
      ),
    );

    await tester.tap(find.text('2'));
    await tester.pumpAndSettle();

    expect(controller.score, 2);
    expect(writes, [2]);
    expect(find.text('${TodayCheckInCopy.savedPrefix} 07:10'), findsOneWidget);
  });

  testWidgets('rapid taps keep the last choice while a write is pending', (
    tester,
  ) async {
    final first = Completer<void>();
    final writes = <int>[];
    final controller = await pumpCard(
      tester,
      build(
        tester,
        now: istAt(6, 52),
        save: (score) {
          writes.add(score);
          return writes.length == 1 ? first.future : Future.value();
        },
      ),
    );

    await tester.tap(find.text('4'));
    await tester.pump();
    expect(writes, [4]);

    await tester.tap(find.text('3'));
    await tester.tap(find.text('2'));
    await tester.pump();
    expect(controller.score, 2);

    first.complete();
    await tester.pumpAndSettle();

    expect(writes, [4, 2]);
    expect(controller.score, 2);
    expect(controller.checkIn.value?.score, 2);
    expect(find.text('${TodayCheckInCopy.savedPrefix} 06:52'), findsOneWidget);
  });

  testWidgets('tapping the saved score again writes nothing', (tester) async {
    final writes = <int>[];
    await pumpCard(
      tester,
      build(
        tester,
        now: istAt(6, 55),
        answer: CheckIn(dayKey: todayKey, score: 4, answeredAt: istAt(6, 55)),
        save: (score) async => writes.add(score),
      ),
    );

    await tester.tap(find.text('4'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4'));
    await tester.pumpAndSettle();

    expect(writes, isEmpty);
  });

  testWidgets('a failed save says Not saved and Retry writes again', (
    tester,
  ) async {
    var fail = true;
    final writes = <int>[];
    await pumpCard(
      tester,
      build(
        tester,
        now: istAt(6, 56),
        save: (score) async {
          writes.add(score);
          if (fail) throw StateError('save failed');
        },
      ),
    );

    await tester.tap(find.text('4'));
    await tester.pumpAndSettle();

    expect(find.text(TodayCheckInCopy.notSaved), findsOneWidget);
    expect(find.text(TodayCheckInCopy.retry), findsOneWidget);

    fail = false;
    await tester.tap(find.text(TodayCheckInCopy.retry));
    await tester.pumpAndSettle();

    expect(writes, [4, 4]);
    expect(find.text(TodayCheckInCopy.notSaved), findsNothing);
  });

  testWidgets('a slow save says Saving', (tester) async {
    await pumpCard(
      tester,
      build(tester, now: istAt(6, 55), save: (_) => Completer<void>().future),
    );

    await tester.tap(find.text('4'));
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

    await tester.tap(find.text('4'));
    await tester.pumpAndSettle();

    expect(find.text(TodayCheckInCopy.sendsWhenOnline), findsOneWidget);
    expect(controller.score, 4);
  });
}
