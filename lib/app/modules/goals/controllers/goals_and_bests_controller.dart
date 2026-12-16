import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/display_format.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/goals.dart';
import 'package:heliolytics/app/data/models/rewards.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/goals_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/rewards_service.dart';

/// The Goals and bests page states OpenPencil draws, in priority order.
enum GoalsAndBestsPageState {
  loading,

  /// OpenPencil draws no frame: the page has nothing to show.
  failed,

  /// The page shows the phone's saved copy.
  offline,

  /// The about sheet is open over the page.
  aboutSheet,

  /// No workout this week and no best set yet.
  empty,

  /// The week, streak, bests, next badge and badge count.
  weekAndBests,
}

/// Goals and bests: this week against the weekly goal, the weekly streak, the
/// six personal bests, the next badge and the badge count.
///
/// OpenPencil draws the page in two frames: the week, streak and bests cards in one
/// and the next badge, badges and link rows in the other. They are the two
/// halves of one scrolling page, so both are [weekAndBests] and the frame the
/// view captures depends on its scroll offset.
///
/// The page state priority is: loading, failed, about sheet, offline, empty,
/// week and bests. The offline frame draws the banner over the page, and the
/// about sheet is a modal over either.
class GoalsAndBestsController extends GetxController {
  GoalsAndBestsController({
    required RewardsService rewards,
    required GoalsService goals,
    required NotesService notes,
    required ConnectivityState connectivity,
    String Function()? today,
  }) : _rewards = rewards,
       _goals = goals,
       _notes = notes,
       _connectivity = connectivity,
       _today = today ?? todayDayKey;

  /// The row's hand note slot.
  static const String noteSlot = 'goals-recaps.goals-and-bests';

  /// The days the week card's strip draws.
  static const int weekDays = 7;

  /// The weeks the streak strip draws, ending with this week.
  static const int streakWindowWeeks = 12;

  /// The six bests the page draws.
  static const int bestsTotal = 6;

  final RewardsService _rewards;
  final GoalsService _goals;
  final NotesService _notes;
  final ConnectivityState _connectivity;
  final String Function() _today;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<Rewards> rewards = Rxn<Rewards>();
  final Rxn<Goals> goals = Rxn<Goals>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();
  final RxBool infoOpen = false.obs;

  /// The best whose sheet is open, or null when it is closed.
  final Rxn<BestKind> bestSheetKind = Rxn<BestKind>();

  /// The best drawn in the open sheet: the tile's value at once, then the
  /// fetched one.
  final Rxn<PersonalBest> bestSheet = Rxn<PersonalBest>();

  /// The sheet's own read: loading, ready, or failed with the tile's value
  /// kept.
  final Rx<LoadStatus> bestSheetStatus = LoadStatus.loading.obs;

  int _bestGeneration = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the rewards, the goals for the link row and the hand note. Only the
  /// rewards decide the page state; the goals and the note fill their own
  /// parts and log a failure.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final notesFuture = _readNotes();
    final goalsFuture = _readGoals();
    try {
      rewards.value = await _rewards.fetch();
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      status.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Goals and bests failed',
        tag: 'goals_and_bests',
        error: error,
      );
    } catch (error) {
      status.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Goals and bests failed',
        tag: 'goals_and_bests',
        error: error,
      );
    }
    await Future.wait([notesFuture, goalsFuture]);
  }

  /// The page state OpenPencil names.
  GoalsAndBestsPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return GoalsAndBestsPageState.loading;
      case LoadStatus.failed:
        return GoalsAndBestsPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (infoOpen.value) return GoalsAndBestsPageState.aboutSheet;
    if (offline) return GoalsAndBestsPageState.offline;
    if (empty) return GoalsAndBestsPageState.empty;
    return GoalsAndBestsPageState.weekAndBests;
  }

  /// The rewards came from the phone's saved copy.
  bool get offline => _connectivity.offline.value;

  /// When the saved copy was written; the view names the day.
  DateTime? get savedCopyAt => _connectivity.savedCopyAt.value;

  /// Nothing was worked this week and no best is set.
  bool get empty => weekCount == 0 && bestsSet == 0;

  String get todayKey => _today();

  /// Workouts recorded this week.
  int get weekCount => rewards.value?.week.count ?? 0;

  /// The weekly workout goal.
  int get weekGoal => rewards.value?.week.goal ?? 0;

  /// How many more workouts this week's goal needs.
  int get weekLeft => (weekGoal - weekCount).clamp(0, weekGoal);

  /// The week card's goal dots: filled for each workout, up to the goal.
  int get goalDotsFilled => weekCount.clamp(0, weekGoal);

  /// The seven days this week with a workout, the chosen week start first.
  List<bool> get weekDots {
    final days = rewards.value?.week.days ?? const <String>[];
    final first = _weekStartOf(todayKey);
    return [
      for (var index = 0; index < weekDays; index++)
        days.contains(shiftDayKey(first, index)),
    ];
  }

  /// Today's place in the week, the chosen week start zero; the strip rings
  /// it.
  int get todayIndex =>
      daysSinceWeekStart(dayKeyToDate(todayKey).weekday, displayWeekStartDay());

  /// Weeks in the streak that ends with the last completed week.
  int get streakWeeks => rewards.value?.streak.current ?? 0;

  /// The longest streak on record; null when the server has none.
  int? get bestStreak => rewards.value?.streak.best;

  /// The streak strip: twelve weeks ending with this week, filled where the
  /// goal was met. This week is the last slot, still in progress.
  List<bool> get streakDots {
    final weeks = rewards.value?.streak.weeks ?? const <String>[];
    final first = shiftDayKey(
      _weekStartOf(todayKey),
      -7 * (streakWindowWeeks - 1),
    );
    return [
      for (var index = 0; index < streakWindowWeeks; index++)
        weeks.contains(shiftDayKey(first, 7 * index)),
    ];
  }

  /// The slot of the week in progress on the streak strip.
  int get thisWeekSlot => streakWindowWeeks - 1;

  /// The best for [kind], or null when it is not set.
  PersonalBest? best(BestKind kind) => rewards.value?.best(kind);

  /// Opens [kind]'s sheet with the best already loaded, then reads it again.
  /// A reply for a kind that is no longer open is dropped.
  void openBest(BestKind kind) {
    final generation = ++_bestGeneration;
    bestSheetKind.value = kind;
    bestSheet.value = best(kind);
    bestSheetStatus.value = LoadStatus.loading;
    unawaited(_readBest(kind, generation));
  }

  /// Closes the sheet; a read still running for it is dropped.
  void closeBest() {
    _bestGeneration++;
    bestSheetKind.value = null;
    bestSheet.value = null;
  }

  /// True when the open sheet's best has no value.
  bool get bestNotSet => !(bestSheet.value?.isSet ?? false);

  Future<void> _readBest(BestKind kind, int generation) async {
    try {
      final best = await _rewards.fetchBest(kind);
      if (generation != _bestGeneration || bestSheetKind.value != kind) return;
      bestSheet.value = best;
      bestSheetStatus.value = LoadStatus.ready;
    } catch (error) {
      if (generation != _bestGeneration || bestSheetKind.value != kind) return;
      bestSheetStatus.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Goals and bests best sheet failed',
        tag: 'goals_and_bests',
        error: error,
      );
    }
  }

  /// How many of the six bests are set.
  int get bestsSet => rewards.value?.bestsSet ?? 0;

  /// The badge closest to being earned, or null when every badge is earned.
  NextBadge? get nextBadge => rewards.value?.nextBadge;

  /// How many more the next badge needs.
  int get nextBadgeLeft => nextBadge?.remaining ?? 0;

  int get badgesEarned => rewards.value?.badges.earned ?? 0;

  int get badgesTotal => rewards.value?.badges.total ?? 0;

  /// The goals row's weekly workout goal; null when the goals read failed.
  int? get weeklyWorkoutGoal => goals.value?.workoutsPerWeek;

  /// The server's hand note for this row, or null.
  String? get note => dayNotes.value?.text(noteSlot);

  void openInfo() => infoOpen.value = true;

  void closeInfo() => infoOpen.value = false;

  /// The first day of the week that holds [dayKey], on the chosen week start.
  static String _weekStartOf(String dayKey) =>
      weekStartKey(dayKey, startWeekday: displayWeekStartDay());

  Future<void> _readNotes() async {
    try {
      dayNotes.value = await _notes.fetchDay(todayKey);
    } catch (error) {
      AppLogger.instance.log(
        'Goals and bests notes failed',
        tag: 'goals_and_bests',
        error: error,
      );
    }
  }

  Future<void> _readGoals() async {
    try {
      goals.value = await _goals.fetch();
    } catch (error) {
      AppLogger.instance.log(
        'Goals and bests goals failed',
        tag: 'goals_and_bests',
        error: error,
      );
    }
  }
}
