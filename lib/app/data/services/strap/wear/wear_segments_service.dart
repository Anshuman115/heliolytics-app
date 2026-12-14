import 'package:heliolytics/app/data/models/wear_segments.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Wear segments from `GET /api/wear-segments`: one day with `?date=`, or a
/// range with `?from=&to=` (inclusive IST dates, at most 31 days).
///
/// Until the dev server runs the route, a 404 without an error body returns
/// the bundled `wear-segments` or `wear-segments-range` fixture.
class WearSegmentsService extends ApiService {
  WearSegmentsService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/wear-segments';
  static const String fixture = 'wear-segments';
  static const String rangeFixture = 'wear-segments-range';

  Future<WearSegmentsDay> fetch({required String date}) async {
    final data = await getJsonObjectOrFixture(
      path,
      query: {'date': date},
      fixture: fixture,
    );
    return parseModel(path, () => WearSegmentsDay.fromJson(data));
  }

  /// The days from [from] to [to], oldest first.
  Future<WearSegmentsRange> fetchRange({
    required String from,
    required String to,
  }) async {
    final data = await getJsonObjectOrFixture(
      path,
      query: {'from': from, 'to': to},
      fixture: rangeFixture,
    );
    return parseModel(path, () => WearSegmentsRange.fromJson(data));
  }
}
