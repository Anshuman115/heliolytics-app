abstract final class StrapPartsCopy {
  static const String title = 'CONTRIBUTORS';
  static const String hrv = 'HRV';
  static const String skinTemp = 'Skin temp';
  static const String restingHr = 'Resting HR';
  static const String breathing = 'Breathing';
  static const String missing = '\u2014';

  /// `48/100`: a part's score, not its measurement.
  static String score(int? value) => value == null ? missing : '$value/100';

  /// What a screen reader says for one part.
  static String spokenScore(String label, int? value) => value == null
      ? '$label, not recorded'
      : '$label, score $value out of 100';

  /// `Strap measured · HRV 62 ms · RHR 66 bpm`: the strap's own readings of the
  /// night, or null when there are none. They can differ a little from the
  /// server's HRV and resting heart rate on the other pages.
  static String? measured({int? hrvMs, int? rhrBpm}) =>
      hrvMs == null && rhrBpm == null
      ? null
      : [
          'Strap measured',
          if (hrvMs != null) 'HRV $hrvMs ms',
          if (rhrBpm != null) 'RHR $rhrBpm bpm',
        ].join(' \u00b7 ');

  /// A part whose score is under the server's limit. The score alone does not
  /// say which way the reading moved.
  static String? holdingBack(String part) => switch (part) {
    'hrv' => '$hrv score low',
    'skinTemp' => '$skinTemp score low',
    'restingHr' => '$restingHr score low',
    'breathing' => '$breathing score low',
    _ => null,
  };
}
