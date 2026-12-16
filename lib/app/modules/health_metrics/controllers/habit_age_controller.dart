import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/core/utils/age.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/habit_age_week.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';

/// The Habit Age page states OpenPencil draws (`health-metrics/habit-age`).
enum HabitAgePageState {
  loading,
  failed,
  offline,
  building,
  notEnoughData,
  needsProfile,
  estimate,
}

/// The pace of aging as a word: below one year a year is slower, exactly one
/// is the same and above one is faster.
enum HabitAgePace { slower, same, faster }

/// Health metrics › Habit Age: the week's age estimate, its likely range and
/// pace, the six habits behind it and the coverage that withholds it.
///
/// Getters only; the view formats them and holds the copy.
class HabitAgeController extends GetxController {
  HabitAgeController({
    required this.dayKey,
    required HealthMetricsService healthMetrics,
    required NotesService notes,
    required ProfileService profile,
    required ConnectivityState connectivity,
  }) : _health = healthMetrics,
       _notes = notes,
       _profile = profile,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.habit-age';

  /// The withheld reason for a still-learning estimate.
  static const String buildingReason = 'building';

  /// The withheld reason for a week without enough full days or sleep nights.
  static const String notEnoughDataReason = 'not_enough_data';

  /// The withheld reason for a profile without a birth date or sex.
  static const String needsProfileReason = 'needs_profile';

  static final DateFormat _clock = DateFormat('HH:mm');

  /// The day this page shows; its Monday starts the week the route reads.
  final String dayKey;

  final HealthMetricsService _health;
  final NotesService _notes;
  final ProfileService _profile;
  final ConnectivityState _connectivity;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<HabitAgeWeek> habitAge = Rxn<HabitAgeWeek>();
  final Rxn<UserProfileDetails> profile = Rxn<UserProfileDetails>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// True while the info sheet is over the page.
  final RxBool infoOpen = false.obs;

  /// Bumped by every [load]; a read that finishes after a newer one started
  /// writes nothing, so a stale reply never replaces the newer week.
  int _generation = 0;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then the saved copy, then the reason the server withheld the estimate,
  /// then the estimate itself.
  HabitAgePageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return HabitAgePageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return HabitAgePageState.failed;
      case LoadStatus.ready:
        break;
    }
    final week = habitAge.value;
    if (week == null) return HabitAgePageState.failed;
    if (_connectivity.offline.value) return HabitAgePageState.offline;
    switch (week.withheld) {
      case buildingReason:
        return HabitAgePageState.building;
      case notEnoughDataReason:
        return HabitAgePageState.notEnoughData;
      case needsProfileReason:
        return HabitAgePageState.needsProfile;
    }
    if (week.withheld != null) return HabitAgePageState.notEnoughData;
    return week.hasEstimate
        ? HabitAgePageState.estimate
        : HabitAgePageState.notEnoughData;
  }

  double? get age => habitAge.value?.age;

  double? get low => habitAge.value?.low;

  double? get high => habitAge.value?.high;

  /// The pace of aging in years per year, or null while it is withheld.
  double? get pace => habitAge.value?.pace;

  /// The pace as a word. A pace of exactly one year a year is the same.
  HabitAgePace? get paceWord {
    final pace = this.pace;
    if (pace == null) return null;
    if (pace < 1) return HabitAgePace.slower;
    if (pace > 1) return HabitAgePace.faster;
    return HabitAgePace.same;
  }

  String? get nextUpdate => habitAge.value?.nextUpdate;

  /// The six habits behind the estimate, in the server's order.
  List<HabitAgeHabit> get habits =>
      habitAge.value?.habits ?? const <HabitAgeHabit>[];

  /// The sum of the habit effects, in years. A withheld habit adds nothing.
  double get habitsTotalYears =>
      habits.fold(0, (sum, habit) => sum + (habit.effectYears ?? 0));

  /// The habits whose effect is withheld, with the reason the server gives.
  List<HabitAgeHabit> get missingHabits =>
      habits.where((habit) => habit.reason != null).toList();

  HabitAgeCoverage? get wornDays => habitAge.value?.wornDays;

  HabitAgeCoverage? get fullDays => habitAge.value?.fullDays;

  HabitAgeCoverage? get sleepNights => habitAge.value?.sleepNights;

  /// The building card's wear dots, oldest first: one cell per day the
  /// estimate needs, the first worn ones done.
  List<bool> get wornDots {
    final coverage = wornDays;
    if (coverage == null || coverage.of <= 0) return const <bool>[];
    final done = coverage.n.clamp(0, coverage.of);
    return [for (var index = 0; index < coverage.of; index++) index < done];
  }

  /// The person's age on the shown day, or null without a birth date.
  int? get realAge {
    final birthDate = profile.value?.birthDate;
    if (birthDate == null) return null;
    try {
      return ageYearsOn(birthDate, dayKey);
    } on FormatException {
      return null;
    }
  }

  /// The profile fields the estimate needs and the profile does not have:
  /// birth date and sex. Null until a profile read succeeds.
  int? get missingProfileFieldCount {
    final details = profile.value;
    if (details == null) return null;
    var missing = 0;
    if (details.birthDate == null) missing += 1;
    if (details.sex == null) missing += 1;
    return missing;
  }

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : _clock.format(istWallClock(saved));
  }

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  void retry() => unawaited(load());

  void openInfo() => infoOpen.value = true;

  void closeInfo() => infoOpen.value = false;

  /// Reads the week that starts on [dayKey]'s Monday, the profile and the hand
  /// note in parallel. A note or profile failure logs and leaves that value
  /// null; only the week read decides the page state.
  Future<void> load() async {
    final generation = ++_generation;
    status.value = LoadStatus.loading;
    final notes = _readNotes(generation);
    final profileRead = _readProfile(generation);
    try {
      final week = await _health.fetchHabitAge(weekStartKey(dayKey));
      if (generation != _generation) return;
      habitAge.value = week;
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _generation) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (_) {
      if (generation != _generation) return;
      status.value = LoadStatus.failed;
    }
    if (generation != _generation) return;
    await Future.wait<void>([notes, profileRead]);
  }

  Future<void> _readNotes(int generation) async {
    try {
      final notes = await _notes.fetchDay(dayKey);
      if (generation == _generation) dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Habit Age notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }

  Future<void> _readProfile(int generation) async {
    try {
      final details = await _profile.fetchProfile();
      if (generation == _generation) profile.value = details;
    } catch (error) {
      AppLogger.instance.log(
        'Habit Age profile failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
