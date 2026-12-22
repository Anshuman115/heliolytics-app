import 'package:json_annotation/json_annotation.dart';

part 'readiness_components.g.dart';

/// Readiness status reported by the backend for a day.
enum ReadinessStatus {
  @JsonValue('scored')
  scored,
  @JsonValue('calibrating')
  calibrating,
  @JsonValue('no_baseline')
  noBaseline,
  @JsonValue('no_data')
  noData;

  static ReadinessStatus fromWire(Object? raw) => switch (raw) {
    'scored' => scored,
    'calibrating' => calibrating,
    'no_baseline' => noBaseline,
    'no_data' => noData,
    _ => throw FormatException('Unknown readiness status: $raw'),
  };
}

enum ReadinessBand { good, fair, low }

/// How one contributor moved the readiness score, as the server sets it from
/// the contributor's own distance and its good direction: a higher HRV helps,
/// a higher sleeping heart rate holds back. An unknown word on the wire stays
/// null, and the app draws no state for it.
enum ContributorEffect {
  @JsonValue('helping')
  helping,
  @JsonValue('normal')
  normal,
  @JsonValue('holdingBackALittle')
  holdingBackALittle,
  @JsonValue('holdingBack')
  holdingBack,
}

/// One readiness contributor on the wire: the value the score used and its
/// distance from the 30-day baseline center. A missing input is null.
@JsonSerializable()
class ReadinessContributor {
  const ReadinessContributor({
    required this.name,
    this.value,
    this.delta,
    this.x,
    this.center,
    this.sd,
    this.n,
    this.nights,
    this.z,
    this.sub,
    this.weight,
    this.points,
    this.series7,
    this.effect,
  });

  final String name;
  final double? value;
  final double? delta;

  /// The served transformed reading the score used.
  @JsonKey(includeIfNull: false)
  final double? x;

  /// The baseline center and spread the contributor was scored against.
  @JsonKey(includeIfNull: false)
  final double? center;
  @JsonKey(includeIfNull: false)
  final double? sd;

  /// The nights counted into the baseline. [nights] is the size of the
  /// rolling window on `hrv_balance`.
  @JsonKey(includeIfNull: false)
  final int? n;
  @JsonKey(includeIfNull: false)
  final int? nights;

  /// The distance from the baseline center, in spread units. The server uses
  /// it to set [effect]; the app never derives a state from it.
  @JsonKey(includeIfNull: false)
  final double? z;

  /// The contributor's sub-score, weight and points as the server scored them.
  @JsonKey(includeIfNull: false)
  final double? sub;
  @JsonKey(includeIfNull: false)
  final double? weight;
  @JsonKey(includeIfNull: false)
  final double? points;

  /// The seven nightly values the detail chart draws, oldest first. A night
  /// with no reading stays null.
  @JsonKey(includeIfNull: false)
  final List<double?>? series7;

  /// The contributor's state word, set by the server. An unknown or absent
  /// word stays null.
  @JsonKey(
    includeIfNull: false,
    unknownEnumValue: JsonKey.nullForUndefinedEnumValue,
  )
  final ContributorEffect? effect;

  factory ReadinessContributor.fromJson(Map<String, dynamic> json) =>
      _$ReadinessContributorFromJson(json);

  Map<String, dynamic> toJson() => _$ReadinessContributorToJson(this);
}

/// Readiness explanation. The client never computes a score.
@JsonSerializable()
class ReadinessComponents {
  const ReadinessComponents({
    required this.status,
    required this.baselineNights,
    this.flags = const [],
    this.contributors = const [],
  });

  @JsonKey(fromJson: ReadinessStatus.fromWire)
  final ReadinessStatus status;
  final int baselineNights;
  @JsonKey(required: true, disallowNullValue: true)
  final List<String> flags;
  @JsonKey(name: 'components')
  final List<ReadinessContributor> contributors;

  factory ReadinessComponents.fromJson(Map<String, dynamic> json) =>
      _$ReadinessComponentsFromJson(json);

  Map<String, dynamic> toJson() => _$ReadinessComponentsToJson(this);
}
