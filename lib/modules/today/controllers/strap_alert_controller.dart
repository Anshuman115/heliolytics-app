import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/nudges.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/nudges_service.dart';

/// The Strap alert states OpenPencil draws (`today/strap-alert`).
enum StrapAlertState {
  /// The alerts sheet is open over the row.
  allAlertsSheet,
  highHeartRate,
  lowBloodOxygen,
  highStress,
  irregularRhythm,

  /// The day has no strap alert.
  noneToday,
}

/// Today › Strap alert: the day's strap alerts, the newest drawn and the rest
/// behind the sheet.
///
/// The state priority is: the open sheet, then the newest alert's kind, then
/// none today. OpenPencil draws no loading or failure frame for the row, so those
/// live on [status] and the Today page draws its own.
class StrapAlertController extends GetxController {
  StrapAlertController({
    required NudgesService nudges,
    required RxString selectedDay,
    required Rxn<DayNotes> notes,
    RxInt? reloads,
  }) : _nudges = nudges,
       _selectedDay = selectedDay,
       _notes = notes,
       _reloads = reloads;

  /// The hand note slot the row carries; all its states share it.
  static const String noteSlot = 'today.strap-alert';

  final NudgesService _nudges;
  final Rxn<DayNotes> _notes;
  final RxString _selectedDay;
  final RxInt? _reloads;
  Worker? _dayChanged;
  Worker? _reloaded;
  int _generation = 0;

  /// The day the row draws.
  String get dayKey => _selectedDay.value;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// True when the nudges route answered this day; false when the server does
  /// not serve it yet, so the row stays hidden.
  final RxBool served = true.obs;

  /// The day's strap alerts, newest first as the server sends them.
  final RxList<Nudge> alerts = <Nudge>[].obs;

  final RxBool sheetOpen = false.obs;

  /// The alert the row draws.
  Nudge? get alert => alerts.isEmpty ? null : alerts.first;

  /// How many alerts the day has; the sheet's title counts them.
  int get alertCount => alerts.length;

  /// The alerts beyond the one drawn, for the "+N" chip.
  int get moreCount => alerts.length > 1 ? alerts.length - 1 : 0;

  bool get hasAlerts => alerts.isNotEmpty;

  int? get value => alert?.value;
  String? get unit => alert?.unit;
  bool? get atRest => alert?.atRest;
  DateTime? get at => alert?.at;

  /// The server's hand note for the row, or null when it has none.
  String? get note {
    final notes = _notes.value;
    return notes?.dayKey == dayKey ? notes?.text(noteSlot) : null;
  }

  /// The state OpenPencil names: the open sheet, the newest alert's kind, none today.
  StrapAlertState get state {
    if (sheetOpen.value && hasAlerts) return StrapAlertState.allAlertsSheet;
    final first = alert;
    if (first == null) return StrapAlertState.noneToday;
    return stateForKind(first.type)!;
  }

  /// The OpenPencil state a wire kind draws; null for a kind the row does not draw.
  static StrapAlertState? stateForKind(String kind) {
    switch (kind) {
      case 'highHeartRate':
        return StrapAlertState.highHeartRate;
      case 'spo2Dip':
        return StrapAlertState.lowBloodOxygen;
      case 'highStress':
        return StrapAlertState.highStress;
      case 'irregularRhythm':
        return StrapAlertState.irregularRhythm;
    }
    return null;
  }

  @override
  void onInit() {
    super.onInit();
    _dayChanged = ever<String>(_selectedDay, (_) {
      alerts.clear();
      sheetOpen.value = false;
      status.value = LoadStatus.loading;
      unawaited(load());
    });
    final reloads = _reloads;
    if (reloads != null) {
      // Today read again (a sync, a pull, a resume). A day change already
      // reads above and is still loading here.
      _reloaded = ever<int>(reloads, (_) {
        if (status.value != LoadStatus.loading) unawaited(load());
      });
    }
    unawaited(load());
  }

  @override
  void onClose() {
    _dayChanged?.dispose();
    _reloaded?.dispose();
    super.onClose();
  }

  /// Today already reads the hand note. Only fetch the alerts here. A read of
  /// a day already drawn keeps the row on screen.
  Future<void> load() async {
    final generation = ++_generation;
    final drawn = status.value == LoadStatus.ready;
    if (!drawn) status.value = LoadStatus.loading;
    try {
      final reply = await _nudges.fetchHealthDay(dayKey, allowFixture: false);
      if (generation != _generation) return;
      served.value = true;
      alerts.assignAll(reply.items.where(_isStrapAlert));
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      if (generation != _generation) return;
      if (error.isUnservedRoute) {
        served.value = false;
        alerts.clear();
        status.value = LoadStatus.ready;
      } else {
        if (!drawn) status.value = LoadStatus.failed;
        AppLogger.instance.log(
          'Today strap alert failed',
          tag: 'today',
          error: error,
        );
      }
    } catch (error) {
      if (generation != _generation) return;
      if (!drawn) status.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Today strap alert failed',
        tag: 'today',
        error: error,
      );
    }
  }

  Future<void> retry() => load();

  void openSheet() {
    if (hasAlerts) sheetOpen.value = true;
  }

  void closeSheet() => sheetOpen.value = false;

  /// The health filter also carries nudges the row does not draw (body check,
  /// resting heart rate); those stay in the nudges inbox.
  static bool _isStrapAlert(Nudge nudge) => stateForKind(nudge.type) != null;
}
