abstract final class StrapReadinessCopy {
  static const String title = 'STRAP READINESS';
  static const String ownWorking = 'Your strap worked this out itself.';
  static const String hrv = 'HRV';
  static const String skinTemp = 'Skin temp';
  static const String restingHr = 'Resting HR';
  static const String breathing = 'Breathing';
  static const String missing = '\u2014';

  static String sleepHrv(int ms) => 'Sleep HRV $ms ms';
  static String sleepRhr(int bpm) => 'RHR $bpm';
}
