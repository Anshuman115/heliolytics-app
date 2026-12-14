import 'package:heliolytics/app/data/models/wear_segments.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// One day's wear segments from `GET /api/wear-segments?date=YYYY-MM-DD`.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `wear-segments` fixture.
class WearSegmentsService extends ApiService {
  WearSegmentsService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/wear-segments';
  static const String fixture = 'wear-segments';

  Future<WearSegmentsDay> fetch({required String date}) async {
    final data = await getJsonObjectOrFixture(
      path,
      query: {'date': date},
      fixture: fixture,
    );
    return parseModel(path, () => WearSegmentsDay.fromJson(data));
  }
}
