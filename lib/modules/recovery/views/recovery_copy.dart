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

  static String nightsScored(int nights) => '$nights nights scored.';
}
