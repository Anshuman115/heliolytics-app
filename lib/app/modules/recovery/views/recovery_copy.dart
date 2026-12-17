/// The handwritten note lines the Recovery rows keep as app copy: lines that
/// depend on the screen state, never on the day's numbers.
abstract final class RecoveryCopy {
  /// The night count is still building.
  static const String learningYou = 'learning you';

  /// The day request failed.
  static const String checkConnection = 'check your connection';

  /// Nothing is stored for the day.
  static const String nothingToScore = 'nothing to score';

  /// There is no baseline to compare against.
  static const String noBaseline = 'no baseline to compare';

  /// The day has no overnight HRV.
  static const String checkStrapFit = 'check the strap fit';

  /// The strap block is still reading, so the last scored note stands.
  static const String sleepCarriedYou = 'sleep carried you';

  /// The contributor labels OpenPencil has no row for.
  static const String hrvBalanceLabel = 'HRV balance';
  static const String skinTempLabel = 'Skin temp';

  /// The unit skin temperature carries on its value and its change.
  static const String celsius = '\u00b0C';
}
