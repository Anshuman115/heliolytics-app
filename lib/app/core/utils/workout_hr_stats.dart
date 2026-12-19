import 'package:heliolytics/app/core/utils/hr_zones.dart';
import 'package:heliolytics/app/data/models/workout_session.dart';

/// The longest a single heart-rate reading counts for: a reading stands for
/// its own second and the gap after it, but never more than five seconds.
const Duration maxSampleDwell = Duration(seconds: 5);

/// What the energy estimate needs to know about the person.
class WorkoutBody {
  const WorkoutBody({
    required this.weightKg,
    required this.ageYears,
    required this.male,
  });

  final double weightKg;
  final int ageYears;
  final bool male;

  factory WorkoutBody.fromJson(Map<String, dynamic> json) => WorkoutBody(
    weightKg: (json['weightKg'] as num).toDouble(),
    ageYears: json['ageYears'] as int,
    male: json['male'] as bool,
  );

  Map<String, dynamic> toJson() => {
    'weightKg': weightKg,
    'ageYears': ageYears,
    'male': male,
  };

  /// Energy in kcal per minute at [bpm], from the Keytel heart-rate formula
  /// (J Sports Sci 2005), never below zero.
  double kcalPerMinute(int bpm) {
    final kj = male
        ? -55.0969 + 0.6309 * bpm + 0.1988 * weightKg + 0.2017 * ageYears
        : -20.4022 + 0.4472 * bpm - 0.1263 * weightKg + 0.074 * ageYears;
    return kj <= 0 ? 0 : kj / 4.184;
  }
}

/// The heart-rate figures of a workout, worked out from its readings alone.
class WorkoutHrStats {
  const WorkoutHrStats({
    this.startBpm,
    this.peakBpm,
    this.avgBpm,
    this.kcal,
    this.zoneSeconds = const [0, 0, 0, 0, 0],
  });

  /// The first reading.
  final int? startBpm;

  /// The highest reading of the workout. It is not the maximum heart rate the
  /// zones use.
  final int? peakBpm;

  /// The mean of the readings, rounded.
  final int? avgBpm;

  /// Energy from the readings; null without a body profile or readings.
  final int? kcal;

  /// Seconds spent in zones 1 to 5.
  final List<int> zoneSeconds;

  /// Whole minutes spent in zones 1 to 5, rounded.
  List<int> get zoneMinutes => [
    for (final seconds in zoneSeconds) (seconds / 60).round(),
  ];

  /// Works the figures out from [samples], oldest first.
  ///
  /// Each reading counts for the time to the next one, at most
  /// [maxSampleDwell]. Time never counts across a pause: a reading before a
  /// pause stops counting where the pause starts, and a reading inside one
  /// counts for nothing. The last reading counts until [endedAt] when the
  /// workout ended, else for one second.
  factory WorkoutHrStats.from({
    required List<WorkoutHrSample> samples,
    required HrZoneModel zones,
    List<WorkoutPause> pauses = const <WorkoutPause>[],
    DateTime? endedAt,
    WorkoutBody? body,
  }) {
    if (samples.isEmpty) return const WorkoutHrStats();
    var peak = 0;
    var sum = 0;
    var kcal = 0.0;
    final zoneMs = List<int>.filled(5, 0);
    for (var i = 0; i < samples.length; i++) {
      final sample = samples[i];
      peak = sample.hr > peak ? sample.hr : peak;
      sum += sample.hr;
      final boundary = i + 1 < samples.length
          ? samples[i + 1].at
          : endedAt ?? sample.at.add(const Duration(seconds: 1));
      var dwell = boundary.difference(sample.at);
      if (dwell > maxSampleDwell) dwell = maxSampleDwell;
      final until = sample.at.add(dwell);
      for (final pause in pauses) {
        final resumed = pause.endedAt;
        if (!sample.at.isBefore(pause.startedAt) &&
            (resumed == null || sample.at.isBefore(resumed))) {
          dwell = Duration.zero;
          break;
        }
        if (pause.startedAt.isAfter(sample.at) &&
            pause.startedAt.isBefore(until)) {
          dwell = pause.startedAt.difference(sample.at);
          break;
        }
      }
      if (dwell <= Duration.zero) continue;
      final zone = zones.liveZoneOf(sample.hr);
      if (zone != null) zoneMs[zone - 1] += dwell.inMilliseconds;
      if (body != null) {
        kcal += body.kcalPerMinute(sample.hr) * dwell.inMilliseconds / 60000;
      }
    }
    return WorkoutHrStats(
      startBpm: samples.first.hr,
      peakBpm: peak,
      avgBpm: (sum / samples.length).round(),
      kcal: body == null ? null : kcal.round(),
      zoneSeconds: [for (final ms in zoneMs) (ms / 1000).round()],
    );
  }
}
