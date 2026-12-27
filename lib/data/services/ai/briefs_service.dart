import 'package:heliolytics/data/models/briefs.dart';
import 'package:heliolytics/data/services/api/api_service.dart';

/// The morning and week briefs from `GET /api/briefs`. A read may start a
/// missing brief on the server; the reply then says it is being written.
class BriefsService extends ApiService {
  BriefsService(super.server, {super.dio, super.policy});

  static const String path = '/api/briefs';

  Future<Briefs> fetchDay(String dayKey) async {
    final data = await getJsonObject(path, query: {'date': dayKey});
    return parseModel(path, () => Briefs.fromJson(data));
  }
}
