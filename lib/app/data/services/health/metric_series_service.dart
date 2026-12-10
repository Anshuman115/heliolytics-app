import 'package:heliolytics/app/data/models/compact_series_packet.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/temp_sample.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Continuous metrics from `/api/metrics/series`, `/hr` and `/temperature`.
class MetricSeriesService extends ApiService {
  MetricSeriesService(super.config, {super.dio, super.policy, super.signer});

  Future<List<HealthSample>> fetchSeriesForDay(String dayKey) async {
    const path = '/api/metrics/series';
    final packets = await _packets(path, dayKey);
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
            sampledAt: packet.startTime.add(Duration(seconds: packet.offsets[i])),
            value: packet.values[i].toDouble(),
          ),
        );
      }
    }
    return samples;
  }

  Future<List<HeartRateSample>> fetchHeartRateForDay(String dayKey) async {
    const path = '/api/metrics/hr';
    final packets = await _packets(path, dayKey);
    final samples = <HeartRateSample>[];
    for (final packet in packets) {
      _checkLengths(packet, path);
      for (var i = 0; i < packet.offsets.length; i++) {
        samples.add(
          HeartRateSample(
            dayKey: packet.dayKey,
            sampledAt: packet.startTime.add(Duration(seconds: packet.offsets[i])),
            bpm: packet.values[i].toInt(),
          ),
        );
      }
    }
    return samples;
  }

  Future<List<TempSample>> fetchTemperatureForDay(String dayKey) async {
    const path = '/api/metrics/temperature';
    final packets = await _packets(path, dayKey);
    final samples = <TempSample>[];
    for (final packet in packets) {
      _checkLengths(packet, path);
      for (var i = 0; i < packet.offsets.length; i++) {
        samples.add(
          TempSample(
            dayKey: packet.dayKey,
            sampledAt: packet.startTime.add(Duration(seconds: packet.offsets[i])),
            celsius: packet.values[i].toDouble(),
          ),
        );
      }
    }
    return samples;
  }

  Future<List<CompactSeriesPacket>> _packets(
    String path,
    String dayKey,
  ) async {
    final data = await getJsonObject(
      path,
      query: {'from': dayKey, 'to': dayKey},
    );
    return parseModel(path, () {
      final days = requireList(data, 'days', path);
      return [
        for (final entry in days)
          CompactSeriesPacket.fromJson(
            Map<String, dynamic>.from(entry as Map),
          ),
      ];
    });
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
