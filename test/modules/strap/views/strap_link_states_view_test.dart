// ignore_for_file: deprecated_member_use

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/core/widgets/components/components.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';
import 'package:heliolytics/modules/strap/controllers/strap_controller.dart';
import 'package:heliolytics/modules/strap/views/strap_battery_hero.dart';
import 'package:heliolytics/modules/strap/views/strap_view.dart';
import 'package:heliolytics/routes/app_routes.dart';

import '../../../core/support/component_harness.dart';
import '../../../support/getx_test_helpers.dart';
import '../../../support/test_server.dart';
import '../strap_test_support.dart';

Future<void> _pump(
  WidgetTester tester,
  StrapFixture fixture, {
  bool still = false,
}) async {
  await fixture.putAndLoad();
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 870);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    GetMaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: still),
        child: child!,
      ),
      home: themed(TdMode.light, TdDayState.on, const StrapView()),
      getPages: [
        GetPage(name: Routes.server, page: () => const Text('server page')),
        GetPage(name: Routes.authKey, page: () => const Text('key page')),
      ],
    ),
  );
  await tester.pumpAndSettle();
}

/// The filled width of the sync bar, as a share of the track.
double _barShare(WidgetTester tester) => tester
    .widget<FractionallySizedBox>(
      find.descendant(
        of: find.byType(StrapBatteryHero),
        matching: find.byType(FractionallySizedBox),
      ),
    )
    .widthFactor!;

const SyncFailed _busy = SyncFailed(
  'The server is busy',
  hasPendingUpload: true,
  canRetryUpload: true,
  failureType: ApiFailureType.serverBusy,
);

void main() {
  setUpAll(loadOpenPencilFonts);
  tearDown(resetGetx);

  testWidgets('a refused sign-in with held data offers one Sign in', (
    tester,
  ) async {
    final fixture = StrapFixture(
      bandState: unlinked,
      initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
      initialHasPendingUpload: true,
    );
    fixture.server.expire(testToken);
    await _pump(tester, fixture);

    expect(find.text('Signed out'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Synced 3h ago'), findsOneWidget);
    expect(find.textContaining('Retry'), findsNothing);

    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();
    expect(find.text('server page'), findsOneWidget);
  });

  testWidgets('a busy server with held data keeps its own reason', (
    tester,
  ) async {
    final fixture = StrapFixture(
      runState: stopped(_busy),
      initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
      initialHasPendingUpload: true,
    );
    await _pump(tester, fixture);

    expect(find.text('Upload failed \u00b7 server busy'), findsOneWidget);
    expect(find.text('Saved on phone'), findsOneWidget);
    expect(find.text('Synced 3h ago'), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);
  });

  testWidgets('held data on an unlinked strap is not called connected', (
    tester,
  ) async {
    final fixture = StrapFixture(
      bandState: unlinked,
      initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
      initialHasPendingUpload: true,
    );
    await _pump(tester, fixture);

    expect(find.text('Saved on phone'), findsOneWidget);
    expect(find.text('Synced 3h ago'), findsOneWidget);
    expect(find.text('BATTERY \u00b7 LAST READ'), findsOneWidget);
    expect(find.text('Connected'), findsNothing);
    expect(find.text('Synced just now'), findsNothing);
    expect(find.textContaining('No internet'), findsNothing);
  });

  testWidgets('a linked strap shows its battery without a last-read mark', (
    tester,
  ) async {
    await _pump(
      tester,
      StrapFixture(
        healthState: healthReady(reported: 85, choice: 85),
        initialLastSyncAt: strapNow,
      ),
    );

    expect(find.text('BATTERY'), findsOneWidget);
  });

  testWidgets('a rejected key asks for the key and follows the new one', (
    tester,
  ) async {
    final fixture = StrapFixture(
      bandState: unlinked,
      initialLastSyncAt: strapNow.subtract(const Duration(hours: 3)),
      initialAutomaticConnectBlocked: true,
    );
    await _pump(tester, fixture);

    expect(find.text('Auth key rejected'), findsOneWidget);
    expect(find.text('Auth key required'), findsNothing);

    await tester.tap(find.text('Enter key again').last);
    await tester.pumpAndSettle();
    expect(find.text('key page'), findsOneWidget);

    // Back without a new key: the same reason stays.
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(find.text('Auth key rejected'), findsOneWidget);

    await tester.tap(find.text('Enter key again').last);
    await tester.pumpAndSettle();
    fixture.automaticConnectBlocked = false;
    Get.back<void>();
    await tester.pumpAndSettle();
    expect(find.text('Auth key rejected'), findsNothing);
    expect(find.text('Disconnected'), findsOneWidget);
  });

  testWidgets('two taps on Upload send once', (tester) async {
    final fixture = StrapFixture(
      runState: stopped(_busy),
      initialLastSyncAt: strapNow,
      initialHasPendingUpload: true,
    );
    final gate = Completer<SyncRunOutcome>();
    when(() => fixture.sync.retryLastUpload()).thenAnswer((_) => gate.future);
    await _pump(tester, fixture);
    final controller = Get.find<StrapController>();

    final first = controller.retryUpload();
    final second = controller.retryUpload();
    await tester.pump();

    verify(() => fixture.sync.retryLastUpload()).called(1);
    gate.complete(const SyncAccepted());
    await Future.wait([first, second]);
  });

  group('the sync bar', () {
    testWidgets('starts at the known value and moves from what it shows', (
      tester,
    ) async {
      final fixture = StrapFixture(
        runState: running(progress: 40),
        initialLastSyncAt: strapNow,
      );
      await _pump(tester, fixture);
      expect(_barShare(tester), 0.4);

      fixture.runRx.value = running(progress: 80);
      await tester.pump();
      expect(_barShare(tester), 0.4);
      await tester.pump(const Duration(milliseconds: 60));
      final between = _barShare(tester);
      expect(between, inExclusiveRange(0.4, 0.8));

      fixture.runRx.value = running(progress: 90);
      await tester.pump();
      expect(_barShare(tester), closeTo(between, 0.001));
      await tester.pump(const Duration(milliseconds: 180));
      expect(_barShare(tester), 0.9);
      await tester.pumpAndSettle();
      expect(_barShare(tester), 0.9);
    });

    testWidgets('a new run does not move back from the old one', (
      tester,
    ) async {
      final fixture = StrapFixture(
        runState: running(progress: 90),
        initialLastSyncAt: strapNow,
      );
      await _pump(tester, fixture);

      fixture.runRx.value = running(
        progress: 10,
        startedAt: strapNow.add(const Duration(minutes: 1)),
      );
      await tester.pump();

      expect(_barShare(tester), 0.1);
    });

    testWidgets('jumps when the phone asks for less motion', (tester) async {
      final fixture = StrapFixture(
        runState: running(progress: 40),
        initialLastSyncAt: strapNow,
      );
      await _pump(tester, fixture, still: true);

      fixture.runRx.value = running(progress: 80);
      await tester.pump();
      await tester.pump();

      expect(_barShare(tester), 0.8);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });

  testWidgets('a locked page names its main button as disabled', (
    tester,
  ) async {
    final fixture = StrapFixture(
      runState: running(progress: 40),
      initialLastSyncAt: strapNow,
    );
    await _pump(tester, fixture);

    expect(
      tester.widget<TdButton>(find.byType(TdButton).first).onPressed,
      isNull,
    );
  });
}
