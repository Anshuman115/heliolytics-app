import 'package:json_annotation/json_annotation.dart';

part 'backup_save_status.g.dart';

/// Whether the phone saved a copy to the place the share sheet offered.
///
/// The app cannot write the zip through the share sheet yet, so
/// `BackupCapabilitiesService` reads the `backup-save` capability until that
/// exists.
@JsonSerializable()
class BackupSaveStatus {
  const BackupSaveStatus({required this.saved});

  /// True when the copy left the app.
  final bool saved;

  factory BackupSaveStatus.fromJson(Map<String, dynamic> json) =>
      _$BackupSaveStatusFromJson(json);

  Map<String, dynamic> toJson() => _$BackupSaveStatusToJson(this);
}
