import 'dart:async';

import 'package:heliolytics/data/models/journal.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/api_path.dart';
import 'package:heliolytics/data/services/api/api_service.dart';

/// The owner's journal and what tends to follow its tags. It works with AI
/// off: the server only counts.
class JournalService extends ApiService {
  JournalService(super.server, {super.dio, super.policy});

  static const String path = '/api/journal';
  static const String effectsPath = '$path/effects';

  /// The most days one read may cover.
  static const int maxRangeDays = 366;

  final StreamController<JournalDay> _changes =
      StreamController<JournalDay>.broadcast();

  /// Each day the server stored, as it was sent.
  Stream<JournalDay> get changes => _changes.stream;

  @override
  void onClose() {
    unawaited(_changes.close());
    super.onClose();
  }

  Future<Journal> fetchRange({required String from, required String to}) async {
    final data = await getJsonObject(path, query: {'from': from, 'to': to});
    return parseModel(path, () => Journal.fromJson(data));
  }

  Future<Journal> fetchDay(String dayKey) =>
      fetchRange(from: dayKey, to: dayKey);

  Future<JournalEffects> fetchEffects() async {
    final data = await getJsonObject(effectsPath);
    return parseModel(effectsPath, () => JournalEffects.fromJson(data));
  }

  /// Replaces the day's note with [day]. An empty one deletes it.
  Future<void> save(JournalDay day) async {
    final writePath = '$path/${ApiPath.day(day.dayKey)}';
    final request = await buildJsonPut(writePath, {
      'tags': day.tags,
      'text': day.text,
    });
    final response = await send(request);
    final status = response.statusCode;
    if (status == null || status < 200 || status >= 300) {
      throw ApiException.forResponse(path: writePath, response: response);
    }
    await forgetSavedCopies(path);
    if (!_changes.isClosed) _changes.add(day);
  }
}
