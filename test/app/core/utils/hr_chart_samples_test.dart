import 'package:flutter_test/flutter_test.dart';
import 'package:heliolytics/app/core/utils/hr_chart_samples.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';

void main() {
  const dayKey = '2026-12-10';
  final first = DateTime.utc(2026, 12, 10, 9);
  final second = first.add(const Duration(minutes: 5));
  final samples = [
    HeartRateSample(dayKey: dayKey, sampledAt: first, bpm: 64),
    HeartRateSample(dayKey: dayKey, sampledAt: second, bpm: 71),
  ];

  test('chart points keep the stored sample times', () {
    final points = heartRateChartPoints(samples);

    expect(points.map((p) => p.sampledAt), [first, second]);
    expect(points.map((p) => p.value), [64.0, 71.0]);
  });

  test('a fresh run sample is labelled live at its own time', () {
    final liveAt = second.add(const Duration(seconds: 3));
    final reading = resolveHeartRate(
      day: null,
      samples: samples,
      liveBpm: 82,
      liveAt: liveAt,
    );

    expect(reading.bpm, 82);
    expect(reading.label, 'LIVE');
    expect(reading.at, liveAt);
    expect(reading.isLive, isTrue);
  });

  test('an expired run sample falls back to the stored reading and time', () {
    final reading = resolveHeartRate(day: null, samples: samples);

    expect(reading.bpm, 71);
    expect(reading.label, 'LATEST');
    expect(reading.at, second);
    expect(reading.isLive, isFalse);
  });

  test('without any reading the result carries no live label or time', () {
    final reading = resolveHeartRate(day: null, samples: const []);

    expect(reading.bpm, isNull);
    expect(reading.label, 'NO DATA');
    expect(reading.at, isNull);
    expect(reading.isLive, isFalse);
  });
}
