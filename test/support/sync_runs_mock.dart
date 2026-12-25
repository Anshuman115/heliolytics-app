import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';

/// The sync orchestrator as a page sees it: only the run it publishes.
class SyncRunsMock extends Mock implements SyncOrchestratorService {
  @override
  final Rx<SyncRunSnapshot> run = Rx(const SyncRunSnapshot());

  @override
  final Rxn<DateTime> lastSyncDone = Rxn<DateTime>();

  @override
  final onStart = InternalFinalCallback<void>(callback: () {});

  @override
  final onDelete = InternalFinalCallback<void>(callback: () {});

  /// Publishes the one snapshot a run ends on.
  void end(SyncRunOutcome outcome) =>
      run.value = SyncRunSnapshot(outcome: outcome);
}
