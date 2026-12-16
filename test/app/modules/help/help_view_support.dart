import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/feedback.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/storage/feedback_pending_storage.dart';
import 'package:heliolytics/app/modules/help/controllers/help_controller.dart';

import 'help_test_support.dart';

/// 15:00 IST on 5 December 2026, the clock every frame is drawn on.
final DateTime helpViewNow = DateTime.utc(2026, 12, 5, 9, 30);

/// The note OpenPencil's sent and failed frames draw.
const String helpViewNoteText = 'Sleep strip is hard to read at night.';

/// Registers a Help controller over the mocks and lays the fields the view
/// reads on top, without a network call.
class HelpViewFixture {
  HelpViewFixture._({
    required this.controller,
    required this.feedback,
    required this.pending,
    required this.logStore,
  });

  final HelpController controller;
  final MockFeedbackService feedback;
  final FeedbackPendingStorage pending;
  final FakeLogLines logStore;

  HelpController put() {
    Get.put<HelpController>(controller);
    return controller;
  }

  /// A controller over the mocks with the feedback send stubbed to succeed.
  static HelpViewFixture build({
    List<String> logLines = const [],
    bool attachLog = false,
    FeedbackKind? kind,
  }) {
    final feedback = MockFeedbackService();
    registerFallbackValue(formNote());
    when(() => feedback.submit(any())).thenAnswer((_) async => receivedReply());
    final store = RecordingKeyStore();
    final pending = FeedbackPendingStorage(store);
    pending.init();
    final logStore = FakeLogLines()..lines = logLines;
    final controller = helpController(
      feedback: feedback,
      pending: pending,
      connectivity: ConnectivityState(),
      logStore: logStore,
      now: () => helpViewNow,
    );
    if (attachLog) controller.setAttachLog(true);
    if (kind != null) controller.setKind(kind);
    return HelpViewFixture._(
      controller: controller,
      feedback: feedback,
      pending: pending,
      logStore: logStore,
    );
  }

  /// The dots guide, with nothing sent yet.
  static HelpViewFixture dots() => build();

  /// The FAQ list.
  static HelpViewFixture faq() {
    final fixture = build();
    fixture.controller.openFaq();
    return fixture;
  }

  /// The answer for the ring question.
  static HelpViewFixture answer() {
    final fixture = build();
    fixture.controller.openAnswer(0);
    return fixture;
  }

  /// The feedback form holding OpenPencil's note, Idea chosen, log attached.
  static HelpViewFixture form() {
    final fixture = build(
      kind: FeedbackKind.idea,
      attachLog: true,
      logLines: [for (var i = 0; i < 250; i++) 'line $i'],
    );
    fixture.controller.openFeedbackForm();
    fixture.controller.setText('$helpViewNoteText ');
    return fixture;
  }

  /// OpenPencil's sent frame: the note above, sent with its log attached.
  static Future<HelpViewFixture> sent() async {
    final fixture = form();
    await fixture.controller.send();
    return fixture;
  }

  /// OpenPencil's failed frame: the same form, the send failed and kept.
  static Future<HelpViewFixture> failed() async {
    final fixture = form();
    when(
      () => fixture.feedback.submit(any()),
    ).thenAnswer((_) async => throw StateError('no link'));
    await fixture.controller.send();
    return fixture;
  }
}
