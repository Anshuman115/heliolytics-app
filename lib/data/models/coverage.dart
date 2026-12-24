import 'package:json_annotation/json_annotation.dart';

part 'coverage.g.dart';

/// A count against the minimum an estimate needs.
@JsonSerializable()
class Coverage {
  const Coverage({required this.n, required this.of});

  final int n;
  final int of;

  factory Coverage.fromJson(Map<String, dynamic> json) =>
      _$CoverageFromJson(json);

  Map<String, dynamic> toJson() => _$CoverageToJson(this);
}
