import 'package:json_annotation/json_annotation.dart';

part 'import_result.g.dart';

/// `POST /api/imports`: what restoring a copy put back.
///
/// The import is idempotent: records already on the phone are counted in
/// [skipped] and nothing is deleted.
@JsonSerializable()
class ImportResult {
  const ImportResult({
    required this.records,
    required this.settings,
    required this.skipped,
  });

  /// Records the copy added.
  @JsonKey(defaultValue: 0)
  final int records;

  /// Settings the copy restored.
  @JsonKey(defaultValue: 0)
  final int settings;

  /// Records the server skipped because the phone already had them.
  @JsonKey(defaultValue: 0)
  final int skipped;

  /// True when the copy added nothing new.
  bool get nothingNew => records == 0 && settings == 0;

  factory ImportResult.fromJson(Map<String, dynamic> json) =>
      _$ImportResultFromJson(json);

  Map<String, dynamic> toJson() => _$ImportResultToJson(this);
}
