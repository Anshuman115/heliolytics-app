/// One workout the strap suggests from a heart-rate bump, from
/// `GET /api/workout-suggestions`.
///
/// The route's shape is not pinned yet: [tryParse] reads `id`, `start`, `end`
/// and the optional `sportId` (plus an optional `sportName` when served) and
/// drops an item that cannot be read, so one bad row never hides the rest.
class WorkoutSuggestion {
  const WorkoutSuggestion({
    required this.id,
    required this.start,
    required this.end,
    this.sportId,
    this.sportName,
  });

  final String id;
  final DateTime start;
  final DateTime end;

  /// The phone sport id, e.g. `run`; null when the suggestion names none.
  final String? sportId;

  /// The sport label the server sent with the suggestion, when it sends one.
  final String? sportName;

  int get durationSec => end.difference(start).inSeconds;

  /// Reads one suggestion from a wire object, or null when it is unusable.
  static WorkoutSuggestion? tryParse(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final startRaw = raw['start'];
    final endRaw = raw['end'];
    if (id is! String || id.isEmpty) return null;
    if (startRaw is! String || endRaw is! String) return null;
    final start = DateTime.tryParse(startRaw);
    final end = DateTime.tryParse(endRaw);
    if (start == null || end == null || !end.isAfter(start)) return null;
    final sportId = raw['sportId'];
    final sportName = raw['sportName'];
    return WorkoutSuggestion(
      id: id,
      start: start.toUtc(),
      end: end.toUtc(),
      sportId: sportId is String && sportId.isNotEmpty ? sportId : null,
      sportName: sportName is String && sportName.isNotEmpty ? sportName : null,
    );
  }
}
