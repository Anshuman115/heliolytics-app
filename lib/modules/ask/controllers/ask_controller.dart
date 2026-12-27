import 'dart:async';

import 'package:dio/dio.dart' show DioException;
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/data/models/activity_metric.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/data/models/readiness_components.dart';
import 'package:heliolytics/data/models/sleep_score.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/answer_events.dart';
import 'package:heliolytics/data/services/ai/answer_feed.dart';
import 'package:heliolytics/data/services/ai/ask_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/today_day_key_service.dart';
import 'package:heliolytics/data/services/health/activities_service.dart';
import 'package:heliolytics/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';

/// Whether questions can be asked, and if not, why.
enum AskGate {
  loading,

  /// The server has no AI yet.
  serverTooOld,

  /// The server cannot be reached and this phone has no saved settings.
  offline,
  failed,
  notEnabled,

  /// The server holds a key it can no longer read.
  keyLost,

  /// The ChatGPT sign-in ended.
  signInAgain,
  turnedOff,
  ready,
}

/// A question a new chat offers.
enum AskStarter {
  // These fit only some days.
  lowRecovery,
  goodRecovery,
  shortSleep,
  recentWorkout,

  // These fit every day.
  weekChange,
  bestDays,
  fitness,
  tonight,
}

/// The chat on the Ask tab and the past chats.
///
/// The server writes an answer on its own; this controller only follows it.
/// It stops following while the app is in the background and catches up when
/// the app returns.
class AskController extends GetxController {
  AskController({
    required AskService ask,
    required AiSettingsService settings,
    required ConnectivityState connectivity,
    required DailyMetricsService daily,
    required SleepService sleep,
    required ActivitiesService activities,
    required TodayDayKeyService dayKey,
    DateTime Function()? now,
  }) : _ask = ask,
       _settings = settings,
       _connectivity = connectivity,
       _daily = daily,
       _sleep = sleep,
       _activities = activities,
       _dayKey = dayKey,
       _now = now ?? DateTime.now;

  static const int starterCount = 4;

  /// How long ago a workout may have ended to be asked about.
  static const Duration _recentWorkout = Duration(hours: 24);

  /// The page does not wait longer than this to fit its questions to the day.
  static const Duration _starterWait = Duration(seconds: 3);

  static const List<AskStarter> _anyDay = [
    AskStarter.weekChange,
    AskStarter.bestDays,
    AskStarter.fitness,
    AskStarter.tonight,
  ];

  final AskService _ask;
  final AiSettingsService _settings;
  final ConnectivityState _connectivity;
  final DailyMetricsService _daily;
  final SleepService _sleep;
  final ActivitiesService _activities;
  final TodayDayKeyService _dayKey;
  final DateTime Function() _now;

  /// The questions a new chat offers; null before the first read.
  final Rxn<List<AskStarter>> starters = Rxn<List<AskStarter>>();

  /// Why the AI settings did not load.
  final Rxn<Object> settingsFailure = Rxn<Object>();

  /// The question being typed. It stays while other tabs are open.
  final RxString draft = ''.obs;

  /// The open chat, or null for a new one.
  final RxnString chatId = RxnString();

  /// Every message of the chat but the running answer.
  final RxList<AiMessage> messages = <AiMessage>[].obs;

  /// The answer being written, always the last message of the chat.
  final Rxn<AiMessage> live = Rxn<AiMessage>();

  /// What the AI reads now; null before the first read and while it writes.
  final Rxn<AiSource> reading = Rxn<AiSource>();

  /// The question on its way to the server.
  final RxnString sending = RxnString();

  /// Why the last question, retry or stop did not reach the server.
  final Rxn<Object> problem = Rxn<Object>();
  final RxBool stopping = false.obs;

  /// The running answer cannot be followed now. The server still writes it.
  final RxBool connectionLost = false.obs;

  final RxBool chatLoading = false.obs;
  final Rxn<Object> chatFailure = Rxn<Object>();

  /// The past chats, newest first; null before the first read.
  final Rxn<List<AiChatSummary>> chats = Rxn<List<AiChatSummary>>();
  final Rxn<Object> chatsFailure = Rxn<Object>();

  StreamSubscription<AnswerEvent>? _following;
  StreamSubscription<void>? _regained;
  late final AppLifecycleListener _lifecycle;
  bool _away = false;

  /// The answer the server was asked to write again. Until it agrees, it
  /// still has the old one, so there is nothing to follow.
  String? _retrying;

  /// Moves on when another chat takes the page, so a late reply for the
  /// earlier one is dropped.
  int _visit = 0;

  AskGate get gate {
    final settings = _settings.settings.value;
    final failure = settingsFailure.value;
    if (failure is AiServerTooOld) return AskGate.serverTooOld;
    if (settings == null) {
      if (failure == null) return AskGate.loading;
      return failure is DioException ? AskGate.offline : AskGate.failed;
    }
    if (!settings.keyReadable) return AskGate.keyLost;
    if (settings.needsAttention) return AskGate.signInAgain;
    if (!settings.configured) return AskGate.notEnabled;
    return settings.enabled ? AskGate.ready : AskGate.turnedOff;
  }

  bool get offline => _connectivity.offline.value;

  /// A question or an answer is under way, so another one has to wait.
  bool get busy => sending.value != null || live.value != null;

  /// Questions count against the owner's ChatGPT plan.
  bool get usesChatGpt => _settings.settings.value?.usesChatGpt ?? false;

  /// Nothing is asked or open. It does not look at [live], which changes with
  /// every piece of text: a question is always there before its answer.
  bool get blank =>
      messages.isEmpty &&
      sending.value == null &&
      !chatLoading.value &&
      chatFailure.value == null;

  int get draftLength => draft.value.trim().runes.length;

  bool get canSend =>
      gate == AskGate.ready &&
      !busy &&
      !chatLoading.value &&
      chatFailure.value == null &&
      draftLength > 0 &&
      draftLength <= AskService.maxQuestion;

  @override
  void onInit() {
    super.onInit();
    _lifecycle = AppLifecycleListener(onHide: _leaveApp, onResume: _return);
    _regained = _connectivity.connectionRegained.listen((_) {
      if (connectionLost.value) checkAgain();
    });
    unawaited(loadSettings());
    unawaited(loadStarters());
  }

  @override
  void onClose() {
    _visit++;
    _lifecycle.dispose();
    unawaited(_regained?.cancel());
    unawaited(_following?.cancel());
    super.onClose();
  }

  Future<void> loadSettings() async {
    settingsFailure.value = null;
    try {
      await _settings.refreshSettings();
    } catch (error) {
      settingsFailure.value = error;
    }
  }

  /// Picks the questions that fit today, then fills up with ones that always
  /// fit, starting at another one each day. What cannot be read is left out.
  Future<void> loadStarters() async {
    final today = _dayKey.today.value;
    final (day, night, workouts) = await (
      _orNull(_daily.fetchDay(today)),
      _orNull(_sleep.fetchScore(today)),
      _orNull(_activities.fetchRange(shiftDayKey(today, -1), today)),
    ).wait;
    final asleep = night?.factors
        .where((factor) => factor.key == 'asleep')
        .firstOrNull
        ?.rating;
    final since = _now().subtract(_recentWorkout);
    final first = dayKeyToDate(today).day % _anyDay.length;
    starters.value = [
      if (day?.readinessBand == ReadinessBand.low) AskStarter.lowRecovery,
      if (day?.readinessBand == ReadinessBand.good) AskStarter.goodRecovery,
      if (asleep == SleepFactorRating.holdingBackALittle ||
          asleep == SleepFactorRating.holdingBack)
        AskStarter.shortSleep,
      if (workouts?.any(
            (workout) =>
                workout.kind == ActivityKind.workout &&
                workout.endedAt.isAfter(since),
          ) ??
          false)
        AskStarter.recentWorkout,
      ..._anyDay.skip(first),
      ..._anyDay.take(first),
    ].take(starterCount).toList();
  }

  Future<T?> _orNull<T>(Future<T> read) => read
      .then<T?>((value) => value)
      .timeout(_starterWait)
      .catchError((Object _) => null);

  /// Reads again what failed, for a return to the tab.
  void retryFailed() {
    if (blank) unawaited(loadStarters());
    if (settingsFailure.value != null) unawaited(loadSettings());
    if (connectionLost.value) checkAgain();
    final id = chatId.value;
    if (chatFailure.value != null && id != null) unawaited(openChat(id));
  }

  /// Asks the draft.
  Future<void> send() async {
    if (!canSend) return;
    final question = draft.value.trim();
    draft.value = '';
    await _askQuestion(question, typed: true);
  }

  /// Asks a starter question. A draft stays as it is.
  Future<void> askStarter(String question) async {
    if (gate == AskGate.ready && !busy) await _askQuestion(question);
  }

  /// A [typed] question that fails goes back in front of the draft.
  Future<void> _askQuestion(String question, {bool typed = false}) async {
    final visit = _visit;
    problem.value = null;
    sending.value = question;
    try {
      final asked = await _ask.ask(question, chatId: chatId.value);
      if (visit != _visit) return;
      final now = DateTime.now().toUtc();
      chatId.value = asked.chatId;
      messages.add(
        AiMessage(
          id: asked.questionId,
          role: AiRole.user,
          text: question,
          status: AiMessageStatus.done,
          sources: const [],
          createdAt: now,
        ),
      );
      sending.value = null;
      _start(asked.answerId);
    } catch (error) {
      if (draft.value.isEmpty) {
        draft.value = question;
      } else if (typed) {
        draft.value = '$question\n${draft.value}';
      }
      if (visit != _visit) return;
      sending.value = null;
      _refused(error);
    }
  }

  /// Writes the last answer again.
  Future<void> retryAnswer() async {
    if (busy) return;
    final visit = _visit;
    final failed = messages.last;
    problem.value = null;
    messages.removeLast();
    _begin(failed.id);
    _retrying = failed.id;
    try {
      await _ask.retry(failed.id);
      if (visit != _visit) return;
      _retrying = null;
      _follow();
    } catch (error) {
      if (visit != _visit) return;
      _retrying = null;
      live.value = null;
      messages.add(failed);
      _refused(error);
    }
  }

  Future<void> stop() async {
    final id = live.value?.id;
    if (id == null || stopping.value) return;
    problem.value = null;
    stopping.value = true;
    try {
      await _ask.stop(id);
      if (connectionLost.value) checkAgain();
    } catch (error) {
      if (live.value?.id != id) return;
      stopping.value = false;
      problem.value = error;
    }
  }

  void newChat() {
    _clear();
    unawaited(loadStarters());
  }

  void _clear() {
    _visit++;
    unawaited(_following?.cancel());
    _following = null;
    _retrying = null;
    chatId.value = null;
    messages.clear();
    live.value = null;
    reading.value = null;
    sending.value = null;
    problem.value = null;
    stopping.value = false;
    connectionLost.value = false;
    chatLoading.value = false;
    chatFailure.value = null;
  }

  Future<void> openChat(String id) async {
    _clear();
    final visit = _visit;
    chatId.value = id;
    chatLoading.value = true;
    try {
      final chat = await _ask.chat(id);
      if (visit != _visit) return;
      _show(chat);
    } catch (error) {
      if (visit != _visit) return;
      chatFailure.value = error;
    }
    chatLoading.value = false;
  }

  Future<void> loadChats() async {
    chatsFailure.value = null;
    try {
      chats.value = await _ask.chats();
    } catch (error) {
      chatsFailure.value = error;
    }
  }

  /// Returns false when the server still has the chat.
  Future<bool> deleteChat(String id) async {
    try {
      await _ask.deleteChat(id);
    } catch (_) {
      return false;
    }
    chats.value = [
      for (final chat in chats.value ?? const <AiChatSummary>[])
        if (chat.id != id) chat,
    ];
    if (chatId.value == id) newChat();
    return true;
  }

  /// Returns false when the server still has the chats.
  Future<bool> deleteAllChats() async {
    try {
      await _ask.deleteAll();
    } catch (_) {
      return false;
    }
    chats.value = const [];
    newChat();
    return true;
  }

  /// Follows the running answer again after its connection was lost.
  void checkAgain() {
    connectionLost.value = false;
    _follow();
  }

  /// Reads what a refusal says about the server: AI was turned off, or this
  /// chat has an answer this page does not show.
  void _refused(Object error) {
    problem.value = error;
    if (error is! ApiException) return;
    final id = chatId.value;
    switch (error.code) {
      case 'ai_off' || 'ai_not_set_up':
        unawaited(loadSettings());
      case 'ai_busy' when id != null:
        unawaited(_readAgain(id));
    }
  }

  void _begin(String answerId) {
    reading.value = null;
    stopping.value = false;
    connectionLost.value = false;
    live.value = AiMessage(
      id: answerId,
      role: AiRole.assistant,
      text: '',
      status: AiMessageStatus.running,
      sources: const [],
      createdAt: DateTime.now().toUtc(),
    );
  }

  void _start(String answerId) {
    _begin(answerId);
    _follow();
  }

  void _follow() {
    final id = live.value?.id;
    if (id == null || id == _retrying || _away) return;
    unawaited(_following?.cancel());
    _following = _ask
        .answer(id)
        .listen(_onEvent, onError: _onLost, cancelOnError: true);
  }

  void _onEvent(AnswerEvent event) {
    final current = live.value;
    if (current == null) return;
    switch (event) {
      case AnswerSnapshot(:final message):
        live.value = message;
        reading.value = null;
      case AnswerDelta(:final text):
        reading.value = null;
        live.value = current.withText(current.text + text);
      case AnswerUsing(:final source):
        reading.value = source;
      case AnswerDone(:final message):
        _finish(message);
    }
  }

  void _finish(AiMessage answer) {
    live.value = null;
    reading.value = null;
    stopping.value = false;
    connectionLost.value = false;
    messages.add(answer);
  }

  void _onLost(Object error) {
    final id = chatId.value;
    if (id == null) return;
    unawaited(_readAgain(id, follow: !AnswerFeed.isRefusal(error)));
  }

  /// Reads the chat to learn how its answer ended. A saved copy on this phone
  /// does not know. [follow] is false when the server just refused to send the
  /// running answer.
  Future<void> _readAgain(String id, {bool follow = true}) async {
    final visit = _visit;
    try {
      final chat = await _ask.chat(id);
      if (visit != _visit) return;
      if (!offline) {
        _show(chat, follow: follow);
        if (!follow) connectionLost.value = live.value != null;
        return;
      }
    } catch (_) {
      if (visit != _visit) return;
    }
    connectionLost.value = live.value != null;
  }

  void _show(AiChat chat, {bool follow = true}) {
    final running = chat.messages.isNotEmpty && chat.messages.last.running;
    messages.assignAll(
      running
          ? chat.messages.sublist(0, chat.messages.length - 1)
          : chat.messages,
    );
    reading.value = null;
    live.value = running ? chat.messages.last : null;
    if (!running) {
      stopping.value = false;
      return;
    }
    // The answer is on the page now, so nothing has to say that it runs.
    problem.value = null;
    if (offline) {
      connectionLost.value = true;
    } else if (follow) {
      _follow();
    }
  }

  void _leaveApp() {
    _away = true;
    unawaited(_following?.cancel());
    _following = null;
  }

  void _return() {
    if (!_away) return;
    _away = false;
    if (live.value != null) checkAgain();
  }
}
