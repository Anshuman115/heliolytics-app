import 'package:json_annotation/json_annotation.dart';

part 'backup_schedule_status.g.dart';

/// Whether the phone accepted the daily charging schedule.
///
/// The app cannot register a daily background job yet, so
/// `BackupCapabilitiesService` reads the `backup-schedule` capability until
/// the scheduler exists.
@JsonSerializable()
class BackupScheduleStatus {
  const BackupScheduleStatus({required this.scheduled});

  /// True when the phone will run the daily copy while charging.
  final bool scheduled;

  factory BackupScheduleStatus.fromJson(Map<String, dynamic> json) =>
      _$BackupScheduleStatusFromJson(json);

  Map<String, dynamic> toJson() => _$BackupScheduleStatusToJson(this);
}
