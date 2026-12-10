import 'package:heliolytics/app/data/models/compact_series_packet.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/heart_rate_day.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/temp_sample.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Continuous metrics from `/api/metrics/series`, `/hr` and `/temperature`.
class MetricSeriesService extends ApiService {
  MetricSeriesService(super.config, {super.dio, super.policy, super.signer});

  Future<List<HealthSample>> fetchSeriesForDay(String dayKey) =>
      fetchSeriesRange(from: dayKey, to: dayKey);

  /// Every series packet in the range, one [HealthSample] per offset.
  Future<List<HealthSample>> fetchSeriesRange({
    required String from,
    required String to,
  }) async {
    const path = '/api/metrics/series';
    final packets = await _packets(path, from: from, to: to);
    return parseModel(path, () {
      final samples = <HealthSample>[];
      for (final packet in packets) {
        final metric = packet.metric;
        if (metric == null ||
            !HealthSeries.values.any((series) => series.name == metric)) {
          throw ApiException.malformed(
            path: path,
            cause: FormatException('Unknown series metric: $metric'),
          );
        }
        _checkLengths(packet, path);
        final series = HealthSeries.values.byName(metric);
        for (var i = 0; i < packet.offsets.length; i++) {
          samples.add(
            HealthSample(
              metric: series,
              dayKey: packet.dayKey,
              sampledAt: packet.startTime.add(
                Duration(seconds: packet.offsets[i]),
              ),
              value: packet.values[i].toDouble(),
            ),
          );
        }
      }
      return samples;
    });
  }

  Future<List<HeartRateSample>> fetchHeartRateForDay(String dayKey) async {
    final day = await fetchHeartRateDay(dayKey);
    return day.samples;
  }

  /// The day's minute packets plus the served latest reading and minute
  /// summary. Absent fields stay null.
  Future<HeartRateDay> fetchHeartRateDay(String dayKey) async {
    const path = '/api/metrics/hr';
    final data = await getJsonObject(path, query: {'from': dayKey, 'to': dayKey});
    return parseModel(path, () {
      final packets = _packetsFrom(data, path);
      final latest = data['latest'];
      final minuteSummary = data['minuteSummary'];
      return HeartRateDay(
        samples: _heartRateSamples(packets, path),
        latest: latest is Map
            ? HrLatest.fromJson(Map<String, dynamic>.from(latest))
            : null,
        minuteSummary: minuteSummary is Map
            ? HrMinuteSummary.fromJson(
                Map<String, dynamic>.from(minuteSummary),
              )
            : null,
      );
    });
  }

  Future<List<TempSample>> fetchTemperatureForDay(String dayKey) async {
    const path = '/api/metrics/temperature';
    final packets = await _packets(path, from: dayKey, to: dayKey);
    final samples = <TempSample>[];
    for (final packet in packets) {
      _checkLengths(packet, path);
      for (var i = 0; i < packet.offsets.length; i++) {
        samples.add(
          TempSample(
            dayKey: packet.dayKey,
            sampledAt: packet.startTime.add(
              Duration(seconds: packet.offsets[i]),
            ),
            celsius: packet.values[i].toDouble(),
          ),
        );
      }
    }
    return samples;
  }

  List<HeartRateSample> _heartRateSamples(
    List<CompactSeriesPacket> packets,
    String path,
  ) {
    final samples = <HeartRateSample>[];
    for (final packet in packets) {
      _checkLengths(packet, path);
      for (var i = 0; i < packet.offsets.length; i++) {
        samples.add(
          HeartRateSample(
            dayKey: packet.dayKey,
            sampledAt: packet.startTime.add(
              Duration(seconds: packet.offsets[i]),
            ),
            bpm: packet.values[i].toInt(),
          ),
        );
      }
    }
    return samples;
  }

  Future<List<CompactSeriesPacket>> _packets(
    String path, {
    required String from,
    required String to,
  }) async {
    final data = await getJsonObject(path, query: {'from': from, 'to': to});
    return parseModel(path, () => _packetsFrom(data, path));
  }

  List<CompactSeriesPacket> _packetsFrom(
    Map<String, dynamic> data,
    String path,
  ) {
    final days = requireList(data, 'days', path);
    return [
      for (final entry in days)
        CompactSeriesPacket.fromJson(
          Map<String, dynamic>.from(entry as Map),
        ),
    ];
  }

  void _checkLengths(CompactSeriesPacket packet, String path) {
    if (packet.offsets.length != packet.values.length) {
      throw ApiException.malformed(
        path: path,
        cause: const FormatException('Offset and value counts differ'),
      );
    }
  }
}
