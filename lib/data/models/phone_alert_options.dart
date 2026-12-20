import 'package:json_annotation/json_annotation.dart';

part 'phone_alert_options.g.dart';

/// The phone settings behind Strap › Phone alert options: quiet hours, whether
/// calls are quieted too, the call buzz length and the app buzz pattern.
///
/// The app has no settings source for most of these yet, so the
/// `strap-phone-alert-options` capability supplies the values and
/// `PhoneAlertOptionsStorage` keeps the ones the owner saves.
@JsonSerializable()
class PhoneAlertOptions {
  const PhoneAlertOptions({
    this.quietHours,
    this.callsToo,
    this.callBuzz,
    this.appBuzz,
  });

  /// Null when the phone has no quiet hours choice.
  @JsonKey(includeIfNull: false)
  final QuietHours? quietHours;

  /// True when calls are quieted during quiet hours too.
  @JsonKey(includeIfNull: false)
  final bool? callsToo;

  /// Null when the phone has no call buzz choice.
  @JsonKey(includeIfNull: false)
  final CallBuzz? callBuzz;

  /// Null when the phone has no app buzz choice.
  @JsonKey(includeIfNull: false)
  final AppBuzz? appBuzz;

  factory PhoneAlertOptions.fromJson(Map<String, dynamic> json) =>
      _$PhoneAlertOptionsFromJson(json);

  Map<String, dynamic> toJson() => _$PhoneAlertOptionsToJson(this);
}

/// The quiet window the owner picks, as local clock times.
@JsonSerializable()
class QuietHours {
  const QuietHours({this.enabled, this.from, this.to});

  /// Null when the phone has no switch yet.
  @JsonKey(includeIfNull: false)
  final bool? enabled;

  /// Local `HH:MM` the quiet window starts.
  @JsonKey(includeIfNull: false)
  final String? from;

  /// Local `HH:MM` the quiet window ends; it may be before [from], which wraps
  /// past midnight.
  @JsonKey(includeIfNull: false)
  final String? to;

  factory QuietHours.fromJson(Map<String, dynamic> json) =>
      _$QuietHoursFromJson(json);

  Map<String, dynamic> toJson() => _$QuietHoursToJson(this);
}

/// The call buzz the strap plays while a call rings.
@JsonSerializable()
class CallBuzz {
  const CallBuzz({this.length, this.pulsed});

  /// A [CallBuzzLength] wire name; null when the phone has no choice.
  @JsonKey(includeIfNull: false)
  final String? length;

  /// True for pulse, false for steady.
  @JsonKey(includeIfNull: false)
  final bool? pulsed;

  factory CallBuzz.fromJson(Map<String, dynamic> json) =>
      _$CallBuzzFromJson(json);

  Map<String, dynamic> toJson() => _$CallBuzzToJson(this);
}

/// The app buzz pattern the owner picks.
@JsonSerializable()
class AppBuzz {
  const AppBuzz({this.preset, this.presets, this.customOnMs, this.customOffMs});

  /// An [AppBuzzPreset] wire name; null when the phone has no choice.
  @JsonKey(includeIfNull: false)
  final String? preset;

  /// The on and off steps of each preset, by wire name. Read from the
  /// capability; never a saved choice.
  @JsonKey(includeIfNull: false)
  final Map<String, List<int>>? presets;

  /// The custom pattern's on step in milliseconds.
  @JsonKey(includeIfNull: false)
  final int? customOnMs;

  /// The custom pattern's off step in milliseconds.
  @JsonKey(includeIfNull: false)
  final int? customOffMs;

  factory AppBuzz.fromJson(Map<String, dynamic> json) =>
      _$AppBuzzFromJson(json);

  Map<String, dynamic> toJson() => _$AppBuzzToJson(this);
}

/// How long the call buzz runs.
enum CallBuzzLength {
  five(5, '5s'),
  ten(10, '10s'),
  fifteen(15, '15s'),

  /// Buzzes until the call is answered or ends.
  untilAnswered(null, 'untilAnswered');

  const CallBuzzLength(this.seconds, this.wireName);

  /// The buzz time in seconds; null means until answered.
  final int? seconds;

  /// The stored name; never a label.
  final String wireName;

  /// The length stored as [name], or null when it is none of them.
  static CallBuzzLength? tryFromWireName(String? name) {
    for (final length in values) {
      if (length.wireName == name) return length;
    }
    return null;
  }
}

/// The app buzz patterns the owner can pick.
enum AppBuzzPreset {
  single('single'),
  double('double'),
  triple('triple'),
  long('long'),

  /// The pattern built from the custom on and off steps.
  custom('custom');

  const AppBuzzPreset(this.wireName);

  /// The stored name; never a label.
  final String wireName;

  /// The preset stored as [name], or null when it is none of them.
  static AppBuzzPreset? tryFromWireName(String? name) {
    for (final preset in values) {
      if (preset.wireName == name) return preset;
    }
    return null;
  }
}
