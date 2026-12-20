class HeartRateSample {
  final String dayKey;
  final DateTime sampledAt;
  final int bpm;

  const HeartRateSample({
    required this.dayKey,
    required this.sampledAt,
    required this.bpm,
  });

}
