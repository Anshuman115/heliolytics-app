import 'dart:async';

import 'package:heliolytics/app/data/models/check_in.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_path.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/api/read_requests.dart';

/// The day's check-in from `GET /api/check-ins` and its answer write.
class CheckInsService extends ApiService {
  CheckInsService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/check-ins';

  final StreamController<String> _changes =
      StreamController<String>.broadcast();

  /// The days whose check-in was stored: one event per accepted write, so
  /// open pages can refresh what the answer affects.
  Stream<String> get changes => _changes.stream;

  @override
  void onClose() {
    unawaited(_changes.close());
    super.onClose();
  }

  /// The answer stored for [dayKey].
  Future<CheckIn> fetchDay(String dayKey) async {
    final data = await getJsonObject(path, query: {'date': dayKey});
    return parseModel(path, () => CheckIn.fromJson(data));
  }

  /// Stores [score] as the answer for [dayKey]. The same call edits an answer
  /// already stored. Any 2xx outcome counts as saved.
  Future<void> save(String dayKey, int score) async {
    final writePath = '$path/${ApiPath.day(dayKey)}';
    final request = await buildJsonPut(writePath, {'score': score});
    final response = await send(request);
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) {
      ReadRequests.instance.invalidate();
      if (!_changes.isClosed) _changes.add(dayKey);
      return;
    }
    throw ApiException.forResponse(path: writePath, response: response);
  }
}
