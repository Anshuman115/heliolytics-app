/// The handwritten note lines the Recovery rows keep as app copy: lines that
/// depend on the screen state, never on the day's numbers.
abstract final class RecoveryCopy {
  /// The day request failed.
  static const String checkConnection = 'check your connection';

  /// Nothing is stored for the day.
  static const String nothingToScore = 'nothing to score';

  static const String noScore = 'No score';
  static const String noStrapScore =
      'Your strap has no score for this night.';

  /// Heads the chips for the parts the server says limited the score.
  static const String heldBack = 'Held the score back';

  static const String noBaseline = 'No baseline yet';

  static String nightsScored(int nights) =>
      '$nights ${nights == 1 ? 'night' : 'nights'} scored';

  static String usual(int average) => 'Usual $average';

  /// `Today 78`, or `Sat 28 Nov · 78` for an older day.
  static String dayScore(String day, int? score) {
    final gap = RegExp(r'\d').hasMatch(day) ? ' \u00b7 ' : ' ';
    return '$day$gap${score ?? '\u2014'}';
  }

  /// What a screen reader says for the comparison track.
  static String spokenBaseline(String day, int? score, int? average) => [
    score == null ? '$day, no score' : '$day $score out of 100',
    average == null ? noBaseline : usual(average),
  ].join('. ');
}
