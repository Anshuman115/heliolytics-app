import 'package:json_annotation/json_annotation.dart';

part 'briefs.g.dart';

/// `GET /api/briefs?date=YYYY-MM-DD`: the short texts the owner's AI wrote for
/// the day. Both are null while AI is off or not set up.
@JsonSerializable()
class Briefs {
  const Briefs({
    required this.dayKey,
    this.morning,
    this.week,
    this.writing = false,
  });

  final String dayKey;
  final Brief? morning;

  /// The week that ended before this one, served on the new week's first two
  /// days only.
  final Brief? week;

  /// True while the server writes a brief that is not in this reply yet.
  final bool writing;

  factory Briefs.fromJson(Map<String, dynamic> json) => _$BriefsFromJson(json);

  Map<String, dynamic> toJson() => _$BriefsToJson(this);
}

@JsonSerializable()
class Brief {
  const Brief({required this.text});

  final String text;

  factory Brief.fromJson(Map<String, dynamic> json) => _$BriefFromJson(json);

  Map<String, dynamic> toJson() => _$BriefToJson(this);
}
