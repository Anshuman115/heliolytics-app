import 'dart:async';

import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/services/strap/band_session_service.dart';
import 'package:heliolytics/app/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/app/routes/app_routes.dart';

/// The Data dump states OpenPencil draws.
enum DataDumpState { ready, saving, saved, stopped }

/// Why a dump stopped before the end.
enum DataDumpStop {
  /// The strap link dropped.
  disconnected,

  /// The strap is fast charging and refuses history.
  fastCharge,

  /// Another strap operation (a sync, live heart rate) holds the link.
  leaseBusy,

  /// The strap could not be reached, or the zip could not be written.
  failed,

  /// The user pressed Stop.
  userStopped,
}

/// Setup step 5 detour and You & settings › Data dump: reads the strap's whole
/// history with the sync reader and keeps it in one zip on the phone.
///
/// The run belongs to [StrapDumpService]; this class owns the page state. At
/// most one run is live: [start] does nothing while the page is saving. Each
/// run has a generation, and progress or results from an older generation are
/// dropped.
class DataDumpController extends GetxController {
  DataDumpController({
    required StrapDumpService dump,
    required this.origin,
    Future<ShareResult> Function(ShareParams params)? share,
  }) : _dump = dump,
       _share = share ?? SharePlus.instance.share;

  final StrapDumpService _dump;
  final Future<ShareResult> Function(ShareParams params) _share;

  /// Where the page was opened from: setup or the Settings hub.
  final DataDumpOrigin origin;

  final Rx<DataDumpState> state = DataDumpState.ready.obs;

  /// Progress of the live run; the last values stay on the stopped page.
  final Rx<DumpProgress> progress = const DumpProgress().obs;

  /// The finished run: set when a zip was written, saved or stopped.
  final Rxn<DumpResult> result = Rxn<DumpResult>();

  final Rxn<DataDumpStop> stoppedBy = Rxn<DataDumpStop>();

  /// The type the run stopped at, such as `0x2C`.
  final RxnString stopAtType = RxnString();

  /// The message of a [DataDumpStop.failed] or [DataDumpStop.leaseBusy] stop.
  final RxnString stopMessage = RxnString();

  /// True from Stop until the run ends at the type it is reading.
  final RxBool stopping = false.obs;

  final RxBool exporting = false.obs;

  /// True when the last export could not open the share sheet.
  final RxBool exportFailed = false.obs;

  int _generation = 0;

  bool get fromSetup => origin == DataDumpOrigin.setup;

  @override
  void onClose() {
    // Leaving the page ends the run at the type it is reading and frees the
    // strap; nothing from it reaches a page that is gone.
    _generation++;
    if (state.value == DataDumpState.saving) _dump.stop();
    super.onClose();
  }

  /// Starts a dump. Ignored while one is running.
  Future<void> start() async {
    if (state.value == DataDumpState.saving) return;
    final generation = ++_generation;
    state.value = DataDumpState.saving;
    progress.value = const DumpProgress();
    result.value = null;
    stoppedBy.value = null;
    stopAtType.value = null;
    stopMessage.value = null;
    stopping.value = false;
    exportFailed.value = false;
    try {
      final finished = await _dump.run(
        onProgress: (next) {
          if (generation == _generation) progress.value = next;
        },
      );
      if (generation != _generation) return;
      result.value = finished;
      final ended = finished.stop;
      if (ended == null) {
        state.value = DataDumpState.saved;
        return;
      }
      stoppedBy.value = switch (ended.reason) {
        DumpStopReason.disconnected => DataDumpStop.disconnected,
        DumpStopReason.fastCharge => DataDumpStop.fastCharge,
        DumpStopReason.userStopped => DataDumpStop.userStopped,
      };
      stopAtType.value = ended.atType;
      state.value = DataDumpState.stopped;
    } on BandUnavailable catch (error) {
      if (generation != _generation) return;
      stoppedBy.value = error.failure == null
          ? DataDumpStop.leaseBusy
          : DataDumpStop.failed;
      stopMessage.value = error.message;
      state.value = DataDumpState.stopped;
    } catch (error) {
      AppLogger.instance.log('Data dump failed', tag: 'dump', error: error);
      if (generation != _generation) return;
      stoppedBy.value = DataDumpStop.failed;
      state.value = DataDumpState.stopped;
    }
  }

  /// Asks the live run to end at the type it is reading; the zip is still
  /// written with what was read. Ignored when nothing runs or Stop was asked.
  void stop() {
    if (state.value != DataDumpState.saving || stopping.value) return;
    stopping.value = true;
    _dump.stop();
  }

  /// Opens the share sheet for the zip. Returns false when there is no zip,
  /// the sheet could not open (the page then shows its failure line) or the
  /// user closed it without sharing.
  Future<bool> export() async {
    final zip = result.value?.zipPath;
    if (zip == null || exporting.value) return false;
    exporting.value = true;
    exportFailed.value = false;
    try {
      final shared = await _share(
        ShareParams(files: [XFile(zip)], subject: 'Heliolytics data dump'),
      );
      return shared.status != ShareResultStatus.dismissed;
    } catch (error) {
      AppLogger.instance.log(
        'Data dump share failed',
        tag: 'dump',
        error: error,
      );
      exportFailed.value = true;
      return false;
    } finally {
      exporting.value = false;
    }
  }

  /// Skip and Continue setup: back to First sync.
  void backToSetup() => Get.back<void>();
}
