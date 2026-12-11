import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/data/models/json_converters.dart';

part 'export_job.g.dart';

/// Where an export job is: packing the zip, ready to download, or stopped.
///
/// A state the app does not know parses as null, so a new server state never
/// crashes the Backup screen.
enum ExportState {
  @JsonValue('running')
  running,
  @JsonValue('ready')
  ready,
  @JsonValue('failed')
  failed,
}

/// One day of the 30-day copy history: the instant the copy was made, whether
/// it was written, and the counts the restore reports.
@JsonSerializable()
class ExportRun {
  const ExportRun({
    required this.at,
    required this.ok,
    this.errorCode,
    this.records = 0,
    this.settings = 0,
    this.skipped = 0,
    this.sizeBytes,
    this.tableCount,
  });

  /// When the copy was made, as a UTC instant.
  @UtcDateTimeConverter()
  final DateTime at;

  /// True when the copy was written; false when that day's run failed.
  final bool ok;

  /// Why the run failed, such as `folder_missing`; null when it was ok.
  final String? errorCode;

  /// Records the copy holds, for the restore's RECORDS count.
  @JsonKey(defaultValue: 0)
  final int records;

  /// Settings entries the copy holds.
  @JsonKey(defaultValue: 0)
  final int settings;

  /// Records the restore skipped because they were already on the phone.
  @JsonKey(defaultValue: 0)
  final int skipped;

  /// The zip's size; null when the server did not report one.
  @JsonKey(includeIfNull: false)
  final int? sizeBytes;

  /// The CSV tables inside the zip; null when the server did not report one.
  @JsonKey(includeIfNull: false)
  final int? tableCount;

  /// The Asia/Kolkata day the copy belongs to, for the restore rows.
  String get dayKey => dayKeyFor(istWallClock(at));

  /// The name the phone gives this copy, such as `hl-2026-12-05.zip`.
  String get fileName => 'hl-$dayKey.zip';

  factory ExportRun.fromJson(Map<String, dynamic> json) =>
      _$ExportRunFromJson(json);

  Map<String, dynamic> toJson() => _$ExportRunToJson(this);
}

/// `POST /api/exports` and `GET /api/exports/{jobId}`: one export job, its
/// progress, the ready zip and the 30-day copy history the Backup screen and
/// the Data page draw.
///
/// [runs30] is newest first. [tables] names the CSV tables inside the zip, in
/// Packing order.
@JsonSerializable()
class ExportJob {
  /// The server code that marks a run the owner stopped, which is not a
  /// failure.
  static const String cancelledCode = 'cancelled';

  const ExportJob({
    required this.jobId,
    this.state,
    this.percent = 0,
    this.url,
    this.sizeBytes,
    this.tableCount = 0,
    this.tables = const [],
    this.error,
    this.runs30 = const [],
  });

  final String jobId;

  /// The job's state; null for a state this build does not know.
  @JsonKey(
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
    includeIfNull: false,
  )
  final ExportState? state;

  /// Packing progress from 0 to 100.
  @JsonKey(defaultValue: 0)
  final int percent;

  /// The ready zip's download URL; null until the job is ready.
  @JsonKey(includeIfNull: false)
  final String? url;

  /// The zip's size in bytes; null until the job is ready.
  @JsonKey(includeIfNull: false)
  final int? sizeBytes;

  /// How many CSV tables the zip holds.
  @JsonKey(defaultValue: 0)
  final int tableCount;

  /// The CSV tables the job packs, in the order it packs them.
  final List<String> tables;

  /// Why the job failed, such as `folder_missing`; null when it did not.
  final String? error;

  /// The last 30 days of copies, newest first.
  final List<ExportRun> runs30;

  /// True while the job packs its zip.
  bool get isRunning => state == ExportState.running;

  /// True when the zip is ready to download.
  bool get isReady => state == ExportState.ready;

  /// True when the job stopped with an error.
  bool get isFailed => state == ExportState.failed;

  /// How many tables packing has finished, from [percent] and [tableCount].
  int get packedTables {
    if (tableCount <= 0) return 0;
    final done = (percent.clamp(0, 100) * tableCount) ~/ 100;
    return done > tableCount ? tableCount : done;
  }

  /// The newest run of any outcome; null when a copy was never made.
  ExportRun? get lastRun => runs30.isEmpty ? null : runs30.first;

  /// The copies that were written, newest first.
  List<ExportRun> get copies => [
    for (final run in runs30)
      if (run.ok) run,
  ];

  /// The newest copy that was written; null when there is none.
  ExportRun? get lastCopy {
    for (final run in runs30) {
      if (run.ok) return run;
    }
    return null;
  }

  /// How many of the 30 days hold a copy.
  int get savedCount {
    var count = 0;
    for (final run in runs30) {
      if (run.ok) count++;
    }
    return count;
  }

  /// How many of the 30 days missed their copy.
  int get missedCount => runs30.length - savedCount;

  /// The size the last copy wrote, falling back to the job's own size.
  int? get lastCopyBytes => lastCopy?.sizeBytes ?? sizeBytes;

  /// The file the last copy was written as; null when there is no copy.
  String? get lastCopyFileName => lastCopy?.fileName;

  factory ExportJob.fromJson(Map<String, dynamic> json) =>
      _$ExportJobFromJson(json);

  Map<String, dynamic> toJson() => _$ExportJobToJson(this);
}
