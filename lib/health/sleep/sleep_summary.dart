import 'package:heliolytics/app/data/models/day_bundle.dart';

const sleepNeedMinutes = 480;
const shortSleepWarningMinutes = 420;

({int? score, int? totalMins, int deepMins, int remMins, int lightMins,
  int wakeMins, int? efficiencyPct}) resolveSleep(DayBundle bundle) {
  final day = bundle.day;
  final session = bundle.mainSleep;
  final deep = day?.sleepDeepMins ?? session?.deepMins ?? 0;
  final rem = day?.sleepRemMins ?? session?.remMins ?? 0;
  final light = day?.sleepLightMins ?? session?.lightMins ?? 0;
  final hasStages = day?.sleepDeepMins != null || day?.sleepRemMins != null ||
      day?.sleepLightMins != null;
  return (
    score: day?.sleepScore ?? session?.score,
    totalMins: day?.sleepMins ?? session?.totalMins ??
        (hasStages ? deep + rem + light : null),
    deepMins: deep,
    remMins: rem,
    lightMins: light,
    wakeMins: day?.sleepWakeMins ?? session?.wakeMins ?? 0,
    efficiencyPct: day?.sleepEfficiencyPct,
  );
}
