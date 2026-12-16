import 'package:json_annotation/json_annotation.dart';

part 'strap_upload_queue.g.dart';

/// How the phone reaches the internet right now.
enum UploadConnection { wifi, mobile }

/// One night in the upload queue.
@JsonSerializable()
class UploadQueueNight {
  const UploadQueueNight({
    required this.date,
    required this.kinds,
    required this.bytes,
  });

  /// The night's local day key, `YYYY-MM-DD`.
  final String date;

  /// The kinds of data the night holds, such as `sleep`, `hr` and `steps`.
  final List<String> kinds;

  /// The size of the night's data in bytes.
  final int bytes;

  factory UploadQueueNight.fromJson(Map<String, dynamic> json) =>
      _$UploadQueueNightFromJson(json);

  Map<String, dynamic> toJson() => _$UploadQueueNightToJson(this);
}

/// One of the last nights and whether the server holds it.
@JsonSerializable()
class UploadQueueDay {
  const UploadQueueDay({required this.date, required this.sent});

  /// The local day key, `YYYY-MM-DD`.
  final String date;

  /// True when the night is on the server.
  final bool sent;

  factory UploadQueueDay.fromJson(Map<String, dynamic> json) =>
      _$UploadQueueDayFromJson(json);

  Map<String, dynamic> toJson() => _$UploadQueueDayToJson(this);
}

/// What the phone does not hold about its upload queue: the nights behind the
/// waiting bytes and the last nights.
///
/// The phone keeps one frozen upload split by size, not by night, so these
/// come from the `strap-upload-queue` capability fixture. The waiting bytes,
/// progress, failure and offline state come from the sync service, and the
/// upload choices and the connection from the phone, never from here.
@JsonSerializable()
class StrapUploadQueue {
  const StrapUploadQueue({required this.nights, required this.lastNights});

  /// The nights behind the waiting upload, newest first.
  final List<UploadQueueNight> nights;

  /// The last seven nights in date order, today last.
  final List<UploadQueueDay> lastNights;

  factory StrapUploadQueue.fromJson(Map<String, dynamic> json) =>
      _$StrapUploadQueueFromJson(json);

  Map<String, dynamic> toJson() => _$StrapUploadQueueToJson(this);
}
