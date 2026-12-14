import 'package:heliolytics/app/data/models/wear_segments.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Wear segments from `GET /api/wear-segments`: one day with `?date=`, or a
/// range with `?from=&to=` (inclusive IST dates, at most 31 days).
///
/// Both calls always send their bounds: the server answers a request with no
/// bounds with the last 30 days, which this service never asks for.
class WearSegmentsService extends ApiService {
  WearSegmentsService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/wear-segments';

  Future<WearSegmentsDay> fetch({required String date}) async {
    final data = await getJsonObject(path, query: {'date': date});
    return parseModel(path, () => WearSegmentsDay.fromJson(data));
  }

  /// The days from [from] to [to], oldest first.
  Future<WearSegmentsRange> fetchRange({
    required String from,
    required String to,
  }) async {
    final data = await getJsonObject(path, query: {'from': from, 'to': to});
    return parseModel(path, () => WearSegmentsRange.fromJson(data));
  }
}
