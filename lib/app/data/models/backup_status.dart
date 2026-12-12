import 'package:heliolytics/app/data/models/export_job.dart';

/// What the Data row and the Backup screen say about the daily copy, told
/// apart so both read the same rule.
///
/// The server's codes decide a failed run: `cancelled` is its own outcome, not
/// a failure. A run whose age or outcome is unknown is [notRun] until one exists.
enum BackupOutcome {
  /// No run was ever made, or the folder is not set yet.
  notRun,

  /// The newest run wrote its copy.
  saved,

  /// The newest run failed for any reason but a cancel.
  failed,

  /// The newest run was stopped by the owner.
  cancelled,

  /// The status could not be read, so the last known run is not refreshed.
  unavailable,
}

/// How the daily backup is doing, shared by the Settings hub's Data row and
/// the Backup page so both read the same rule.
///
/// [job] is the last known export status; a failed read keeps it and sets
/// [stale] instead of dropping it.
class BackupStatus {
  const BackupStatus({this.job, this.folder, this.stale = false});

  /// The export status; null before the first job was started.
  final ExportJob? job;

  /// The folder the owner chose on this phone; null when none is set.
  final String? folder;

  /// True when the newest status read failed and [job] is the last known one.
  final bool stale;

  /// True when a folder is set.
  bool get hasFolder => folder != null && folder!.trim().isNotEmpty;

  /// The newest run, whether it was written or not.
  ExportRun? get lastRun => job?.lastRun;

  /// The one outcome both views read.
  BackupOutcome get outcome =>
      stale ? BackupOutcome.unavailable : lastKnownOutcome;

  /// The outcome of the last run this status holds, read even when the newest
  /// status read failed; a row shows it with a not-refreshed mark.
  BackupOutcome get lastKnownOutcome {
    final run = lastRun;
    if (run == null) return BackupOutcome.notRun;
    if (run.ok) return BackupOutcome.saved;
    if (run.errorCode == ExportJob.cancelledCode) {
      return BackupOutcome.cancelled;
    }
    return BackupOutcome.failed;
  }

  /// True when the last run wrote its copy.
  bool get backedUp => hasFolder && outcome == BackupOutcome.saved;

  /// True when the Data row counts as one of the hub's fixes: no folder, a
  /// failed run, or a status that could not be read.
  bool get needsFix =>
      !hasFolder ||
      outcome == BackupOutcome.failed ||
      outcome == BackupOutcome.unavailable;
}
