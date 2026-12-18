import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/widgets/components/td_nav.dart';
import 'package:heliolytics/app/data/services/sync/sync_orchestrator_service.dart';
import 'package:heliolytics/app/data/services/sync/sync_run.dart';
import 'package:heliolytics/app/modules/shell/controllers/shell_nav_controller.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// Setup step 5: the first sync, which fetches everything the strap holds.
///
/// The run belongs to [SyncOrchestratorService]; this class only guards the
/// button against a second tap while the run starts.
class FirstSyncController extends GetxController {
  FirstSyncController({required SyncOrchestratorService sync}) : _sync = sync;

  final SyncOrchestratorService _sync;

  /// Leaves setup for Today.
  ///
  /// A strap set up from You has the shell below the wizard: it pops back to
  /// that shell, so the one Home keeps its tab controllers. A first run has no
  /// shell yet, so it replaces the wizard with a new Home.
  static void leaveSetup() {
    if (Get.isRegistered<ShellNavController>()) {
      unawaited(Get.find<ShellNavController>().open(NavTab.today));
    } else {
      Get.offAllNamed(SetupWizard.after(Routes.setupFirstSync));
    }
  }

  /// True from the first tap until the run reports its outcome.
  final starting = false.obs;

  /// Opens the data dump from setup; its Skip and Continue setup come back
  /// here.
  void openDataDump() {
    if (starting.value) return;
    unawaited(
      Get.toNamed<void>(Routes.dataDump, arguments: DataDumpOrigin.setup),
    );
  }

  Future<void> start() async {
    if (starting.value) return;
    starting.value = true;
    leaveSetup();
    final outcome = await _sync.startSetupSync();
    if (outcome is SyncFailed && outcome.cause == SyncFailureCause.linkDropped) {
      unawaited(Get.toNamed<void>(Routes.syncInterrupted));
      return;
    }
    Get.snackbar('First sync', outcome.message);
  }
}
