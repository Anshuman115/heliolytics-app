import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/band_alerts_config.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/models/vibration_pattern_draft.dart';
import 'package:heliolytics/data/services/band_alerts/band_alerts_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/vibration/vibration_pattern_service.dart';

/// The pattern page states OpenPencil draws, in priority order.
enum PatternPageState {
  /// An invalid value is typed; nothing can be saved.
  invalid,

  /// The pattern is playing on the strap.
  testing,

  /// The test got no reply from the strap.
  testError,

  /// The pattern was saved.
  saved,

  /// The pattern differs from the stored one.
  edited,

  /// The stored pattern is shown unchanged.
  defaultState,
}

/// Which stored pattern a page edits.
enum PatternSlot {
  /// The WhatsApp app pattern.
  whatsApp,

  /// The pattern repeated for an incoming call.
  call,
}

/// Strap › Y5 WhatsApp pattern and Y6 Call pattern: one controller for both
/// rows, because both edit one stored pattern and test it on the strap.
///
/// The page draws what the services hold; this class keeps the typed draft,
/// names the states and sends the writes through the services, which own the
/// saved patterns and the strap link.
///
/// The page state priority is: invalid (a typed step is not a number or is
/// out of range), testing (a test buzz is open), test error (the last test got
/// no reply), saved (the last save landed), edited (the draft differs from
/// the stored pattern), default.
class BandAlertPatternsController extends GetxController {
  BandAlertPatternsController({
    required PatternSlot slot,
    required BandAlertsService alerts,
    required BandSessionService band,
    required VibrationPatternService patterns,
    String? packageId,
  }) : _slot = slot,
       _alerts = alerts,
       _band = band,
       _patterns = patterns,
       _packageId =
           packageId ?? (slot == PatternSlot.whatsApp ? whatsAppPackage : ''),
       _packageLabel = packageId == null || slot == PatternSlot.call
           ? null
           : bandAlertsSuggestedApps[packageId];

  final PatternSlot _slot;
  final String _packageId;

  /// The suggested app label for a WhatsApp edit of another app, or null
  /// when the page edits WhatsApp or the call pattern.
  final String? _packageLabel;
  final BandAlertsService _alerts;
  final BandSessionService _band;
  final VibrationPatternService _patterns;

  /// The load state of this page's own read. A failed read keeps the last
  /// service value; [load] again retries it.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// The pattern being edited.
  final Rx<VibrationPatternDraft> draft = const VibrationPatternDraft([]).obs;

  /// True after the save landed, until the next edit.
  final RxBool saved = false.obs;

  /// True after a test got no reply, until the next edit or test.
  final RxBool testFailed = false.obs;

  /// True while a test buzz is open.
  final RxBool testing = false.obs;

  /// True while a save is open.
  final RxBool saving = false.obs;

  /// True after the last save failed, until the next edit or save.
  final RxBool saveFailed = false.obs;

  /// Why the last test could not reach the strap; null when it got no reply.
  final RxnString testError = RxnString();

  /// True while the typed steps differ from the stored pattern.
  bool get dirty =>
      status.value == LoadStatus.ready && draft.value.pattern != stored;

  /// Counts loads so a slower read cannot replace a newer one.
  int _generation = 0;

  PatternSlot get slot => _slot;

  /// The package whose pattern the WhatsApp row edits.
  String get packageId => _packageId;

  /// The suggested app label for a WhatsApp edit of another app, or null
  /// when the page edits WhatsApp or the call pattern.
  String? get packageLabel => _packageLabel;

  /// The stored pattern this page edits.
  VibrationPattern get stored => switch (_slot) {
    PatternSlot.whatsApp => _alerts.appPatterns.patternFor(_packageId),
    PatternSlot.call => _alerts.callPattern.current,
  };

  /// The package the WhatsApp row edits by default.
  static const String whatsAppPackage = 'com.whatsapp';

  /// The step whose value is outside the model's range, or whose text is
  /// not a number; the first one, or null while every step is valid.
  int? get firstInvalidIndex {
    final draft = this.draft.value;
    final steps = draft.steps;
    for (var i = 0; i < steps.length; i++) {
      if (draft.outOfRangeIndexes.contains(i)) return i;
    }
    return null;
  }

  /// The pattern the strap starts with for this slot.
  VibrationSlot get vibrationSlot => switch (_slot) {
    PatternSlot.whatsApp => VibrationSlot.appAlerts,
    PatternSlot.call => VibrationSlot.incomingCall,
  };

  /// The pairs in the draft.
  int get pairCount => draft.value.pairCount;

  /// True while a step is outside the model's range or not a number.
  bool get canSave => draft.value.isValid;

  /// The total of the typed steps, for the timeline and the hero.
  int get totalMs => draft.value.totalMs;

  /// The typed steps, ON and OFF alternating.
  List<int> get steps => draft.value.stepsMs;

  /// The steps that make the pattern the strap plays, with the trailing off a
  /// buzz needs. Null while the draft is invalid.
  VibrationPattern? get buzzPattern => VibrationPattern.forBuzz(steps);

  /// True while a strap connection attempt is opening or authenticating.
  bool get linkConnecting =>
      _band.snapshot.value.isConnecting || _band.connectPhase.value != null;

  /// The page state OpenPencil draws. The first match wins:
  /// 1. a typed step is invalid,
  /// 2. a test is open,
  /// 3. the last test got no reply,
  /// 4. the last save landed,
  /// 5. the draft differs from the stored pattern,
  /// 6. the stored pattern.
  PatternPageState get pageState {
    if (!canSave) return PatternPageState.invalid;
    if (testing.value) return PatternPageState.testing;
    if (testFailed.value) return PatternPageState.testError;
    if (saved.value) return PatternPageState.saved;
    if (draft.value.pattern != stored) return PatternPageState.edited;
    return PatternPageState.defaultState;
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  @override
  void onClose() {
    _generation++;
    super.onClose();
  }

  /// Starts the pattern service if nothing did, reads the stored pattern into
  /// the draft and marks the page ready. A failure keeps the last draft and
  /// only changes [status]; [load] again retries it.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    try {
      switch (_slot) {
        case PatternSlot.whatsApp:
          await _alerts.appPatterns.ensureLoaded();
        case PatternSlot.call:
          await _alerts.callPattern.ensureLoaded();
      }
      final stored = this.stored;
      if (generation != _generation) return;
      draft.value = VibrationPatternDraft.fromPattern(stored);
      status.value = LoadStatus.ready;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Pattern read failed',
        tag: 'band_alert_patterns',
        error: error,
      );
      status.value = LoadStatus.failed;
    }
  }

  /// Replaces one step as typed and clears the saved and failed reports.
  void setStep(int index, String value) {
    if (index < 0 || index >= steps.length) return;
    _clearReports();
    draft.value = draft.value.withStep(index, value);
  }

  /// Adds a pair and clears the reports.
  void addPair() {
    _clearReports();
    draft.value = draft.value.withPair();
  }

  /// Removes one pair, keeping at least one, and clears the reports.
  void removePair(int index) {
    if (pairCount <= 1) return;
    _clearReports();
    draft.value = draft.value.withoutPair(index);
  }

  /// Returns the draft to the stored pattern.
  void reset() {
    _clearReports();
    draft.value = VibrationPatternDraft.fromPattern(stored);
  }

  /// Saves the draft through the pattern service. A second tap while a save
  /// is open does nothing; an invalid draft is not saved.
  ///
  /// A failure sets [saveFailed] and keeps the stored pattern and the draft;
  /// another tap sends the same save again.
  Future<void> save() async {
    final pattern = draft.value.pattern;
    if (pattern == null || saving.value) return;
    saving.value = true;
    saved.value = false;
    saveFailed.value = false;
    try {
      switch (_slot) {
        case PatternSlot.whatsApp:
          await _alerts.appPatterns.setPattern(_packageId, pattern);
        case PatternSlot.call:
          await _alerts.callPattern.setPattern(pattern);
      }
      saved.value = true;
    } catch (error) {
      saveFailed.value = true;
      AppLogger.instance.log(
        'Pattern save failed',
        tag: 'band_alert_patterns',
        error: error,
      );
    } finally {
      saving.value = false;
    }
  }

  /// Plays the draft on the strap for a test. A second tap while a test is
  /// open does nothing; an invalid draft is not sent.
  ///
  /// The buzz runs inside [BandSessionService.withLink] on a motor proof
  /// lease, so it waits for any other strap operation to release the link.
  /// A failure sets [testFailed] and keeps the draft; [test] again sends the
  /// same pattern.
  Future<void> test() async {
    if (!draft.value.isValid || testing.value) return;
    final pattern = buzzPattern!;
    testing.value = true;
    testFailed.value = false;
    testError.value = null;
    try {
      _band.endOwnerHold();
      await _band.withLink(
        BandSessionOp.motorProof,
        (link) => _patterns.buzz(link, slot: vibrationSlot, pattern: pattern),
      );
      await Future<void>.delayed(pattern.playTime);
    } catch (error) {
      AppLogger.instance.log(
        'Pattern test failed',
        tag: 'band_alert_patterns',
        error: error,
      );
      testError.value = error is BandUnavailable ? error.message : null;
      testFailed.value = true;
    } finally {
      testing.value = false;
    }
  }

  void _clearReports() {
    saved.value = false;
    saveFailed.value = false;
    testFailed.value = false;
    testError.value = null;
  }
}
