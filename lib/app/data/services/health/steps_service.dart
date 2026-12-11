import 'package:heliolytics/app/data/models/steps.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The day's steps by hour from `GET /api/steps`.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `steps` fixture.
class StepsService extends ApiService {
  StepsService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/steps';
  static const String fixture = 'steps';

  Future<StepsDay> fetchDay(String dayKey) async {
    final data = await getJsonObjectOrFixture(
      path,
      query: {'date': dayKey},
      fixture: fixture,
    );
    return parseModel(path, () => StepsDay.fromJson(data));
  }
}
