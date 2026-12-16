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

  /// Route fixture for [fetchYearTrend], used only on a 404 without an error
  /// body.
  static const String yearTrendFixture = 'metrics-year-trend';

  /// Route fixture for [fetchCompare], used only on a 404 without an error
  /// body.
  static const String compareFixture = 'compare';

  /// Route fixture for the HRV and Recovery time pair, used only on a 404
  /// without an error body.
  static const String compareRecoveryFixture = 'compare-recovery-time';

  /// The days two metrics share and how often they moved together.
  Future<CompareSeries> fetchCompare({
    required String metricA,
    required String metricB,
    required CompareRange range,
  }) async {
    const path = '/api/compare';
    final fixture =
        metricA == 'hrv' && metricB == 'recoveryTime'
            ? compareRecoveryFixture
            : compareFixture;
    final data = await getJsonObjectOrFixture(
      path,
      query: {'metrics': '$metricA,$metricB', 'range': range.wire},
      fixture: fixture,
    );
    return parseModel(path, () => CompareSeries.fromJson(data));
  }

  /// The 52 weekly averages for one metric over the last 12 months.
  Future<YearTrend> fetchYearTrend(String metricId) async {
    final path = '/api/metrics/${ApiPath.segment(metricId)}/trend';
    final data = await getJsonObjectOrFixture(
      path,
      query: {'range': 'year'},
      fixture: yearTrendFixture,
    );
    return parseModel(path, () => YearTrend.fromJson(data));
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
