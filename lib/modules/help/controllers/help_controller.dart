import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/feedback.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/app/feedback_service.dart';
import 'package:heliolytics/data/services/storage/feedback_pending_storage.dart';

/// The Help states OpenPencil draws. The controller picks them from where the owner
/// is and whether a send is running or just failed.
enum HelpState {
  readTheDots,
  faqList,
  anAnswer,
  feedbackForm,
  sending,
  feedbackSent,
  sendFailed,
}

/// You and settings, Help: the dots guide, the bundled FAQ, and feedback
/// with a fair kind, a capped note and an optional log.
///
/// A note is stored on the phone before it is posted, so a failed send keeps
/// it queued for the next attempt. Only a reply with `received` true clears
/// the stored note and shows [HelpState.feedbackSent].
class HelpController extends GetxController {
  HelpController({
    required FeedbackService feedback,
    required FeedbackPendingStorage pending,
    required ConnectivityState connectivity,
    required AppVersionService version,
    required Future<List<String>> Function() readLogLines,
    DateTime Function()? now,
  }) : _feedback = feedback,
       _pending = pending,
       _connectivity = connectivity,
       _version = version,
       _readLogLines = readLogLines,
       _now = now ?? DateTime.now;

  /// The longest note the form accepts, in characters.
  static const int maxTextLength = 500;

  /// How many log lines an attached log keeps, newest last.
  static const int maxLogLines = 200;

  final FeedbackService _feedback;
  final FeedbackPendingStorage _pending;
  final ConnectivityState _connectivity;
  final AppVersionService _version;
  final Future<List<String>> Function() _readLogLines;
  final DateTime Function() _now;

  final Rxn<FeedbackKind> kind = Rxn<FeedbackKind>();
  final RxString text = ''.obs;
  final RxBool attachLog = false.obs;
  final RxBool sending = false.obs;
  final Rx<HelpState> _page = HelpState.readTheDots.obs;
  final RxInt _answerIndex = 0.obs;
  final Rxn<Object> _sendError = Rxn<Object>();

  int _sendToken = 0;
  int _savedNotes = 0;
  bool _resending = false;
  bool _closed = false;
  StreamSubscription<bool>? _offlineSub;
  bool? _wasOffline;

  @override
  void onInit() {
    super.onInit();
    _wasOffline = _connectivity.offline.value;
    _offlineSub = _connectivity.offline.listen(_onConnectivity);
    unawaited(_resendPending());
  }

  @override
  void onClose() {
    _closed = true;
    _sendToken++;
    unawaited(_offlineSub?.cancel());
    super.onClose();
  }

  // --------------------------------------------------------------- navigation

  /// The Help state OpenPencil draws: a send in flight outranks the form, a failed
  /// send outranks it too, and a finished send stays until dismissed.
  HelpState get state {
    if (sending.value) return HelpState.sending;
    if (_page.value == HelpState.feedbackSent) return HelpState.feedbackSent;
    if (_sendError.value != null) return HelpState.sendFailed;
    return _page.value;
  }

  /// The FAQ entry the answer frame shows; the questions and answers
  /// themselves are bundled copy for the view.
  int get answerIndex => _answerIndex.value;

  void openFaq() {
    _page.value = HelpState.faqList;
  }

  void openAnswer(int index) {
    _answerIndex.value = index;
    _page.value = HelpState.anAnswer;
  }

  /// One step back: an answer returns to the FAQ list, anything else on the
  /// feedback path returns to the dots guide.
  void back() {
    _sendError.value = null;
    if (_page.value == HelpState.anAnswer) {
      _page.value = HelpState.faqList;
    } else if (_page.value == HelpState.feedbackSent) {
      dismissSent();
    } else {
      _page.value = HelpState.readTheDots;
    }
  }

  void openFeedbackForm() {
    _sendError.value = null;
    _page.value = HelpState.feedbackForm;
  }

  /// Leaves the sent frame for the dots guide, with an empty form for the
  /// next note.
  void dismissSent() {
    if (_page.value != HelpState.feedbackSent) return;
    _page.value = HelpState.readTheDots;
    kind.value = null;
    text.value = '';
    attachLog.value = false;
  }

  // -------------------------------------------------------------------- form

  void setKind(FeedbackKind value) => kind.value = value;

  /// Keeps the longest note the form accepts.
  void setText(String value) {
    text.value = value.length > maxTextLength
        ? value.substring(0, maxTextLength)
        : value;
  }

  void setAttachLog(bool value) => attachLog.value = value;

  /// True when the note can be sent: a kind, some text, and no send running.
  bool get canSend =>
      kind.value != null && text.value.trim().isNotEmpty && !sending.value;

  // --------------------------------------------------------------------- send

  /// Stores the note on the phone, then posts it. A reply that received the
  /// note clears the stored copy and shows the sent frame; any error, or a
  /// reply that did not receive it, keeps the note stored and shows the
  /// failed frame. A second call while one runs does nothing.
  Future<void> send() async {
    if (sending.value || !canSend) return;
    final noteKind = kind.value!;
    String? log;
    if (attachLog.value) {
      final lines = await _readLogLines();
      if (_closed) return;
      final kept = lines.length > maxLogLines
          ? lines.sublist(lines.length - maxLogLines)
          : lines;
      log = kept.join('\n');
    }
    final note = FeedbackNote(
      kind: noteKind,
      text: text.value.trim(),
      appVersion: _version.version.value,
      log: log,
    );
    await _deliver(note);
  }

  void _onConnectivity(bool offline) {
    if (_closed) return;
    final wasOffline = _wasOffline ?? offline;
    _wasOffline = offline;
    if (wasOffline && !offline) unawaited(_resendPending());
  }

  /// Posts the note still owed, on opening and on a reconnect, without
  /// touching the page: the person may be typing another one.
  Future<void> _resendPending() async {
    if (_resending || sending.value || _connectivity.offline.value) return;
    _resending = true;
    try {
      final stored = await _pending.read();
      if (stored == null || _closed || sending.value) return;
      final savedNotes = _savedNotes;
      final reply = await _feedback.submit(stored);
      // A note sent meanwhile has taken the stored place.
      if (reply.received && savedNotes == _savedNotes) await _pending.clear();
    } catch (error) {
      AppLogger.instance.log(
        'Feedback resend failed',
        tag: 'help',
        error: error,
      );
    } finally {
      _resending = false;
    }
  }

  Future<void> _deliver(FeedbackNote note) async {
    if (sending.value) return;
    final token = ++_sendToken;
    sending.value = true;
    _sendError.value = null;
    _page.value = HelpState.feedbackForm;
    try {
      _savedNotes++;
      await _pending.save(note);
      if (_closed || token != _sendToken) return;
      final reply = await _feedback.submit(note);
      // Cleared even after the page is left, or the note would be sent twice.
      if (reply.received) await _pending.clear();
      if (_closed || token != _sendToken) return;
      if (!reply.received) {
        _sendError.value = const FormatException('Feedback not received');
        return;
      }
      _page.value = HelpState.feedbackSent;
    } on ApiException catch (error) {
      if (_closed || token != _sendToken) return;
      _sendError.value = error;
      AppLogger.instance.log('Feedback send failed', tag: 'help', error: error);
    } catch (error) {
      if (_closed || token != _sendToken) return;
      _sendError.value = error;
    } finally {
      if (token == _sendToken) sending.value = false;
    }
  }

  /// The clock the screen reads.
  DateTime get now => _now();

  /// The last send error, for the view's own formatting.
  Object? get sendError => _sendError.value;
}
