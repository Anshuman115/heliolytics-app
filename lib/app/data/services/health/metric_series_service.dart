import 'package:heliolytics/app/data/models/compact_series_packet.dart';
import 'package:heliolytics/app/data/models/compare_series.dart';
import 'package:heliolytics/app/data/models/health_sample.dart';
import 'package:heliolytics/app/data/models/hr_detail.dart';
import 'package:heliolytics/app/data/models/hr_sample.dart';
import 'package:heliolytics/app/data/models/temp_sample.dart';
import 'package:heliolytics/app/data/models/year_trend.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_path.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Continuous metrics from `/api/metrics/series`, `/hr` and `/temperature`,
/// and the yearly trend from `/api/metrics/{id}/trend`.
class MetricSeriesService extends ApiService {
  MetricSeriesService(super.config, {super.dio, super.policy, super.signer});

  /// The days two metrics share and how often they moved together.
  Future<CompareSeries> fetchCompare({
    required String metricA,
    required String metricB,
    required CompareRange range,
  }) async {
    const path = '/api/compare';
    final data = await getJsonObject(
      path,
      query: {'metrics': '$metricA,$metricB', 'range': range.wire},
    );
    return parseModel(path, () => CompareSeries.fromJson(data));
  }

  /// The 52 weekly averages for one metric over the last 12 months, oldest
  /// first.
  ///
  /// [to] ends the year on that day (`YYYY-MM-DD`) instead of today; leave it
  /// out for the current year. A server that does not know `to` replies with
  /// the current year, so a reply whose end is not [to] is rejected instead of
  /// being shown as the year that was asked for.
  Future<YearTrend> fetchYearTrend(String metricId, {String? to}) async {
    final path = '/api/metrics/${ApiPath.segment(metricId)}/trend';
    final data = await getJsonObject(
      path,
      query: {'range': 'year', if (to != null) 'to': to},
    );
    return parseModel(path, () {
      final trend = YearTrend.fromJson(data);
      if (to != null && trend.toDayKey != to) {
        throw ApiException.malformed(
          path: path,
          cause: FormatException(
            'Year trend ends ${trend.toDayKey}, not the requested $to',
          ),
        );
      }
      return trend;
    });
  }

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
    final detail = await fetchHrDetail(dayKey);
    return detail.minuteSamples;
  }

  /// `/api/metrics/hr` with the optional ten-minute detail window. The
  /// detail fields are null until the server serves them.
  Future<HrDetail> fetchHrDetail(
    String dayKey, {
    DateTime? detailFrom,
    DateTime? detailTo,
  }) async {
    const path = '/api/metrics/hr';
    final data = await getJsonObject(
      path,
      query: {
        'from': dayKey,
        'to': dayKey,
        if (detailFrom != null)
          'detailFrom': detailFrom.toUtc().toIso8601String(),
        if (detailTo != null) 'detailTo': detailTo.toUtc().toIso8601String(),
      },
    );
    return parseModel(path, () {
      final detail = HrDetail.fromJson(data);
      for (final packet in detail.days) {
        _checkLengths(packet, path);
      }
      return detail;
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
        CompactSeriesPacket.fromJson(Map<String, dynamic>.from(entry as Map)),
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
