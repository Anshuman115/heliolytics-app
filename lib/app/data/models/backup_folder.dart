import 'package:json_annotation/json_annotation.dart';

part 'backup_folder.g.dart';

/// The folder a phone picker handed back, such as `Documents/Heliolytics`.
///
/// The app cannot open the phone's folder picker yet, so
/// `BackupCapabilitiesService` reads the `backup-folder` capability until the
/// picker exists.
@JsonSerializable()
class BackupFolder {
  const BackupFolder({required this.path});

  /// The chosen folder, as the phone shows it.
  final String path;

  factory BackupFolder.fromJson(Map<String, dynamic> json) =>
      _$BackupFolderFromJson(json);

  Map<String, dynamic> toJson() => _$BackupFolderToJson(this);
}
