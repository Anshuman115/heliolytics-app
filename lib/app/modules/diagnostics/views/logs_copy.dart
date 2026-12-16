// ignore_for_file: deprecated_member_use

import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/logs_controller.dart';

/// The words and figures the Logs page draws.
abstract final class LogsCopy {
  static const String title = 'Logs';
  static const String trashTooltip = 'Clear logs';
  static const String clearFailed = 'The logs did not clear. Try again.';
  static const String emptyTitle = 'Nothing logged yet';
  static const String emptyHint = 'Run a test or sync.';
  static const String openDiagnostics = 'Open diagnostics';
  static const String emptyNote = 'quiet day';
  static const String populatedNote = 'newest first';
  static const String entriesChip = 'entries';
  static const String emptyChip = 'empty';
  static const String todaySub = 'Today · newest first';
  static const String nothingSub = 'Nothing logged yet';

  static final NumberFormat _grouped = NumberFormat.decimalPattern('en_US');

  /// `1,284`, the grouped count OpenPencil draws.
  static String grouped(int value) => _grouped.format(value);

  /// The hero count: today's entries under the current filter.
  static String heroCount(LogsController controller) =>
      grouped(controller.entries.length);

  /// `12:04` in IST.
  static String clockHm(DateTime at) {
    final w = istWallClock(at);
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(w.hour)}:${two(w.minute)}';
  }

  /// The filter chip labels, in OpenPencil's order.
  static String filterLabel(LogsFilter filter) => switch (filter) {
    LogsFilter.all => 'All',
    LogsFilter.info => 'Info',
    LogsFilter.warning => 'Warn',
    LogsFilter.error => 'Error',
  };

  /// The level label is the controller's.
  static String levelLabel(LogEntry entry) => entry.levelLabel;
}
