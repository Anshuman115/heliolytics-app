import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/data/services/strap/link/band_session_provider.dart';
import 'package:heliolytics/app/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/strap/controllers/auth_key_status_provider.dart';
import 'package:heliolytics/settings/device_status_card.dart';

class _IdleBand extends BandSessionNotifier {
  @override
  BandSessionSnapshot build() => const BandSessionSnapshot();
}

class _NoSyncError extends SyncOrchestrator {
  @override
  String? build() => null;
}

class _IdleRun extends SyncRunNotifier {
  @override
  SyncRunSnapshot build() => const SyncRunSnapshot();
}

class _UploadingRun extends SyncRunNotifier {
  @override
  SyncRunSnapshot build() => const SyncRunSnapshot(phase: SyncPhase.uploading);
}

Future<void> _pump(
  WidgetTester tester,
  SyncRunNotifier run, {
  VoidCallback? onOpen,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bandSessionProvider.overrideWith(_IdleBand.new),
        syncOrchestratorProvider.overrideWith(_NoSyncError.new),
        syncRunProvider.overrideWith(() => run),
        authKeyStatusProvider.overrideWith((ref) async => true),
      ],
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: DefaultTextStyle(
            style: const TextStyle(),
            child: DeviceStatusCard(
              battery: 84,
              lastSynced: DateTime.utc(2026, 12, 10, 8),
              onSync: () {},
              onUpload: () {},
              onScan: () {},
              onOpen: onOpen ?? () {},
            ),
          ),
        ),
      ),
    ),
  );
  // The loading spinner never settles, so pump fixed frames instead.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
}

void main() {
  testWidgets('an upload in flight shows UPLOADING while the strap is idle', (
    tester,
  ) async {
    await _pump(tester, _UploadingRun());

    expect(find.text('UPLOADING'), findsOneWidget);
    expect(find.text('UPLOADING DATA…'), findsOneWidget);
    expect(find.text('SYNC'), findsNothing);
  });

  testWidgets('tapping the device block opens the strap page', (tester) async {
    var opened = 0;
    await _pump(tester, _IdleRun(), onOpen: () => opened++);

    await tester.tap(find.text('Helio strap'));
    await tester.pump();

    expect(opened, 1);
  });

  testWidgets('an idle run shows SYNC and the ready state', (tester) async {
    await _pump(tester, _IdleRun());

    expect(find.text('SYNC'), findsOneWidget);
    expect(find.text('READY TO SYNC'), findsOneWidget);
    expect(find.text('UPLOADING'), findsNothing);
  });
}
