import 'package:heliolytics/app/data/models/nudges.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Nudges from `GET /api/nudges`, the list the Today strap alert row and the
/// nudge inbox draw.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `nudges` fixture.
class NudgesService extends ApiService {
  NudgesService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/nudges';
  static const String fixture = 'nudges';

  /// The nudges in [filter] (`all`, `health` or `system`) for the days from
  /// [from] to [to], newest first, with their counts.
  Future<Nudges> fetch({
    String filter = 'all',
    required String from,
    required String to,
    bool allowFixture = true,
  }) async {
    final query = {'filter': filter, 'from': from, 'to': to};
    final data = allowFixture
        ? await getJsonObjectOrFixture(path, query: query, fixture: fixture)
        : await getJsonObject(path, query: query);
    return parseModel(path, () => Nudges.fromJson(data));
  }

  /// The health nudges for [dayKey], the source of the Today strap alert row.
  Future<Nudges> fetchHealthDay(String dayKey, {bool allowFixture = true}) =>
      fetch(
        filter: 'health',
        from: dayKey,
        to: dayKey,
        allowFixture: allowFixture,
      );
}
