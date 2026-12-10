import 'package:heliolytics/app/data/models/your_normal.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The user's own usual ranges from `GET /api/your-normal`.
///
/// The route is not registered on the server yet, so a 404 without an error
/// body returns the bundled `your-normal` fixture.
class YourNormalService extends ApiService {
  YourNormalService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/your-normal';
  static const String fixture = 'your-normal';

  Future<YourNormal> fetchDay(String dayKey) async {
    final data = await getJsonObjectOrFixture(
      path,
      query: {'date': dayKey},
      fixture: fixture,
    );
    return parseModel(path, () => YourNormal.fromJson(data));
  }
}
