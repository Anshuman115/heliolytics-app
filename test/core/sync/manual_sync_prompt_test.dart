import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/core/sync/manual_sync_prompt.dart';
import 'package:heliolytics/core/widgets/bluetooth_off_dialog.dart';
import 'package:heliolytics/core/theme/td_theme.dart';
import 'package:heliolytics/core/theme/tokens/td_tokens.g.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';

import '../../support/getx_test_helpers.dart';
import '../../support/haptics_support.dart';
import '../../support/sync_runs_mock.dart';

const _reason = 'Allow Nearby devices to sync.';

void main() {
  tearDown(resetGetx);

  Future<void> open(WidgetTester tester, Widget child) => tester.pumpWidget(
    GetMaterialApp(
      theme: tdTheme(TdMode.light, TdDayState.on),
      home: Center(child: child),
    ),
  );

  Future<void> closeNote(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  }

  testWidgets('the sync button writes a missing permission once', (
    tester,
  ) async {
    final felt = recordHaptics();
    final sync = SyncRunsMock();
    when(sync.manualSync).thenAnswer(
      (_) async =>
          const SyncFailed(_reason, cause: SyncFailureCause.permissionMissing),
    );
    final manual = ManualSync(sync);
    await open(
      tester,
      ManualSyncButton(
        sync: manual,
        label: 'Sync now',
        onPressed: () => manual.run(() async {}),
      ),
    );

    await tester.tap(find.text('Sync now'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(_reason), findsOneWidget);
    expect(Get.isSnackbarOpen, isFalse);
    expect(felt, isEmpty);
  });

  testWidgets('a page without the button still explains the permission', (
    tester,
  ) async {
    final sync = SyncRunsMock();
    when(sync.manualSync).thenAnswer(
      (_) async =>
          const SyncFailed(_reason, cause: SyncFailureCause.permissionMissing),
    );
    await open(tester, const SizedBox());

    await runManualSyncPromptingBluetooth(sync);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text(_reason), findsOneWidget);
    await closeNote(tester);
  });

  testWidgets('the Bluetooth prompt is silent; its failed retry is felt', (
    tester,
  ) async {
    final felt = recordHaptics();
    final sync = SyncRunsMock();
    when(sync.manualSync).thenAnswer(
      (_) async => const SyncFailed(
        'Bluetooth is off',
        cause: SyncFailureCause.bluetoothOff,
      ),
    );
    when(sync.turnBluetoothOnAndSync).thenAnswer(
      (_) async =>
          const SyncFailed('Lost', cause: SyncFailureCause.linkDropped),
    );
    await open(tester, const SizedBox());

    await runManualSyncPromptingBluetooth(sync);
    await tester.pumpAndSettle();
    expect(find.byType(BluetoothOffDialog), findsOneWidget);
    expect(felt, isEmpty);

    tester
        .widget<BluetoothOffDialog>(find.byType(BluetoothOffDialog))
        .onTurnOn();
    await tester.pumpAndSettle();

    verify(sync.turnBluetoothOnAndSync).called(1);
    expect(felt, [failureTick]);
  });
}
