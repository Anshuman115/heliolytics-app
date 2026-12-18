import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The day's energy battery from `GET /api/energy`.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `energy` fixture.
class EnergyService extends ApiService {
  EnergyService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/energy';
  static const String fixture = 'energy';

  Future<EnergyDay> fetchDay(String dayKey, {bool allowFixture = true}) async {
    final query = {'date': dayKey};
    final data = allowFixture
        ? await getJsonObjectOrFixture(path, query: query, fixture: fixture)
        : await getJsonObject(path, query: query);
    return parseModel(path, () => EnergyDay.fromJson(data));
  }
}
