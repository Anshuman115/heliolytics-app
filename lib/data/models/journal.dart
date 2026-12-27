import 'package:flutter/foundation.dart';
import 'package:json_annotation/json_annotation.dart';

part 'journal.g.dart';

/// What the server accepts for one journal day.
abstract final class JournalRules {
  /// The tags every owner has, in the order the sheet draws them.
  static const List<String> fixedTags = [
    'alcohol',
    'late_meal',
    'late_caffeine',
    'travel',
    'ill',
    'stressed',
  ];

  static const int maxTags = 8;
  static const int maxText = 500;

  static final RegExp _ownTag = RegExp(
    r'^[\p{L}\p{M}\p{Nd} -]{1,24}$',
    unicode: true,
  );

  /// The tag for what the owner typed, or null when it cannot be one. The name
  /// of a fixed tag gives that tag, so `Late meal` never counts twice.
  static String? tagFrom(String typed) {
    final tag = typed.trim().toLowerCase();
    if (!_ownTag.hasMatch(tag)) return null;
    final fixed = tag.replaceAll(' ', '_');
    return fixedTags.contains(fixed) ? fixed : tag;
  }

  /// The length the server counts: characters, not UTF-16 units.
  static int textLength(String text) => text.trim().runes.length;
}

/// One day of the journal: its tags and an optional line of text.
@JsonSerializable()
class JournalDay {
  const JournalDay({
    required this.dayKey,
    this.tags = const [],
    this.text = '',
  });

  final String dayKey;
  final List<String> tags;
  final String text;

  /// The server keeps no row for an empty day.
  bool get isEmpty => tags.isEmpty && text.isEmpty;

  /// True when both days hold the same note; the order of tags means nothing.
  bool sameNote(JournalDay other) =>
      text == other.text && setEquals(tags.toSet(), other.tags.toSet());

  factory JournalDay.fromJson(Map<String, dynamic> json) =>
      _$JournalDayFromJson(json);

  Map<String, dynamic> toJson() => _$JournalDayToJson(this);
}

/// `GET /api/journal?from&to`: the days in the range that have a note, and the
/// owner's own tags over all days, most used first.
@JsonSerializable()
class Journal {
  const Journal({this.days = const [], this.ownTags = const []});

  final List<JournalDay> days;
  final List<String> ownTags;

  /// The note of [dayKey], empty when the day has none.
  JournalDay day(String dayKey) => days.firstWhere(
    (day) => day.dayKey == dayKey,
    orElse: () => JournalDay(dayKey: dayKey),
  );

  factory Journal.fromJson(Map<String, dynamic> json) =>
      _$JournalFromJson(json);

  Map<String, dynamic> toJson() => _$JournalToJson(this);
}

/// The values a tag is compared on, for the night after the tagged day.
enum JournalMetric {
  hrv,
  restingHr,
  sleepMins,
  sleepScore,
  readiness,

  /// A value a newer server compares and this app cannot name.
  unknown;

  bool get lowerIsBetter => this == restingHr;
}

/// `GET /api/journal/effects`: what the nights after each tag look like beside
/// every other night. The server does the counting and the averages.
@JsonSerializable()
class JournalEffects {
  const JournalEffects({this.effects = const [], this.waiting = const []});

  final List<JournalEffect> effects;

  /// The tags without enough nights for a comparison.
  final List<JournalWaiting> waiting;

  factory JournalEffects.fromJson(Map<String, dynamic> json) =>
      _$JournalEffectsFromJson(json);

  Map<String, dynamic> toJson() => _$JournalEffectsToJson(this);
}

@JsonSerializable()
class JournalEffect {
  const JournalEffect({
    required this.tag,
    required this.withNights,
    required this.otherNights,
    this.metrics = const [],
  });

  final String tag;
  final int withNights;
  final int otherNights;
  final List<JournalEffectMetric> metrics;

  factory JournalEffect.fromJson(Map<String, dynamic> json) =>
      _$JournalEffectFromJson(json);

  Map<String, dynamic> toJson() => _$JournalEffectToJson(this);
}

@JsonSerializable()
class JournalEffectMetric {
  const JournalEffectMetric({required this.metric, required this.change});

  @JsonKey(unknownEnumValue: JournalMetric.unknown)
  final JournalMetric metric;

  /// The average after the tag minus the average of the other nights, in ms,
  /// bpm, minutes or points.
  final double change;

  /// A change under half a unit is even, as on the recovery page.
  bool get isEven => change.abs() < 0.5;

  bool get isBetter => !isEven && (change < 0) == metric.lowerIsBetter;

  factory JournalEffectMetric.fromJson(Map<String, dynamic> json) =>
      _$JournalEffectMetricFromJson(json);

  Map<String, dynamic> toJson() => _$JournalEffectMetricToJson(this);
}

@JsonSerializable()
class JournalWaiting {
  const JournalWaiting({
    required this.tag,
    required this.nights,
    required this.need,
  });

  final String tag;
  final int nights;
  final int need;

  factory JournalWaiting.fromJson(Map<String, dynamic> json) =>
      _$JournalWaitingFromJson(json);

  Map<String, dynamic> toJson() => _$JournalWaitingToJson(this);
}
