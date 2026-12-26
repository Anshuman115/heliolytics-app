import 'package:intl/intl.dart';

import 'package:heliolytics/data/services/sync/sync_kinds.dart';
import 'package:heliolytics/data/services/sync/sync_run.dart';

/// The words Sync details puts around its rows.
abstract final class SyncKindsCopy {
  static const String title = 'Sync details';
  static const String retry = 'Retry';
  static const String failed = 'Failed';

  // What a screen reader calls the dot before a kind.
  static const String synced = 'Synced';
  static const String reading = 'Reading';
  static const String waiting = 'Waiting';
  static const String uploading = 'Uploading';
  static const String uploadingNote =
      'Sending the data saved on this phone to your server. '
      'The strap is not being read.';
  static const String dash = '\u2014';
  static const String separator = ' \u00b7 ';

  static final NumberFormat _grouped = NumberFormat.decimalPattern('en_US');

  /// `3/16`, the big count above the list.
  static String heroCount(SyncKindsSnapshot kinds) =>
      '${kinds.position}/${kinds.total}';

  /// `sleep`, the chip beside the count while a kind is pulling.
  static String pullingChip(SyncKind? kind) =>
      kind == null ? 'syncing' : kind.label.toLowerCase();

  /// `1 failed`, the chip beside the count after a run.
  static String failedChip(int count) => '$count failed';

  /// `1 kind failed` or `2 kinds failed`.
  static String failedTitle(int count) =>
      count == 1 ? '1 kind failed' : '$count kinds failed';

  /// `Breathing rate \u00b7 rest synced`; names what is left when the run did
  /// not reach every kind, and the count when more than one failed.
  static String failedLine(SyncKindsSnapshot kinds) {
    final failed = kinds.failed;
    final first = failed.first.kind.label;
    final head = failed.length == 1 ? first : '$first +${failed.length - 1}';
    final waiting = kinds.entries
        .where((e) => e.status == SyncKindStatus.waiting)
        .length;
    final tail = waiting == 0 ? 'rest synced' : '$waiting not reached';
    return '$head \u00b7 $tail';
  }

  /// The number at the end of a finished row: rows the server stored, or the
  /// size of what the strap gave while the upload has not answered.
  static String count(SyncKindEntry entry) {
    final rows = entry.rows;
    if (rows != null) return _grouped.format(rows);
    return size(entry.bytes);
  }

  /// Confirmed transfer for the kind being read: `12 pages \u00b7 1.1 MB`.
  /// The page count is real, so there is no made-up percentage.
  static String active(SyncRunSnapshot run) =>
      '${pages(run.pages)}$separator${size(run.bytes)}';

  /// `1 page` or `12 pages`.
  static String pages(int count) => count == 1 ? '1 page' : '$count pages';

  /// `812 B`, `42 KB` or `3.1 MB`.
  static String size(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}
