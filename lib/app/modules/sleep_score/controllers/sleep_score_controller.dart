import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/readiness_components.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/sleep_score.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';

/// The What shaped the score states OpenPencil draws, in priority order: the read
/// in flight, a failed read, a night with no score, a trimmed night the server
/// left unscored, one factor opened, and the night's factors.
enum SleepScorePageState {
  loading,
  failed,
  noScore,
  editedNoScore,
  detail,
  rated,
}

/// Sleep › What shaped the score: the night's score and band, the factors
/// that made it, the awake scale behind the staying asleep rating, and the
/// night's wake times for the detail view.
///
/// The ratings come from the server. The app draws them and never recomputes
/// them.
class SleepScoreController extends GetxController {
  SleepScoreController({
    required this.dayKey,
    required SleepService sleep,
    required NotesService notes,
  }) : _sleep = sleep,
       _notes = notes;

  /// The hand note slots of the three states that carry one.
  static const String ratedNoteSlot =
      'sleep.what-shaped-the-score.00-time-asleep-staying-asleep-rated';
  static const String detailNoteSlot = 'sleep.what-shaped-the-score.01-detail';
  static const String noScoreNoteSlot =
      'sleep.what-shaped-the-score.03-no-score';

  /// The factored night.
  final String dayKey;

  final SleepService _sleep;
  final NotesService _notes;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<SleepScore> score = Rxn<SleepScore>();

  /// The night's sessions, for the detail view's wake times. A failed read
  /// leaves the times out without failing the page.
  final Rxn<SleepDay> day = Rxn<SleepDay>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// True when the night exists and its times were trimmed. The server nulls
  /// the score of a trimmed night, so this tells that apart from a night the
  /// strap never recorded.
  final RxBool edited = false.obs;

  /// The factor the detail view shows.
  final RxnString detailKey = RxnString();

  /// Counts loads so a slower read cannot overwrite a newer one.
  int _generation = 0;

  StreamSubscription<String>? _changes;

  @override
  void onInit() {
    super.onInit();
    _changes = _sleep.changes.listen((changed) {
      if (changed != dayKey) return;
      unawaited(load());
    });
    unawaited(load());
  }

  @override
  void onClose() {
    unawaited(_changes?.cancel());
    super.onClose();
  }

  /// The page state OpenPencil names.
  SleepScorePageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return SleepScorePageState.loading;
      case LoadStatus.failed:
        return SleepScorePageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (!(score.value?.hasScore ?? false)) {
      return edited.value
          ? SleepScorePageState.editedNoScore
          : SleepScorePageState.noScore;
    }
    if (detailFactor != null) return SleepScorePageState.detail;
    return SleepScorePageState.rated;
  }

  /// The label band beside the score; null when the server sends none.
  ReadinessBand? get band => score.value?.band;

  List<SleepScoreFactor> get factors =>
      score.value?.factors ?? const <SleepScoreFactor>[];

  SleepScoreFactor? factor(String key) => score.value?.factor(key);

  /// The rating the server gave [key]; null when the factor is absent.
  SleepFactorRating? ratingOf(String key) => factor(key)?.rating;

  /// The factor the detail view shows, or null when none is open.
  SleepScoreFactor? get detailFactor {
    final key = detailKey.value;
    return key == null ? null : score.value?.factor(key);
  }

  /// The awake minute bounds the detail scale draws.
  SleepScoreAwakeThresholds? get awakeThresholds =>
      score.value?.thresholds?.awake;

  /// The night's wake times, oldest first, from its awake stages.
  List<DateTime> get wakeTimes {
    final stages = day.value?.main?.stages ?? const <SleepStagePoint>[];
    final times = [
      for (final stage in stages)
        if (stage.kind == SleepStageKind.awake) stage.start,
    ];
    times.sort();
    return times;
  }

  /// How often the night woke: the served count, else the awake stages.
  int? get wakeCount =>
      day.value?.main?.wakes ?? (wakeTimes.isEmpty ? null : wakeTimes.length);

  /// The night's session id, as the adjust and delete routes name it.
  String? get sessionId => day.value?.main?.id;

  /// The hand note for the state on screen, or null when it has none.
  String? get note => switch (pageState) {
    SleepScorePageState.rated => dayNotes.value?.text(ratedNoteSlot),
    SleepScorePageState.detail => dayNotes.value?.text(detailNoteSlot),
    SleepScorePageState.noScore => dayNotes.value?.text(noScoreNoteSlot),
    SleepScorePageState.loading ||
    SleepScorePageState.failed ||
    SleepScorePageState.editedNoScore => null,
  };

  /// Reads the score and the day in parallel, plus the day's notes. Only the
  /// score read decides the page state.
  ///
  /// A later load wins: both reads check the load count before they write, so
  /// a slower day read cannot replace a newer one.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    score.value = null;
    day.value = null;
    edited.value = false;
    detailKey.value = null;
    final notesFuture = _readNotes(generation);
    final dayFuture = _readDay(generation);
    await Future.wait([_readScore(generation, dayFuture), dayFuture]);
    await notesFuture;
  }

  /// Opens the detail view on [key]; false when the night has no such factor.
  bool openDetail(String key) {
    if (score.value?.factor(key) == null) return false;
    detailKey.value = key;
    return true;
  }

  void closeDetail() => detailKey.value = null;

  Future<void> _readScore(int generation, Future<void> dayRead) async {
    try {
      final read = await _sleep.fetchScore(dayKey);
      if (generation != _generation) return;
      // A scoreless night is told from a trimmed one before the page leaves
      // loading, so the no-score frame never flashes first.
      final trimmed = read.hasScore ? false : await _readEdited(dayRead);
      if (generation != _generation) return;
      edited.value = trimmed;
      score.value = read;
      status.value = LoadStatus.ready;
    } on ApiException {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    } catch (error) {
      if (generation != _generation) return;
      AppLogger.instance.log(
        'Sleep score failed',
        tag: 'sleep_score',
        error: error,
      );
      status.value = LoadStatus.failed;
    }
  }

  /// Whether the night's main session was trimmed, read from its own times.
  /// A night with no session, or a failed read, is not edited.
  Future<bool> _readEdited(Future<void> dayRead) async {
    await dayRead;
    final id = sessionId;
    if (id == null) return false;
    try {
      return (await _sleep.fetchTimes(id)).edited;
    } catch (error) {
      AppLogger.instance.log(
        'Sleep score times failed',
        tag: 'sleep_score',
        error: error,
      );
      return false;
    }
  }

  Future<void> _readDay(int generation) async {
    try {
      final read = await _sleep.fetchDay(dayKey);
      if (generation != _generation) return;
      day.value = read;
    } catch (error) {
      AppLogger.instance.log(
        'Sleep score day failed',
        tag: 'sleep_score',
        error: error,
      );
    }
  }

  Future<void> _readNotes(int generation) async {
    try {
      final notes = await _notes.fetchDay(dayKey);
      if (generation != _generation) return;
      dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Sleep score notes failed',
        tag: 'sleep_score',
        error: error,
      );
    }
  }
}
