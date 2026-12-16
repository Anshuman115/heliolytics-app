import 'dart:async';

import 'package:get/get.dart';
import 'package:intl/intl.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/core/ist_time.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/day_notes.dart';
import 'package:heliolytics/app/data/models/energy.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/health/energy_service.dart';
import 'package:heliolytics/app/data/services/health/notes_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';

/// The Energy page states OpenPencil draws (`health-metrics/energy`).
enum EnergyPageState {
  loading,
  failed,
  offline,
  firstNight,
  breakdown,
  low,
  dayCurve,
}

/// The two words of the battery chip beside the number.
enum EnergyChip { good, runningLow }

/// The three parts of the day's drain, in the order the sheet lists them.
enum EnergyDrainPart { movement, stress, awake }

/// Health metrics › Energy: the day's battery, its curve, and the split of
/// what filled and emptied it.
///
/// Getters only; the view formats them and holds the copy.
class EnergyController extends GetxController {
  EnergyController({
    required String dayKey,
    required EnergyService energy,
    required SleepService sleep,
    required NotesService notes,
    required ConnectivityState connectivity,
  }) : dayKey = dayKey.obs,
       _energy = energy,
       _sleep = sleep,
       _notes = notes,
       _connectivity = connectivity;

  /// The hand note slot for this row.
  static const String noteSlot = 'health-metrics.energy';

  /// The highest battery value in the chip's "running low" band, read off the
  /// note rules' low line.
  static const int lowBandTop = 25;

  static final DateFormat _dayFormat = DateFormat('EEE d MMM');
  static final DateFormat _clock = DateFormat('HH:mm');

  final EnergyService _energy;
  final SleepService _sleep;
  final NotesService _notes;
  final ConnectivityState _connectivity;

  /// The day this page shows; [setDay] moves it.
  final RxString dayKey;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<EnergyDay> energy = Rxn<EnergyDay>();
  final Rxn<SleepSession> sleep = Rxn<SleepSession>();
  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();
  final RxBool breakdownOpen = false.obs;

  /// The server's hand note for the loaded screen, or null when it has none.
  String? get note => dayNotes.value?.text(noteSlot);

  /// The page state OpenPencil names, in a fixed priority order: the request first,
  /// then the saved copy, then the served data's own states (first night, an
  /// open breakdown, a low battery), then the day curve.
  EnergyPageState get pageState {
    switch (status.value) {
      case LoadStatus.loading:
        return EnergyPageState.loading;
      case LoadStatus.failed:
      case LoadStatus.notConfigured:
        return EnergyPageState.failed;
      case LoadStatus.ready:
        break;
    }
    final data = energy.value;
    if (data == null) return EnergyPageState.failed;
    if (_connectivity.offline.value) return EnergyPageState.offline;
    if (data.firstNight) return EnergyPageState.firstNight;
    if (breakdownOpen.value) return EnergyPageState.breakdown;
    final value = data.now;
    if (value != null && value <= lowBandTop) return EnergyPageState.low;
    return EnergyPageState.dayCurve;
  }

  /// True for the three states that draw the number, the curve and the dots.
  bool get showsBody {
    final state = pageState;
    return state == EnergyPageState.dayCurve ||
        state == EnergyPageState.low ||
        state == EnergyPageState.breakdown;
  }

  EnergyChip? get chip {
    final value = now;
    if (value == null) return null;
    return value <= lowBandTop ? EnergyChip.runningLow : EnergyChip.good;
  }

  int? get now => energy.value?.now;

  int? get recharged => energy.value?.recharged;

  int? get drained => energy.value?.drained;

  /// The value the day woke with.
  int? get waking => energy.value?.wakingToday;

  List<EnergyPoint> get series => energy.value?.series ?? const [];

  bool get hasCurve => series.length > 1;

  List<EnergyWakingDay> get waking30 => energy.value?.waking30 ?? const [];

  int? get sleepRecharge => energy.value?.rechargeSplit?.sleep;

  int? get calmRestRecharge => energy.value?.rechargeSplit?.calmRest;

  int? drainPart(EnergyDrainPart part) {
    final split = energy.value?.drainSplit;
    return switch (part) {
      EnergyDrainPart.movement => split?.movement,
      EnergyDrainPart.stress => split?.stress,
      EnergyDrainPart.awake => split?.awake,
    };
  }

  int get drainTotal => EnergyDrainPart.values.fold(
    0,
    (sum, part) => sum + (drainPart(part) ?? 0),
  );

  /// The share of the drain bar each part fills, in [EnergyDrainPart] order.
  List<double> get drainFractions {
    final total = drainTotal;
    if (total == 0) return const [0, 0, 0];
    return [
      for (final part in EnergyDrainPart.values) (drainPart(part) ?? 0) / total,
    ];
  }

  /// The part that spent most of the energy, or null on a flat split.
  EnergyDrainPart? get drainDominant {
    EnergyDrainPart? best;
    var bestValue = 0;
    var tied = false;
    for (final part in EnergyDrainPart.values) {
      final value = drainPart(part) ?? 0;
      if (value > bestValue) {
        best = part;
        bestValue = value;
        tied = false;
      } else if (value == bestValue && value > 0) {
        tied = true;
      }
    }
    return tied ? null : best;
  }

  /// The local time of the last curve point, or null with no curve.
  DateTime? get curveEndsAt => series.isEmpty ? null : series.last.ts;

  /// `18:20`, the last curve point's IST time.
  String? get curveEndsAtClock {
    final instant = curveEndsAt;
    return instant == null ? null : _clock.format(istWallClock(instant));
  }

  /// `09:40`, the saved copy's IST time while offline.
  String? get savedCopyClock {
    final saved = _connectivity.savedCopyAt.value;
    return saved == null ? null : _clock.format(istWallClock(saved));
  }

  /// `MON 30 NOV`, the selected day as OpenPencil writes it.
  String get dayLabel {
    try {
      return _dayFormat.format(dayKeyToDate(dayKey.value)).toUpperCase();
    } on FormatException {
      return dayKey.value.toUpperCase();
    }
  }

  /// The asleep band of the curve, in minutes of the IST day, or null when
  /// the night is unknown.
  ({int from, int to})? get asleepBand {
    final session = sleep.value;
    if (session == null) return null;
    final dayStart = dayKeyToDate(
      dayKey.value,
    ).subtract(const Duration(seconds: istOffsetSec));
    final dayEnd = dayStart.add(const Duration(days: 1));
    final from = session.startedAt.isBefore(dayStart)
        ? 0
        : session.startedAt.difference(dayStart).inMinutes;
    final to = session.endedAt.isAfter(dayEnd)
        ? 24 * 60
        : session.endedAt.difference(dayStart).inMinutes;
    if (to <= from) return null;
    return (from: from, to: to);
  }

  @override
  void onInit() {
    super.onInit();
    if (dayKey.value.isEmpty) dayKey.value = todayDayKey();
    unawaited(load());
  }

  /// Moves the page to [day] and reads it again.
  Future<void> setDay(String day) async {
    if (day == dayKey.value) return;
    dayKey.value = day;
    breakdownOpen.value = false;
    await load();
  }

  Future<void> previousDay() => setDay(shiftDayKey(dayKey.value, -1));

  Future<void> nextDay() => setDay(shiftDayKey(dayKey.value, 1));

  /// Reads the day's energy, the night's sleep session and the hand note in
  /// parallel. A sleep or note failure leaves that part null.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final key = dayKey.value;
    final notes = _readNotes(key);
    final sleepRead = _readSleep(key);
    try {
      final day = await _energy.fetchDay(key);
      if (key != dayKey.value) return;
      energy.value = day;
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (key != dayKey.value) return;
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
    } catch (_) {
      if (key != dayKey.value) return;
      status.value = LoadStatus.failed;
    }
    if (key != dayKey.value) return;
    final session = await sleepRead;
    if (key != dayKey.value) return;
    sleep.value = session;
    await notes;
  }

  void openBreakdown() => breakdownOpen.value = true;

  void closeBreakdown() => breakdownOpen.value = false;

  void retry() => unawaited(load());

  Future<void> _readNotes(String key) async {
    try {
      final notes = await _notes.fetchDay(key);
      if (key == dayKey.value) dayNotes.value = notes;
    } catch (error) {
      AppLogger.instance.log(
        'Energy notes failed',
        tag: 'health-metrics',
        error: error,
      );
    }
  }

  Future<SleepSession?> _readSleep(String key) async {
    try {
      return (await _sleep.fetchDay(key))?.main;
    } catch (error) {
      AppLogger.instance.log(
        'Energy sleep failed',
        tag: 'health-metrics',
        error: error,
      );
      return null;
    }
  }
}
