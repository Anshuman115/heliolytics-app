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
    this.checksumMatches = false,
    this.signatureMatches = false,
    this.installAllowed = false,
    this.installed = false,
    this.error,
  });

  /// How much of the APK is on the phone, for the progress line.
  @JsonKey(defaultValue: 0)
  final int downloadedBytes;

  /// True only when the downloaded APK's sha256 matches the release's; a
  /// reply that leaves it out reads false, so an unknown check never passes.
  @JsonKey(defaultValue: false)
  final bool checksumMatches;

  /// True only when the APK is signed by the release's certificate; a reply
  /// that leaves it out reads false.
  @JsonKey(defaultValue: false)
  final bool signatureMatches;

  /// True only when Android lets this app install packages; a reply that
  /// leaves it out reads false, so the owner is sent to allow installs
  /// instead of an install being tried.
  @JsonKey(defaultValue: false)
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
