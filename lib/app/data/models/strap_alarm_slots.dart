import 'package:json_annotation/json_annotation.dart';

part 'strap_alarm_slots.g.dart';

/// One alarm slot on the strap.
@JsonSerializable()
class StrapAlarmSlot {
  const StrapAlarmSlot({
    required this.id,
    required this.time,
    required this.daysMask,
    required this.enabled,
  });

  /// The slot's stable id, so the edit sheet knows which slot it saves.
  final String id;

  /// Local `HH:MM`.
  final String time;

  /// Seven flags, Monday first, for the days the slot repeats.
  final String daysMask;

  /// Whether the slot buzzes.
  final bool enabled;

  /// Copies the slot with the given changes.
  StrapAlarmSlot copyWith({String? time, String? daysMask, bool? enabled}) =>
      StrapAlarmSlot(
        id: id,
        time: time ?? this.time,
        daysMask: daysMask ?? this.daysMask,
        enabled: enabled ?? this.enabled,
      );

  factory StrapAlarmSlot.fromJson(Map<String, dynamic> json) =>
      _$StrapAlarmSlotFromJson(json);

  Map<String, dynamic> toJson() => _$StrapAlarmSlotToJson(this);
}

/// The alarm slots on the strap.
///
/// No alarm protocol exists yet, so every value comes from the
/// `strap-alarms` capability fixture, not from the strap.
@JsonSerializable()
class StrapAlarmSlots {
  const StrapAlarmSlots({required this.slots});

  /// The slots in the order the strap lists them; empty when none is set.
  final List<StrapAlarmSlot> slots;

  StrapAlarmSlots copyWith({List<StrapAlarmSlot>? slots}) =>
      StrapAlarmSlots(slots: slots ?? this.slots);

  factory StrapAlarmSlots.fromJson(Map<String, dynamic> json) =>
      _$StrapAlarmSlotsFromJson(json);

  Map<String, dynamic> toJson() => _$StrapAlarmSlotsToJson(this);
}
