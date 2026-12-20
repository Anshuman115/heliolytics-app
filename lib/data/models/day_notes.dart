import 'package:json_annotation/json_annotation.dart';

part 'day_notes.g.dart';

/// `GET /api/notes?date=YYYY-MM-DD`: the handwritten note line for each key
/// the server has a line for that day, keyed `<page>.<row>.<state>` as in OpenPencil.
@JsonSerializable()
class DayNotes {
  const DayNotes({required this.dayKey, this.notes = const {}});

  final String dayKey;
  final Map<String, String> notes;

  /// The line for [slot], or null when the server has none for that day.
  String? text(String slot) => notes[slot];

  factory DayNotes.fromJson(Map<String, dynamic> json) =>
      _$DayNotesFromJson(json);

  Map<String, dynamic> toJson() => _$DayNotesToJson(this);
}
