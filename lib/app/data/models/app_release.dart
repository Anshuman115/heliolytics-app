import 'package:json_annotation/json_annotation.dart';

part 'app_release.g.dart';

/// `GET /api/releases/latest`: the newest app release, its notes, and the APK
/// the phone downloads, checks and installs itself.
///
/// A field the server leaves out stays null, so a release that names no APK
/// (for example one only on the store) never crashes the Updates screen.
@JsonSerializable()
class AppRelease {
  const AppRelease({
    required this.version,
    this.notes = const <String>[],
    this.apkUrl,
    this.sizeBytes,
    this.sha256,
    this.signingCert,
  });

  /// The release's version, such as `1.9.2`.
  final String version;

  /// What changed, one line per note.
  @JsonKey(defaultValue: <String>[])
  final List<String> notes;

  /// Where the phone downloads the APK; null when the release has none.
  @JsonKey(includeIfNull: false)
  final String? apkUrl;

  /// The APK's size in bytes; null when the server did not report one.
  @JsonKey(includeIfNull: false)
  final int? sizeBytes;

  /// The APK's sha256 as 64 lowercase hex characters, for the phone's
  /// checksum check.
  @JsonKey(includeIfNull: false)
  final String? sha256;

  /// The signing certificate the phone checks the APK against, such as
  /// `sha256:11aa22bb33cc`.
  @JsonKey(includeIfNull: false)
  final String? signingCert;

  /// True when the release carries an APK the phone can download.
  bool get hasApk => apkUrl != null && apkUrl!.isNotEmpty;

  /// True when the release names both the checksum and the signing
  /// certificate, so the phone can verify the APK before installing it.
  bool get isVerifiable =>
      hasApk && (sha256 ?? '').isNotEmpty && (signingCert ?? '').isNotEmpty;

  factory AppRelease.fromJson(Map<String, dynamic> json) =>
      _$AppReleaseFromJson(json);

  Map<String, dynamic> toJson() => _$AppReleaseToJson(this);
}
