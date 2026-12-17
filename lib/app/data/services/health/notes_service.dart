import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Handwritten note lines computed by the server from the user's data.
///
/// Keys are slots as in note-rules.md: `<page>.<row>` on day screens,
/// `trends.<row>.<period>`, `<page>.<row>.<activityId>` for one workout, and
/// the ISO week or month for recaps.
class NotesService extends ApiService {
  NotesService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/notes';

  Future<DayNotes> fetchDay(String dayKey) async {
    final data = await getJsonObject(path, query: {'date': dayKey});
    return parseModel(path, () => DayNotes.fromJson(data));
  }
}
