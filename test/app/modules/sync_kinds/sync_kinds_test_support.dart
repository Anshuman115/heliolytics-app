import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/services/strap/fetch/band_link_port.dart';
import 'package:heliolytics/app/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/sync_kinds/controllers/sync_kinds_controller.dart';

class MockSyncOrchestrator extends Mock implements SyncOrchestratorService {}

final DateTime kindsNow = DateTime.utc(2026, 12, 11, 9);

/// A snapshot with the named kinds in each state and every other kind waiting.
/// Done kinds carry [rows] unless [rowsByKind] names theirs.
SyncKindsSnapshot kindsWith({
  Iterable<SyncKind> done = const [],
  SyncKind? pulling,
  Iterable<SyncKind> failed = const [],
  int rows = 1440,
  Map<SyncKind, int> rowsByKind = const {},
  bool hasRun = true,
}) {
  final doneSet = done.toSet();
  final failedSet = failed.toSet();
  return SyncKindsSnapshot([
    for (final kind in SyncKind.values)
      if (doneSet.contains(kind))
        SyncKindEntry(
          kind: kind,
          status: SyncKindStatus.done,
          rows: rowsByKind[kind] ?? rows,
          bytes: 64,
          lastGoodAt: kindsNow,
        )
      else if (failedSet.contains(kind))
        SyncKindEntry(
          kind: kind,
          status: SyncKindStatus.failed,
          fetchOutcome: TypeFetchOutcome.timedOut,
        )
      else if (kind == pulling)
        SyncKindEntry(kind: kind, status: SyncKindStatus.pulling)
      else
        SyncKindEntry(kind: kind),
  ], hasRun: hasRun);
}

/// Every kind but [except], done.
Iterable<SyncKind> allKindsBut([Set<SyncKind> except = const {}]) =>
    SyncKind.values.where((kind) => !except.contains(kind));

/// The first [count] kinds in OpenPencil's order.
Iterable<SyncKind> firstKinds(int count) => SyncKind.values.take(count);

/// One Sync details fixture: a mocked orchestrator with live values and the
/// controller under test.
class SyncKindsFixture {
  SyncKindsFixture({
    SyncKindsSnapshot? kindsState,
    SyncRunSnapshot runState = const SyncRunSnapshot(),
  }) : kindsRx = Rx<SyncKindsSnapshot>(
         kindsState ?? SyncKindsSnapshot.initial(),
       ),
       runRx = Rx<SyncRunSnapshot>(runState) {
    when(() => sync.kinds).thenReturn(kindsRx);
    when(() => sync.run).thenReturn(runRx);
    when(() => sync.manualSync()).thenAnswer((_) async {
      connects++;
      final gate = connectGate;
      if (gate != null) await gate.future;
      return const SyncNothingNew();
    });
  }

  final MockSyncOrchestrator sync = MockSyncOrchestrator();
  final Rx<SyncKindsSnapshot> kindsRx;
  final Rx<SyncRunSnapshot> runRx;

  int connects = 0;
  Completer<void>? connectGate;

  SyncKindsController put() {
    final controller = SyncKindsController(sync: sync);
    Get.put(controller);
    return controller;
  }
}
