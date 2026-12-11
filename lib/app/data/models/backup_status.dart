import 'package:heliolytics/app/data/models/export_job.dart';

/// How the daily backup is doing, shared by the Settings hub's Data row and
/// the Data page so both read the same rule.
///
/// The backup needs a fix when no folder is chosen or the last run failed.
class BackupStatus {
  const BackupStatus({this.job, this.folder});

  /// The export status; null before the first job was started.
  final ExportJob? job;

  /// The folder the owner chose on this phone; null when none is set.
  final String? folder;

  /// True when a folder is set.
  bool get hasFolder => folder != null && folder!.trim().isNotEmpty;

  /// The newest run, whether it was written or not.
  ExportRun? get lastRun => job?.lastRun;

  /// True when the last run wrote its copy.
  bool get backedUp => hasFolder && (lastRun?.ok ?? false);

  /// True when the Data row counts as one of the hub's fixes.
  bool get needsFix => !hasFolder || lastRun?.ok == false;
}
