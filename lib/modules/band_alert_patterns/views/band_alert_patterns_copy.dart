import 'package:heliolytics/modules/band_alert_patterns/controllers/band_alert_patterns_controller.dart';

/// The words the pattern pages put around the typed steps.
abstract final class BandAlertPatternsCopy {
  static const String removeStep = 'Remove step';
  static const String failedCaption = 'PATTERN';
  static const String failedTitle = 'Not loaded';
  static const String failedMessage = "The pattern didn't load.";
  static const String retry = 'Try again';
  static const String toastSaveFailed = "Couldn't save pattern";
  static const String whatsAppTitle = 'WhatsApp';
  static const String callTitle = 'Calls';
  static const String heroFix = 'Fix';
  static const String heroNoBuzz = 'No buzz';
  static const String heroS = 's';
  static const String ms = 'ms';

  static const String chipAppBuzz = 'app buzz';
  static const String chipEdited = 'edited';
  static const String chipInvalid = 'invalid';
  static const String chipTesting = 'testing';
  static const String chipError = 'error';
  static const String chipSaved = 'saved';
  static const String chipCallBuzz = 'call buzz';

  static const String subWhatsAppStored = 'WhatsApp pattern stored';
  static const String subCallStored = 'Call pattern stored';
  static const String subOneOutOfRange = 'One value out of range';
  static const String subBuzzing = 'Buzzing the strap now';
  static const String subNoReply = 'Strap did not reply';

  static const String timelineCaption = 'BUZZ TIMELINE';
  static const String timelineCantSave = "Can't save";
  static const String timelinePlaying = 'playing 1 / 2';
  static const String legendOn = 'On';
  static const String legendOff = 'Off';
  static const String legendWidth = 'width = ms';

  static const String pairsCaption = 'EDITABLE PAIRS';
  static const String pairsRange = '10–10000 ms';
  static const String on = 'ON';
  static const String off = 'OFF';
  static const String addPair = 'Add pair';

  static const String stripRangeOnly = '10–10000 ms only';
  static const String stripNoReply = 'Pattern sent, no reply';

  static const String testNow = 'Test now';
  static const String buzzing = 'Buzzing';
  static const String reset = 'Reset';
  static const String save = 'Save';
  static const String toastSaved = 'Pattern saved';

  static const String noteOneNudge = 'one quiet nudge';
  static const String noteFeelRhythm = 'feel the rhythm';
  static const String noteFeelIt = 'feel it';
  static const String noteTryAgain = 'try again';
  static const String noteRepeats = 'repeats while ringing';
  static const String noteShorter = 'a shorter ring';
  static const String noteLonger = 'a longer ring';

  /// The WhatsApp page title. The call page title is [callTitle].
  static String title(PatternSlot slot) =>
      slot == PatternSlot.call ? callTitle : whatsAppTitle;

  /// The big word: the total in seconds, or the state word OpenPencil draws.
  static String heroWord(PatternPageState state, double seconds) =>
      switch (state) {
        PatternPageState.invalid => heroFix,
        PatternPageState.testError => heroNoBuzz,
        _ => secondsText(seconds),
      };

  /// `0.9` or `3.1`: the total with one decimal, as OpenPencil rounds it.
  static String secondsText(double seconds) => seconds.toStringAsFixed(1);

  /// `900 ms`, the ruler end.
  static String rulerTotal(int totalMs) => '$totalMs ms';

  /// `450`, the ruler middle.
  static String rulerMiddle(int totalMs) => '${totalMs ~/ 2}';

  /// `0.9 s · 1 pair`, the timeline head's right hand text.
  static String timelineSummary(int totalMs, int pairCount) =>
      '${secondsText(totalMs / 1000)} s · ${pairWord(pairCount)}';

  /// `1.3 s · 2 pairs`.
  static String pairWord(int pairCount) =>
      pairCount == 1 ? '1 pair' : '$pairCount pairs';

  /// `0.9 s total`, for the hero line under the big word.
  static String totalText(int totalMs) =>
      '${secondsText(totalMs / 1000)} s total';

  /// What the hero line shows for each state: the pair count and total, the
  /// fixing word, the buzzing word, the no reply line, or the stored line.
  static String heroSub(
    PatternPageState state,
    PatternSlot slot,
    int pairCount,
    int totalMs,
  ) => switch (state) {
    PatternPageState.invalid => subOneOutOfRange,
    PatternPageState.testing => subBuzzing,
    PatternPageState.testError => subNoReply,
    PatternPageState.saved =>
      slot == PatternSlot.call ? subCallStored : subWhatsAppStored,
    PatternPageState.edited || PatternPageState.defaultState =>
      '${pairSummary(pairCount)} · ${totalText(totalMs)}',
  };

  /// `One pair` or `Two pairs`.
  static String pairSummary(int pairCount) => switch (pairCount) {
    1 => 'One pair',
    2 => 'Two pairs',
    3 => 'Three pairs',
    4 => 'Four pairs',
    _ => '$pairCount pairs',
  };

  /// The hand note at the foot of the page. Null draws no note.
  static String? note(
    PatternPageState state,
    PatternSlot slot,
    int pairCount,
    int totalMs,
  ) {
    if (state == PatternPageState.testing) return noteFeelIt;
    if (state == PatternPageState.testError) return noteTryAgain;
    if (slot == PatternSlot.call) {
      if (state == PatternPageState.edited) {
        if (totalMs < 3100) return noteShorter;
        if (totalMs > 3100) return noteLonger;
        return null;
      }
      if (state == PatternPageState.defaultState) return noteRepeats;
      return null;
    }
    if (state == PatternPageState.edited) {
      return pairCount == 2 ? noteFeelRhythm : null;
    }
    if (state == PatternPageState.defaultState) {
      return pairCount == 1 ? noteOneNudge : null;
    }
    return null;
  }
}
