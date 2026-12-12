import 'package:heliolytics/app/data/models/feedback.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Sending feedback at `POST /api/feedback`.
///
/// The send is a write, so it never falls back to a fixture outside demo
/// mode: a note the server did not receive must not look sent. Every failure
/// is rethrown unchanged, so the caller can keep the note queued on the
/// phone and resend it later.
class FeedbackService extends ApiService {
  FeedbackService(super.config, {super.dio, super.policy, super.signer});

  static const String path = '/api/feedback';
  static const String fixture = 'feedback';

  /// Sends [note] and returns the server's answer.
  Future<FeedbackReply> submit(FeedbackNote note) async {
    final data = await postJsonObjectOrFixture(
      path,
      body: note.toJson(),
      fixture: fixture,
    );
    return parseModel(path, () => FeedbackReply.fromJson(data));
  }
}
