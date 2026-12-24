// ignore_for_file: deprecated_member_use

import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/core/ist_time.dart';
import 'package:heliolytics/core/widgets/components/td_pill.dart';
import 'package:heliolytics/core/widgets/td_icons.dart';
import 'package:heliolytics/modules/diagnostics/controllers/diagnostics_controller.dart';

/// The words and figures the Diagnostics page draws, per OpenPencil state.
abstract final class DiagnosticsCopy {
  static const String pillConnecting = 'Connecting…';
  static const String pillBuzzing = 'Buzzing…';
  static const String pillStop = 'Stop';
  static const String pillFindFailed = 'Find failed, retry';
  static const String pillPatternFailed = 'Pattern failed, retry';
  static const String title = 'Diagnostics';
  static const String retry = 'Retry';

  // Header action.
  static const String logsActionTooltip = 'Logs';

  // Tools.
  static const String findTool = 'Find strap';
  static const String patternTool = 'Pattern';
  static const String findActivePill = 'live';
  static const String findDonePill = 'ok';
  static const String findReady = 'Ready to buzz';
  static const String findConnecting = 'Connecting…';
  static const String findBuzzing = 'Buzzing now';
  static const String findDone = 'Last buzz just now';
  static const String findFailed = 'Send failed';
  static const String patternReady = 'Ready to send';
  static const String patternBuzzing = 'Sending pattern…';
  static const String patternFailed = 'No reply';
  static const String waiting = 'Waiting';

  // Dump card.
  static const String dumpTitle = 'Raw dump';
  static const String dumpSub = 'Fetch raw bytes for analysis.';
  static const String dumpNever = 'never';
  static const String dumpStart = 'Start dump';
  static const String dumpStartOver = 'Start over';
  static const String dumpDumping = 'Dumping';
  static const String dumpShare = 'Share';
  static const String dumpShareLogs = 'Share logs';
  static const String dumpStatsTypes = 'types';
  static const String dumpStatsComplete = 'complete';
  static const String dumpStatsPartial = 'logs only';
  static const String dumpDoneTag = 'done';
  static const String dumpErrorTag = 'error';
  static const String dumpPartialTag = 'partial';
  static const String dumpConnectingLine = 'Connecting…';
  static const String dumpConnectingHint = 'Session opens in a moment.';
  static const String dumpShareFailed =
      'The share sheet did not open. Try again.';

  // Session card.
  static const String sessionLinked = 'Strap linked';
  static const String sessionOffline = 'Strap offline';
  static const String sessionHint = 'Reconnect before testing';
  static const String percent = '%';
  static const String dash = '—';

  // Hand notes, one fixed line per state.
  static const String idleNote = 'poke with care';
  static const String findConnectingNote = 'hold still';
  static const String findBuzzingNote = 'feel that?';
  static const String findDoneNote = 'all good';
  static const String findErrorNote = 'try again';
  static const String patternBuzzingNote = 'a short test';
  static const String patternErrorNote = 'find still works';
  static const String dumpConnectingNote = 'do not lock';
  static const String dumpFetchingNote = 'keep it close';
  static const String dumpDoneNote = 'saved to device';
  static const String dumpErrorNote = 'logs kept';
  static const String dumpPartialNote = 'partial is fine';

  static final NumberFormat _grouped = NumberFormat.decimalPattern('en_US');

  /// `link`, the hero chip while the find test connects.
  static String findCodeLabel(DiagnosticsController controller) =>
      '0x${DiagnosticsController.testPattern.onOffMs.length.toRadixString(16)}';

  /// The find card pill: the endpoint while idle or waiting, `live` while
  /// buzzing, `ok` after a finished buzz.
  static String? findPill(DiagnosticsController controller) {
    final find = controller.findState.value;
    if (find == DiagnosticsPageState.findBuzzing) return findActivePill;
    if (find == DiagnosticsPageState.findDone) return findDonePill;
    if (find == DiagnosticsPageState.findConnecting ||
        find == DiagnosticsPageState.findError) {
      return null;
    }
    return '0x1a';
  }

  /// The pattern card pill: the endpoint while idle, `live` while buzzing.
  static String? patternPill(DiagnosticsController controller) {
    final pattern = controller.patternState.value;
    if (pattern == DiagnosticsPageState.patternBuzzing) {
      return findActivePill;
    }
    if (pattern == DiagnosticsPageState.patternError) return null;
    return '18';
  }

  /// The session card's second line: the sync age and the MAC tail, or the
  /// reconnect hint when the strap is not linked.
  static String sessionLine(DiagnosticsController controller) {
    final minutes = controller.minutesSinceSync;
    final tail = controller.macTail;
    if (!controller.linked || (minutes == null && tail == null)) {
      return sessionHint;
    }
    final bits = <String>[
      if (minutes != null) 'Synced ${minutes}m ago',
      if (tail != null) '..$tail',
    ];
    return bits.join(' · ');
  }

  /// `[12:04:19] 60/255 · 21 KB`, in IST.
  static String dumpLogLine(DumpLogLine line) =>
      '[${clockHms(line.at)}] ${line.text}';

  /// `12:04:19` in IST.
  static String clockHms(DateTime at) {
    final w = istWallClock(at);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(w.hour)}:${two(w.minute)}:${two(w.second)}';
  }

  /// `60 / 255`, or null before the first progress.
  static String? progressCount(DiagnosticsController controller) {
    final done = controller.dumpTypesDone.value;
    final total = controller.dumpTypesTotal.value;
    if (done == null || total == null) return null;
    return '$done / $total';
  }

  /// `24%` of the dump read, or null before progress.
  static int? progressPercent(DiagnosticsController controller) {
    final done = controller.dumpTypesDone.value;
    final total = controller.dumpTypesTotal.value;
    if (done == null || total == null || total == 0) return null;
    return (done * 100 / total).round();
  }

  /// `86 KB`, the dump size the way the stats strip draws it.
  static String size(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  /// `1,284`, the grouped count OpenPencil draws.
  static String grouped(int value) => _grouped.format(value);

  /// The hero chip's label and icon for [state].
  static ({String label, IconData icon}) heroChip(
    DiagnosticsPageState state,
    DiagnosticsController controller,
  ) {
    return switch (state) {
      DiagnosticsPageState.idle => (
        label: '3 tools',
        icon: TdIcons.flaskConical,
      ),
      DiagnosticsPageState.findConnecting => (
        label: 'find',
        icon: TdIcons.loader,
      ),
      DiagnosticsPageState.findBuzzing => (
        label: '0x001a',
        icon: TdIcons.radio,
      ),
      DiagnosticsPageState.findDone => (label: 'done', icon: TdIcons.check),
      DiagnosticsPageState.findError => (
        label: '0x001a',
        icon: TdIcons.triangleAlert,
      ),
      DiagnosticsPageState.patternBuzzing => (
        label: '0x0018',
        icon: TdIcons.audioWaveform,
      ),
      DiagnosticsPageState.patternError => (
        label: '0x0018',
        icon: TdIcons.triangleAlert,
      ),
      DiagnosticsPageState.dumpConnecting => (
        label: 'start',
        icon: TdIcons.download,
      ),
      DiagnosticsPageState.dumpFetching => (
        label: progressCount(controller) ?? 'start',
        icon: TdIcons.download,
      ),
      DiagnosticsPageState.dumpDone => (label: 'types', icon: TdIcons.check),
      DiagnosticsPageState.dumpError => (
        label: 'dump',
        icon: TdIcons.triangleAlert,
      ),
      DiagnosticsPageState.dumpPartial => (
        label: 'logs',
        icon: TdIcons.fileText,
      ),
    };
  }

  /// Whether the hero chip is the accent treatment.
  static bool heroChipAccent(DiagnosticsPageState state) => switch (state) {
    DiagnosticsPageState.idle || DiagnosticsPageState.findConnecting => false,
    _ => true,
  };

  /// The dump card's right-hand tag for the state it is in.
  static String? dumpTag(DiagnosticsController controller) {
    return switch (controller.dumpState.value) {
      DiagnosticsPageState.dumpConnecting ||
      DiagnosticsPageState.dumpFetching => progressHeadText(controller),
      DiagnosticsPageState.dumpDone => dumpDoneTag,
      DiagnosticsPageState.dumpError => dumpErrorTag,
      DiagnosticsPageState.dumpPartial => dumpPartialTag,
      _ => dumpNever,
    };
  }

  /// `0 / 255` while connecting, `24%` while fetching.
  static String? progressHeadText(DiagnosticsController controller) {
    if (controller.dumpState.value == DiagnosticsPageState.dumpConnecting) {
      return progressCount(controller) ?? '0 / 255';
    }
    final pct = progressPercent(controller);
    return pct == null ? null : '$pct$percent';
  }

  /// The hero word OpenPencil draws for each state.
  static String heroWord(
    DiagnosticsPageState state,
    DiagnosticsController controller,
  ) {
    return switch (state) {
      DiagnosticsPageState.idle => 'Test',
      DiagnosticsPageState.findConnecting => 'Link',
      DiagnosticsPageState.findBuzzing => 'Buzz',
      DiagnosticsPageState.findDone => 'Sent',
      DiagnosticsPageState.findError => 'Lost',
      DiagnosticsPageState.patternBuzzing => 'Buzz',
      DiagnosticsPageState.patternError => 'No buzz',
      DiagnosticsPageState.dumpConnecting => 'Dump',
      DiagnosticsPageState.dumpFetching => controller.dumpCode.value ?? 'Dump',
      DiagnosticsPageState.dumpDone => grouped(
        controller.dumpResult.value?.typesRead ?? 0,
      ),
      DiagnosticsPageState.dumpError => 'Broke',
      DiagnosticsPageState.dumpPartial => 'Partial',
    };
  }

  /// The hero sub OpenPencil draws for each state.
  static String heroSub(
    DiagnosticsPageState state,
    DiagnosticsController controller,
  ) {
    return switch (state) {
      DiagnosticsPageState.idle => 'Buzz or dump the strap',
      DiagnosticsPageState.findConnecting => 'Opening strap session',
      DiagnosticsPageState.findBuzzing => 'Buzzes until you stop it',
      DiagnosticsPageState.findDone => 'Strap stayed connected',
      DiagnosticsPageState.findError => 'Strap did not reply',
      DiagnosticsPageState.patternBuzzing => 'App pattern on the motor',
      DiagnosticsPageState.patternError => 'Helio may skip this endpoint',
      DiagnosticsPageState.dumpConnecting => 'Opening a dedicated session',
      DiagnosticsPageState.dumpFetching =>
        'Reading type code ${controller.dumpCode.value ?? ''}'.trim(),
      DiagnosticsPageState.dumpDone => 'Dump finished cleanly',
      DiagnosticsPageState.dumpError =>
        dumpErrorLine(controller) ?? 'The dump stopped',
      DiagnosticsPageState.dumpPartial =>
        'Stopped at ${controller.dumpResult.value?.stop?.atType ?? 'start'}'
            ' · ${controller.dumpResult.value?.typesRead ?? 0} types',
    };
  }

  /// The stop or failure line the dump error frame draws: the stop reason,
  /// or the thrown error, as the controller recorded it.
  static String? dumpErrorLine(DiagnosticsController controller) {
    final reason = controller.dumpStopReason.value;
    if (reason == null) return null;
    return reason;
  }

  /// The hand note for [state].
  static String note(DiagnosticsPageState state) => switch (state) {
    DiagnosticsPageState.idle => idleNote,
    DiagnosticsPageState.findConnecting => findConnectingNote,
    DiagnosticsPageState.findBuzzing => findBuzzingNote,
    DiagnosticsPageState.findDone => findDoneNote,
    DiagnosticsPageState.findError => findErrorNote,
    DiagnosticsPageState.patternBuzzing => patternBuzzingNote,
    DiagnosticsPageState.patternError => patternErrorNote,
    DiagnosticsPageState.dumpConnecting => dumpConnectingNote,
    DiagnosticsPageState.dumpFetching => dumpFetchingNote,
    DiagnosticsPageState.dumpDone => dumpDoneNote,
    DiagnosticsPageState.dumpError => dumpErrorNote,
    DiagnosticsPageState.dumpPartial => dumpPartialNote,
  };

  /// The problem banner's title and sub for the find error.
  static ({String title, String sub}) findErrorBanner = (
    title: 'No answer',
    sub: 'Find-device send failed',
  );

  /// The problem banner's title and sub for the pattern error.
  static ({String title, String sub}) patternErrorBanner = (
    title: 'Pattern failed',
    sub: '0x0018 may be ignored',
  );
}

/// The pill tone for a tool card pill: `live` is the on-accent treatment,
/// the rest are quiet well chips.
PillTone toolPillTone(String label) =>
    label == DiagnosticsCopy.findActivePill ? PillTone.ink : PillTone.well;
