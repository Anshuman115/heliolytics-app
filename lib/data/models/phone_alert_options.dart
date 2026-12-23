import 'package:json_annotation/json_annotation.dart';

import 'package:heliolytics/data/models/vibration_pattern.dart';

part 'phone_alert_options.g.dart';

/// The phone settings behind Strap › Phone alert options: quiet hours, whether
/// calls are quieted too, the call buzz length and the app buzz pattern.
///
/// `PhoneAlertOptionsService` holds the defaults and keeps the choices the owner
/// saves.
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

  /// Minutes from midnight for a local `HH:MM`, or null when it is not one.
  static int? minutesOf(String hhmm) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return null;
    return hour * 60 + minute;
  }

  /// Whether the wall clock [local] is inside the window while quiet hours are
  /// on: start inclusive, end exclusive, wrapping past midnight. Equal ends
  /// are an empty window.
  bool contains(DateTime local) {
    final start = minutesOf(from ?? '');
    final end = minutesOf(to ?? '');
    if (enabled != true || start == null || end == null) return false;
    final minute = local.hour * 60 + local.minute;
    const day = 24 * 60;
    return (minute - start) % day < (end - start) % day;
  }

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

  /// The on and off steps of each preset, by wire name. From the defaults;
  /// never a saved choice.
  @JsonKey(includeIfNull: false)
  final Map<String, List<int>>? presets;

  /// The custom pattern's on step in milliseconds.
  @JsonKey(includeIfNull: false)
  final int? customOnMs;

  /// The custom pattern's off step in milliseconds.
  @JsonKey(includeIfNull: false)
  final int? customOffMs;

  /// Closes a preset that ends on a buzz. It is only a pause after the last
  /// pulse, and a pattern saved per app may not hold a zero step.
  static const int trailingOffMs = 600;

  /// [preset] as a pattern, from [presets] or the custom steps. Null when the
  /// steps are missing or not a valid pattern.
  VibrationPattern? patternFor(AppBuzzPreset preset) {
    if (preset == AppBuzzPreset.custom) {
      final on = customOnMs;
      final off = customOffMs;
      if (on == null || off == null) return null;
      return VibrationPattern.tryFrom([on, off]);
    }
    final steps = presets?[preset.wireName];
    if (steps == null) return null;
    return VibrationPattern.tryFrom(
      steps.length.isOdd ? [...steps, trailingOffMs] : steps,
    );
  }

  /// The chosen preset as a pattern, or null when none is usable.
  VibrationPattern? get pattern {
    final chosen = AppBuzzPreset.tryFromWireName(preset);
    return chosen == null ? null : patternFor(chosen);
  }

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
