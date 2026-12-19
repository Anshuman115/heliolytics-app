/// The off-body reminder as the phone knows it.
///
/// [buzz] is the strap's own wear-alert switch (General `0x0A` key `0x2C`);
/// null means the strap does not report that key, so no switch exists.
/// [phoneNote] is the phone's own reminder preference, kept apart from the
/// strap switch. [onWristAt] is when the strap was last seen worn, as an
/// ISO-8601 instant.
class StrapOffBodyReminder {
  const StrapOffBodyReminder({
    this.buzz,
    required this.phoneNote,
    this.onWristAt,
  });

  /// The strap switch; null when the strap does not report it.
  final bool? buzz;

  /// Whether the phone shows its "Strap is off" note.
  final bool phoneNote;

  /// When the strap was last seen on the wrist, as an ISO-8601 instant.
  final String? onWristAt;

  StrapOffBodyReminder copyWith({
    bool? buzz,
    bool? phoneNote,
    String? onWristAt,
  }) => StrapOffBodyReminder(
    buzz: buzz ?? this.buzz,
    phoneNote: phoneNote ?? this.phoneNote,
    onWristAt: onWristAt ?? this.onWristAt,
  );
}
