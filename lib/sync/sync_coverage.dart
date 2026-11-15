import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:heliolytics/api/api_dio.dart';
import 'package:heliolytics/api/config/api_config_storage.dart';
import 'package:heliolytics/api/metrics_api_transport.dart';
import 'package:heliolytics/api/protocol_exception.dart';
import 'package:heliolytics/strap/fetch/record_types.dart';

/// C3 coverage response. `lastIngestAt` is the only confirmed-sync timestamp.
class SyncCoverage {
  const SyncCoverage({
    required this.hasData,
    required this.types,
    this.lastIngestAt,
    this.dataThrough,
  });

  /// Every measured type code the server reports, in fetch order.
  static final List<String> measuredTypeCodes = List.unmodifiable(
    productionRecordTypes.where((type) => type.isMeasured).map((t) => t.key),
  );

  final bool hasData;
  final DateTime? lastIngestAt;

  /// Display-only overall watermark. Never a per-type fetch cursor.
  final DateTime? dataThrough;
  final Map<String, DateTime?> types;

  factory SyncCoverage.fromJson(Map<String, dynamic> j) {
    final hasData = j['hasData'];
    if (hasData is! bool) {
      throw const ProtocolException('Coverage response has no hasData flag');
    }
    final rawTypes = j['types'];
    if (rawTypes is! Map) {
      throw const ProtocolException('Coverage response has no types map');
    }
    final keys = rawTypes.keys.map((k) => k.toString()).toSet();
    final expected = measuredTypeCodes.toSet();
    if (keys.length != expected.length || !keys.containsAll(expected)) {
      throw const ProtocolException(
        'Coverage response has an unexpected type set',
      );
    }
    final types = <String, DateTime?>{};
    for (final code in measuredTypeCodes) {
      types[code] = _timestamp(rawTypes[code], code);
    }
    return SyncCoverage(
      hasData: hasData,
      types: types,
      lastIngestAt: _timestamp(j['lastIngestAt'], 'lastIngestAt'),
      dataThrough: _timestamp(j['dataThrough'], 'dataThrough'),
    );
  }
}

DateTime? _timestamp(Object? raw, String field) {
  if (raw == null) return null;
  if (raw is! String) {
    throw ProtocolException('Coverage $field is not a timestamp');
  }
  return DateTime.parse(raw).toUtc();
}

Future<SyncCoverage> fetchSyncCoverage(MetricsApiTransport transport) async =>
    SyncCoverage.fromJson(
      await transport.getJsonObject('/api/metrics/coverage'),
    );

final syncCoverageFetcherProvider =
    Provider<Future<SyncCoverage> Function()>((ref) {
      final transport = MetricsApiTransport(
        ref.watch(apiConfigStorageProvider),
        dio: ref.watch(apiDioProvider),
      );
      return () => fetchSyncCoverage(transport);
    });
