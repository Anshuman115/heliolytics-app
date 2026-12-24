import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/dump/strap_dump_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/vibration/find_device_service.dart';
import 'package:heliolytics/data/services/strap/vibration/vibration_pattern_service.dart';

/// The Diagnostics page states OpenPencil draws, named after its frames.
enum DiagnosticsPageState {
  /// No test has run since the page opened.
  idle,

  /// The find-device test is opening a strap session.
  findConnecting,

  /// The strap is buzzing for the find-device test.
  findBuzzing,

  /// The find-device buzz finished and the link stayed up.
  findDone,

  /// The find-device send failed.
  findError,

  /// The app pattern is being sent to the motor.
  patternBuzzing,

  /// The pattern send failed or the strap did not reply.
  patternError,

  /// The dump is opening its own session.
  dumpConnecting,

  /// The dump is reading the strap's history.
  dumpFetching,

  /// The dump finished cleanly and the zip is written.
  dumpDone,

  /// The dump failed before it could keep any types.
  dumpError,

  /// The dump stopped early and the partial zip is kept.
  dumpPartial,
}

/// One line in the dump log pane, with the page's own arrival time.
class DumpLogLine {
  const DumpLogLine(this.at, this.text);

  final DateTime at;
  final String text;
}

/// Strap › Diagnostics (Y10): the find-device and pattern buzz tests and the
/// raw dump, all over the phone's own strap link.
///
/// Holds numbers and rules only. The view reads the Rx values and formats
/// them.
class DiagnosticsController extends GetxController {
  DiagnosticsController({
    required BandSessionService band,
    required FindDeviceService find,
    required VibrationPatternService patterns,
    required StrapDumpService dump,
    required AuthKeyStorage auth,
    DateTime Function()? now,
  }) : _band = band,
       _find = find,
       _patterns = patterns,
       _dump = dump,
       _auth = auth,
       _now = now ?? DateTime.now;

  final BandSessionService _band;
  final FindDeviceService _find;
  final VibrationPatternService _patterns;
  final StrapDumpService _dump;
  final AuthKeyStorage _auth;
  final DateTime Function() _now;

  /// The pattern the pattern test plays: the app-alerts slot's default.
  static final VibrationPattern testPattern =
      VibrationSlot.appAlerts.defaultPattern;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final RxnInt batteryPercent = RxnInt();
  final RxnString strapMac = RxnString();
  final Rxn<DateTime> lastSyncedAt = Rxn<DateTime>();

  /// The find-device test's phase; null before it has run.
  final Rxn<DiagnosticsPageState> findState = Rxn<DiagnosticsPageState>();

  /// The pattern test's phase; null before it has run.
  final Rxn<DiagnosticsPageState> patternState = Rxn<DiagnosticsPageState>();

  /// The dump's phase; null before it has run.
  final Rxn<DiagnosticsPageState> dumpState = Rxn<DiagnosticsPageState>();

  final RxList<DumpLogLine> dumpLog = <DumpLogLine>[].obs;
  final RxnInt dumpTypesDone = RxnInt();
  final RxnInt dumpTypesTotal = RxnInt();
  final RxnString dumpCode = RxnString();
  final RxnInt dumpBytes = RxnInt();
  final Rxn<DumpResult> dumpResult = Rxn<DumpResult>();

  /// Why the dump stopped, or why it failed, for the error and partial states.
  final RxnString dumpStopReason = RxnString();

  int _detailsGeneration = 0;
  int _dumpGeneration = 0;
  Worker? _findWorker;
  Future<void>? _patternInFlight;
  Future<void>? _dumpInFlight;

  /// True while the find-device test runs.
  bool get findBusy =>
      findState.value == DiagnosticsPageState.findConnecting ||
      findState.value == DiagnosticsPageState.findBuzzing;

  /// True while the pattern test runs.
  bool get patternBusy =>
      patternState.value == DiagnosticsPageState.patternBuzzing;

  /// True while the dump runs.
  bool get dumpBusy =>
      dumpState.value == DiagnosticsPageState.dumpConnecting ||
      dumpState.value == DiagnosticsPageState.dumpFetching;

  /// True while any test runs; the other tests are refused meanwhile.
  bool get busy => findBusy || patternBusy || dumpBusy;

  /// The one state OpenPencil draws, from the most recent test.
  ///
  /// Priority: a running dump, then the dump's last result, then the pattern
  /// test, then the find test, then idle. The last two groups only show when
  /// the dump has not run, because the dump card keeps its result once it has.
  DiagnosticsPageState get state {
    final dump = dumpState.value;
    if (dump != null) return dump;
    final pattern = patternState.value;
    if (pattern != null) return pattern;
    return findState.value ?? DiagnosticsPageState.idle;
  }

  @override
  void onInit() {
    super.onInit();
    // The limit, the strap's own stop and a dropped link end Find too.
    _findWorker = ever(_find.finding, (_) => _showFind());
    unawaited(loadDetails());
  }

  @override
  void onClose() {
    _findWorker?.dispose();
    _dumpGeneration++;
    _dump.stop();
    super.onClose();
  }

  /// Reads the session card values: battery, MAC and the last sync time.
  ///
  /// Each read is best effort; a failure leaves its value empty and the page
  /// stays usable. An older set of reads never replaces a newer one.
  Future<void> loadDetails() async {
    final generation = ++_detailsGeneration;
    status.value = LoadStatus.loading;
    final battery = await _bestEffort(_auth.readBattery);
    final mac = await _bestEffort(_auth.readMac);
    final lastFetch = await _bestEffort(_auth.readLastFetchAt);
    if (generation != _detailsGeneration) return;
    batteryPercent.value = battery;
    strapMac.value = mac;
    lastSyncedAt.value = lastFetch;
    status.value = LoadStatus.ready;
  }

  /// One session card read; a failure gives null, never stops the others.
  static Future<T?> _bestEffort<T>(Future<T?> Function() read) async {
    try {
      return await read();
    } catch (_) {
      return null;
    }
  }

  /// Minutes since the last sync, or null when the time is unknown.
  int? get minutesSinceSync {
    final at = lastSyncedAt.value;
    if (at == null) return null;
    final minutes = _now().difference(at).inMinutes;
    return minutes < 0 ? 0 : minutes;
  }

  /// The last four characters of the strap MAC, or null when it is unknown.
  String? get macTail {
    final mac = strapMac.value;
    if (mac == null) return null;
    final digits = mac.replaceAll(':', '');
    if (digits.length < 4) return null;
    return digits.substring(digits.length - 4);
  }

  /// True while the strap has a live connection.
  bool get linked => _band.snapshot.value.isConnected;

  /// True while the Find buzz runs, so the card can stop it.
  bool get findRunning => _find.finding.value;

  /// Starts the Find buzz of the strap service, or stops it while it runs.
  ///
  /// A start failure sets [findState] to [DiagnosticsPageState.findError]; a
  /// stop, the 60 s limit or the strap's own stop set
  /// [DiagnosticsPageState.findDone].
  Future<void> buzzFind() async {
    if (_find.finding.value) {
      await _find.stop();
      _showFind();
      return;
    }
    findState.value = DiagnosticsPageState.findConnecting;
    await _find.start();
    _showFind();
  }

  /// Draws the find test from the service: buzzing while it runs, an error
  /// after a failed command, done after a stop.
  void _showFind() {
    if (_find.finding.value) {
      findState.value = DiagnosticsPageState.findBuzzing;
    } else if (_find.failure.value != null) {
      findState.value = DiagnosticsPageState.findError;
    } else if (findState.value != null) {
      findState.value = DiagnosticsPageState.findDone;
    }
  }

  /// Sends the app-alerts pattern to the motor.
  ///
  /// A second call while one runs returns the running one. A failure sets
  /// [patternState] to [DiagnosticsPageState.patternError]; retrying sends
  /// the same pattern again.
  Future<void> buzzPattern() {
    final open = _patternInFlight;
    if (open != null) return open;
    final call = _buzzPattern().whenComplete(() => _patternInFlight = null);
    _patternInFlight = call;
    return call;
  }

  Future<void> _buzzPattern() async {
    _band.endOwnerHold();
    patternState.value = DiagnosticsPageState.patternBuzzing;
    try {
      await _band.withLink<void>(BandSessionOp.motorProof, (link) async {
        await _patterns.buzz(
          link,
          slot: VibrationSlot.appAlerts,
          pattern: testPattern,
        );
      });
      await Future<void>.delayed(testPattern.playTime);
      patternState.value = null;
    } catch (_) {
      patternState.value = DiagnosticsPageState.patternError;
    }
  }

  /// Starts one raw dump.
  ///
  /// A second call while one runs returns the running one. Progress lines
  /// and counts only apply to the run that started them. A result with a
  /// stop keeps the partial zip and shows [DiagnosticsPageState.dumpPartial]
  /// (or [DiagnosticsPageState.dumpError] when no type was read); a thrown
  /// error shows [DiagnosticsPageState.dumpError] and keeps the log lines.
  /// Retrying starts a fresh run and clears the log.
  Future<void> startDump() {
    final open = _dumpInFlight;
    if (open != null) return open;
    final call = _runDump().whenComplete(() => _dumpInFlight = null);
    _dumpInFlight = call;
    return call;
  }

  Future<void> _runDump() async {
    final generation = ++_dumpGeneration;
    dumpState.value = DiagnosticsPageState.dumpConnecting;
    dumpLog.clear();
    dumpTypesDone.value = null;
    dumpTypesTotal.value = null;
    dumpCode.value = null;
    dumpBytes.value = null;
    dumpResult.value = null;
    dumpStopReason.value = null;
    try {
      _band.endOwnerHold();
      final result = await _dump.run(
        onProgress: (progress) {
          if (generation != _dumpGeneration) return;
          dumpState.value = DiagnosticsPageState.dumpFetching;
          dumpTypesDone.value = progress.typesDone;
          dumpTypesTotal.value = progress.typesTotal;
          dumpCode.value = progress.code;
          dumpBytes.value = progress.bytes;
          _log(
            progress.code == null
                ? '${progress.typesDone}/${progress.typesTotal} · '
                      '${progress.bytes} B'
                : '${progress.code} · ${progress.typesDone}/'
                      '${progress.typesTotal} · ${progress.bytes} B',
          );
        },
      );
      if (generation != _dumpGeneration) return;
      dumpResult.value = result;
      _log(
        '${result.typesRead}/${result.typesOffered ?? result.types.length}'
        ' · ${result.zipBytes} B',
      );
      final stop = result.stop;
      if (stop == null) {
        dumpState.value = DiagnosticsPageState.dumpDone;
        _log('saved to device');
      } else {
        dumpStopReason.value = stop.reason.name;
        dumpState.value = result.typesRead == 0
            ? DiagnosticsPageState.dumpError
            : DiagnosticsPageState.dumpPartial;
        _log('stopped at ${stop.atType ?? 'start'} (${stop.reason.name})');
      }
    } catch (error) {
      if (generation != _dumpGeneration) return;
      dumpStopReason.value = error is BandUnavailable
          ? error.message
          : '$error';
      dumpState.value = DiagnosticsPageState.dumpError;
      _log('failed: $dumpStopReason');
    }
  }

  /// Asks the running dump to stop after the type being read. Does nothing
  /// when no dump runs.
  void stopDump() => _dump.stop();

  void _log(String text) {
    dumpLog.add(DumpLogLine(_now(), text));
  }
}
