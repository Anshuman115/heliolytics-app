import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/models/vo2_max_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/health_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';

/// The VO2 max page states OpenPencil draws (`health-metrics/vo2-max`).
enum Vo2MaxPageState {
  loading,
  failed,
  needsProfile,
  noEstimate,
  offline,
  value,
}

/// The profile fields the scale needs. A missing one sends the page to the
/// needs-profile state.
enum Vo2ProfileField { birthDate, sex }

/// Health metrics › VO2 max: the carried estimate, the band the user falls in,
/// the scale under it, the runs behind it and the last 30 days.
class Vo2MaxController extends GetxController {
  Vo2MaxController({
    required String dayKey,
    required HealthMetricsService healthMetrics,
    required NotesService notes,
    required ProfileService profile,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _health = healthMetrics,
       _notes = notes,
       _profile = profile,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.vo2-max';

  /// The reason the server gives when the profile cannot place the user.
  static const String needsProfileReason = 'needsProfile';

  /// The reason the server gives when no workout fed an estimate.
  static const String noEstimateReason = 'noEstimate';

  static final DateFormat _clock = DateFormat('HH:mm');

  final HealthMetricsService _health;
  final NotesService _notes;
  final ProfileService _profile;
  final ConnectivityState _connectivity;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<Vo2MaxDay> vo2Max = Rxn<Vo2MaxDay>();
  final Rxn<UserProfileDetails> profile = Rxn<UserProfileDetails>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// True while the source sheet is open over the value state.
  final RxBool sourceSheetOpen = false.obs;

  /// Counts loads so a slow earlier day cannot replace a newer one.
  int _generation = 0;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then a profile that cannot place the user, then a day with no estimate,
  /// then the saved copy, then the value. The source sheet draws over
  /// whichever of these is showing.
  Vo2MaxPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return Vo2MaxPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return Vo2MaxPageState.failed;
      case LoadStatus.ready:
        break;
    }
    if (vo2Max.value == null) return Vo2MaxPageState.failed;
    if (needsProfile) return Vo2MaxPageState.needsProfile;
    if (noEstimate) return Vo2MaxPageState.noEstimate;
    if (_connectivity.offline.value) return Vo2MaxPageState.offline;
    return Vo2MaxPageState.value;
  }

  Vo2MaxDay? get day => vo2Max.value;

  /// The estimate in ml/kg/min; null when the day has none.
  double? get value => day?.value;

  String? get unit => day?.unit;

  /// The band the value falls in, with its label and edges.
  Vo2MaxBand? get band => day?.band;

  /// The bands under the hero value, low to top.
  List<Vo2MaxBand> get bands => day?.scale?.bands ?? const [];

  /// `FOR MEN 30–39`, the group the bands were picked for.
  String? get scaleCaption => day?.scale?.caption;

  /// The scale band that matches the served band label; null when the server
  /// sends no band or the scale has no matching label.
  int? get bandIndex {
    final label = band?.label;
    if (label == null) return null;
    final index = bands.indexWhere((entry) => entry.label == label);
    return index < 0 ? null : index;
  }

  /// The age the estimate is good for, drawn as `Good for 34`.
  int? get fitnessAgeYears => day?.fitnessAgeYears;

  /// The workouts behind the estimate, newest first.
  List<Vo2MaxSource> get sources => day?.sources ?? const [];

  /// `4`, the runs count beside `From your runs`.
  int get runsCount => sources.length;

  /// The last 30 days, oldest first.
  List<Vo2MaxDayTotal> get totals30 => day?.totals30 ?? const [];

  /// The profile fields the scale needs that the profile leaves out. Empty
  /// while the profile read failed, so only the server's reason decides.
  List<Vo2ProfileField> get missingProfileFields {
    final details = profile.value;
    if (details == null) return const [];
    return [
      if (details.birthDate == null) Vo2ProfileField.birthDate,
      if (details.sex == null) Vo2ProfileField.sex,
    ];
  }

  /// True when the server says the profile cannot place the user.
  bool get needsProfile => day?.reason == needsProfileReason;

  /// True when the day has no estimate.
  bool get noEstimate => value == null || day?.reason == noEstimateReason;

  /// True when the screen can draw the hero value.
  bool get hasValue => value != null;

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : _clock.format(istWallClock(saved));
  }

  @override
  void onInit() {
    super.onInit();
    if (dayKey.value.isEmpty) dayKey.value = todayDayKey();
    unawaited(load());
  }

  /// Moves the page to [day] and reads it again. The sheet closes with the
  /// move.
  Future<void> setDay(String day) async {
    if (day == dayKey.value) return;
    dayKey.value = day;
    sourceSheetOpen.value = false;
    await load();
  }

  void retry() => unawaited(load());

  /// Opens the sources sheet; a day with no sources behind the estimate has
  /// nothing to list, so the sheet stays closed.
  void openSourceSheet() {
    if (sources.isEmpty) return;
    sourceSheetOpen.value = true;
  }

  void closeSourceSheet() => sourceSheetOpen.value = false;

  void toggleSourceSheet() {
    if (sourceSheetOpen.value) {
      sourceSheetOpen.value = false;
      return;
    }
    openSourceSheet();
  }

  /// Reads the day's estimate and the profile in parallel, and the hand note
  /// beside them. A profile or note failure leaves that value null and is
  /// logged; only the estimate decides the page's failed state.
  Future<void> load() async {
    final generation = ++_generation;
    final key = dayKey.value;
    status.value = LoadStatus.loading;
    final profileRead = _readProfile(generation, key);
    final notes = _readNotes(generation, key);
    try {
      final day = await _health.fetchVo2Max(key);
      if (generation != _generation) return;
      vo2Max.value = day;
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
    await Future.wait([profileRead, notes]);
  }

  Future<void> _readProfile(int generation, String key) async {
    try {
      final details = await _profile.fetchProfile();
      if (generation != _generation || key != dayKey.value) return;
      profile.value = details;
    } catch (error) {
      AppLogger.instance.log(
        'VO2 max profile failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }

  Future<void> _readNotes(int generation, String key) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (generation != _generation || key != dayKey.value) return;
      dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'VO2 max notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }
}
