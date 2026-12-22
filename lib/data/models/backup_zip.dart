import 'dart:convert';
import 'dart:typed_data';

import 'package:json_annotation/json_annotation.dart';

part 'backup_zip.g.dart';

/// A backup zip the phone handed over: a copy downloaded for a restore, or a
/// file the owner picked from the phone.
///
/// The app cannot download into the chosen folder or open the phone's file
/// picker yet, so `BackupCapabilitiesService` reads the `backup-zip`
/// capability until those exist.
@JsonSerializable()
class BackupZip {
  const BackupZip({
    required this.zipBase64,
    this.fileName,
    this.dayKey,
    this.sizeBytes,
  });

  /// The zip's bytes, base64 encoded so the fixture stays JSON.
  final String zipBase64;

  /// The file's name, such as `hl-2026-12-04.zip`; null for a download the
  /// restore names from its run.
  @JsonKey(includeIfNull: false)
  final String? fileName;

  /// The Asia/Kolkata day the copy belongs to; null when the name has none.
  @JsonKey(includeIfNull: false)
  final String? dayKey;

  /// The zip's size in bytes; null when the phone did not report one.
  @JsonKey(includeIfNull: false)
  final int? sizeBytes;

  /// The zip's bytes.
  Uint8List get bytes => base64Decode(zipBase64);

  /// True when the zip holds at least one byte.
  bool get hasBytes => zipBase64.isNotEmpty;

  factory BackupZip.fromJson(Map<String, dynamic> json) =>
      _$BackupZipFromJson(json);

  Map<String, dynamic> toJson() => _$BackupZipToJson(this);
}
