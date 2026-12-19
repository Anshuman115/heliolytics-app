import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/log_record.dart';
import 'package:heliolytics/app/modules/diagnostics/controllers/logs_controller.dart';

/// The words and figures the Logs page draws.
abstract final class LogsCopy {
  static const String title = 'Logs';
  static const String trashTooltip = 'Clear logs';
  static const String exportAll = 'Export all';
  static const String exportFailed = 'Export failed';
  static const String exportKept = 'Your logs are still here.';
  static const String clearFailedTitle = 'Clear failed';
  static const String clearFailedSub = 'Your logs are still here.';
  static const String retry = 'Retry';
  static const String emptyTitle = 'Nothing logged yet';
  static const String emptyHint = 'Run a test or sync.';
  static const String openDiagnostics = 'Open diagnostics';
  static const String emptyNote = 'quiet day';
  static const String populatedNote = 'newest first';
  static const String detailsNote = 'tap a row for details';
  static const String noResultsNote = 'try another search';
  static const String failedNote = 'try again';
  static const String entriesChip = 'entries';
  static const String emptyChip = 'empty';
  static const String allDaysSub = 'All days · newest first';
  static const String todaySub = 'Today · newest first';
  static const String nothingSub = 'Nothing logged yet';
  static const String noResultsSub = 'No matching entries';
  static const String loadFailedSub = 'Logs unavailable';
  static const String searchHint = 'Search logs';
  static const String noResultsTitle = 'No logs match';
  static const String noResultsHint = 'Try a different search or filter.';
  static const String clearFilters = 'Clear filters';
  static const String loadFailedCaption = 'LOGS';
  static const String loadFailedTitle = "Logs didn't load";
  static const String loadFailedHint = 'The stored logs could not be read.';

  static final NumberFormat _grouped = NumberFormat.decimalPattern('en_US');
  static final DateFormat _day = DateFormat('d MMM');

  /// `1,284`, the grouped count OpenPencil draws.
  static String grouped(int value) => _grouped.format(value);

  /// The hero count: visible entries under the current search and chip.
  static String heroCount(LogsController controller) =>
      grouped(controller.entries.length);

  /// `30 Nov`, the IST calendar day header.
  static String dayLabel(DateTime day) => _day.format(day);

  /// The line under the hero: today, all days or the current empty reason.
  static String heroSub(LogsController controller) {
    switch (controller.state) {
      case LogsPageState.empty:
        return nothingSub;
      case LogsPageState.filtered:
        return noResultsSub;
      case LogsPageState.failed:
        return loadFailedSub;
      case LogsPageState.populated:
        if (controller.multipleDays) return allDaysSub;
        final day = controller.visibleDay;
        if (day == null) return allDaysSub;
        return controller.isToday(day)
            ? todaySub
            : '${dayLabel(day)} · newest first';
    }
  }

  /// The hand note under the list.
  static String note(LogsPageState state, {required bool multipleDays}) =>
      switch (state) {
        LogsPageState.empty => emptyNote,
        LogsPageState.filtered => noResultsNote,
        LogsPageState.failed => failedNote,
        LogsPageState.populated => multipleDays ? detailsNote : populatedNote,
      };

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

  /// The level label is the record's.
  static String levelLabel(LogRecord record) => record.levelLabel;
}
