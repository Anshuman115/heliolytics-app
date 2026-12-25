abstract final class StrapPartsCopy {
  static const String title = 'CONTRIBUTORS';
  static const String hrv = 'HRV';
  static const String skinTemp = 'Skin temp';
  static const String restingHr = 'Resting HR';
  static const String breathing = 'Breathing';
  static const String missing = '\u2014';

  static String sleepHrv(int ms) => 'Sleep HRV $ms ms';
  static String sleepRhr(int bpm) => 'RHR $bpm';

  static String? holdingBack(String part) => switch (part) {
    'hrv' => 'HRV low',
    'skinTemp' => 'Temp high',
    'restingHr' => 'RHR high',
    'breathing' => 'Breath high',
    _ => null,
  };
}
