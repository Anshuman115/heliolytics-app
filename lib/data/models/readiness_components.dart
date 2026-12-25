import 'package:json_annotation/json_annotation.dart';

part 'readiness_components.g.dart';

/// Readiness status reported by the backend for a day.
enum ReadinessStatus {
  @JsonValue('scored')
  scored,
  @JsonValue('no_data')
  noData;

  static ReadinessStatus fromWire(Object? raw) =>
      raw == 'scored' ? scored : noData;
}

enum ReadinessBand { good, fair, low }

/// How one reading compares with the owner's normal, as the server sets it
/// from the distance and the reading's good direction. An unknown word on the
/// wire stays null, and the app draws no state for it.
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

/// One night reading on the wire and its distance from the 30-day baseline
/// center. A missing input is null.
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
    this.series7,
    this.effect,
  });

  final String name;
  final double? value;
  final double? delta;

  /// The served transformed reading.
  @JsonKey(includeIfNull: false)
  final double? x;

  /// The baseline center and spread the reading is compared against.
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
