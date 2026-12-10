import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Handwritten note lines computed by the server from the user's data.
///
/// Keys are slots as in note-rules.md: `<page>.<row>` on day screens,
/// `trends.<row>.<period>`, `<page>.<row>.<activityId>` for one workout, and
/// the ISO week or month for recaps. The route is not registered on the server
/// yet, so a 404 without an error body returns the bundled `notes` fixture.
class NotesService extends ApiService {
  NotesService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/notes';
  static const String fixture = 'notes';

  Future<DayNotes> fetchDay(String dayKey) async {
    final data = await getJsonObjectOrFixture(
      path,
      query: {'date': dayKey},
      fixture: fixture,
    );
    return parseModel(path, () => DayNotes.fromJson(data));
  }
}
