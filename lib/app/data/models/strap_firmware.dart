import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/app/data/models/json_converters.dart';

part 'strap_firmware.g.dart';

/// The strap's firmware as the update screen draws it: what runs now, what is
/// offered, and how far an install has got.
///
/// The app cannot read a version from the strap, check Zepp for a newer one or
/// install it, so every value comes from the `strap-firmware` capability
/// fixture until those sources exist.
@JsonSerializable()
class StrapFirmware {
  const StrapFirmware({
    this.installedVersion,
    this.availableVersion,
    this.downloadBytes,
    this.installMinutes,
    this.releaseNote,
    this.installPct,
    this.error,
    this.lastCheckedAt,
  });

  /// The version running on the strap now, e.g. `v2.1.8`; null when unknown.
  @JsonKey(includeIfNull: false)
  final String? installedVersion;

  /// The newer version offered; null when the strap is up to date.
  @JsonKey(includeIfNull: false)
  final String? availableVersion;

  /// Size of the update in bytes, for the `3.4 MB` line.
  @JsonKey(includeIfNull: false)
  final int? downloadBytes;

  /// How long the install is expected to take, for `about 4 min`.
  @JsonKey(includeIfNull: false)
  final int? installMinutes;

  /// What the new version improves, e.g. `Better sleep detection`.
  @JsonKey(includeIfNull: false)
  final String? releaseNote;

  /// How far the install has got, 0 to 100; null before it starts.
  @JsonKey(includeIfNull: false)
  final int? installPct;

  /// Why the install stopped, e.g. `Link dropped`; null when nothing failed.
  @JsonKey(includeIfNull: false)
  final String? error;

  /// When the last update check ran; null when it never ran.
  @UtcDateTimeConverter()
  @JsonKey(includeIfNull: false)
  final DateTime? lastCheckedAt;

  /// True when a newer version is offered than the one installed.
  bool get hasUpdate =>
      availableVersion != null && availableVersion != installedVersion;

  /// True when the install stopped with a failure the screen reports.
  bool get isFailed => error != null;

  factory StrapFirmware.fromJson(Map<String, dynamic> json) =>
      _$StrapFirmwareFromJson(json);

  Map<String, dynamic> toJson() => _$StrapFirmwareToJson(this);
}
