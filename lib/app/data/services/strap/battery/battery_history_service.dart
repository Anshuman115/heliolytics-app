import 'package:heliolytics/app/data/models/battery_history.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The strap's battery readings over the last 14 days, from
/// `GET /api/battery-history?from=YYYY-MM-DD&to=YYYY-MM-DD`.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `battery-history` fixture.
class BatteryHistoryService extends ApiService {
  BatteryHistoryService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/battery-history';
  static const String fixture = 'battery-history';

  Future<BatteryHistory> fetch({
    required String from,
    required String to,
  }) async {
    final data = await getJsonObjectOrFixture(
      path,
      query: {'from': from, 'to': to},
      fixture: fixture,
    );
    return parseModel(path, () => BatteryHistory.fromJson(data));
  }
}
