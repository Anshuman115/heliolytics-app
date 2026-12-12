import 'package:json_annotation/json_annotation.dart';

part 'app_update_capability.g.dart';

/// What the phone can do with an app update once the APK is on it:
/// downloading it, checking its checksum and signature, installing it, and
/// letting the owner allow installs.
///
/// The APK download, the checksum and signature checks and the install run on
/// the phone, not on the server, so `AppUpdateCapabilitiesService` reads this
/// from its capability fixture until those phone pieces exist.
@JsonSerializable()
class AppUpdateCapability {
  const AppUpdateCapability({
    this.downloadedBytes = 0,
    this.checksumMatches = true,
    this.signatureMatches = true,
    this.installAllowed = true,
    this.installed = false,
    this.error,
  });

  /// How much of the APK is on the phone, for the progress line.
  @JsonKey(defaultValue: 0)
  final int downloadedBytes;

  /// False when the downloaded APK's sha256 differs from the release's.
  @JsonKey(defaultValue: true)
  final bool checksumMatches;

  /// False when the APK is not signed by the release's certificate.
  @JsonKey(defaultValue: true)
  final bool signatureMatches;

  /// False when Android does not let this app install packages, so the owner
  /// has to allow it in settings.
  @JsonKey(defaultValue: true)
  final bool installAllowed;

  /// True once the install finished.
  @JsonKey(defaultValue: false)
  final bool installed;

  /// Why the download or install stopped, such as `checksum_mismatch`; null
  /// when nothing failed.
  @JsonKey(includeIfNull: false)
  final String? error;

  /// True when the APK is on the phone, checks out and may be installed.
  bool get isReady =>
      downloadedBytes > 0 &&
      checksumMatches &&
      signatureMatches &&
      installAllowed &&
      !installed &&
      error == null;

  /// True when the phone stopped with a failure the screen reports.
  bool get isFailed => error != null || !checksumMatches || !signatureMatches;

  factory AppUpdateCapability.fromJson(Map<String, dynamic> json) =>
      _$AppUpdateCapabilityFromJson(json);

  Map<String, dynamic> toJson() => _$AppUpdateCapabilityToJson(this);
}
