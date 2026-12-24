import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/day_key.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/day_notes.dart';
import 'package:heliolytics/data/models/sleep_plan.dart';
import 'package:heliolytics/data/models/vibration_pattern.dart';
import 'package:heliolytics/data/models/wind_down_pattern.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/health/notes_service.dart';
import 'package:heliolytics/data/services/health/sleep_service.dart';
import 'package:heliolytics/data/services/notifications/notification_permission.dart';
import 'package:heliolytics/data/services/notifications/wind_down_delivery_service.dart';
import 'package:heliolytics/data/services/strap/band_session_service.dart';
import 'package:heliolytics/data/services/strap/link/band_session_state.dart';
import 'package:heliolytics/data/services/strap/vibration/vibration_pattern_service.dart';
import 'package:heliolytics/data/services/storage/wind_down_reminder_storage.dart';

/// The wind down reminder states OpenPencil draws, in priority order.
enum WindDownPageState {
  /// A buzzer setting just landed.
  saved,

  /// The pattern sheet is open over the page.
  patternChosen,

  /// The reminder is off.
  off,

  /// The reminder is on, but the phone cannot show its notification.
  notificationsBlocked,

  /// The reminder is on, but the strap is not connected.
  strapDisconnected,

  /// The reminder is on and both buzzes can fire.
  on,
}

/// Sleep › Wind down reminder: the switch, the lead before lights out, the
/// phone and strap buzz and the strap pattern.
///
/// The page state priority is: saved (the transient report of the pattern
/// save), the pattern sheet, off, notifications blocked, strap disconnected,
/// on. Blocked and disconnected only apply while the reminder is on, because
/// the off frame draws no banner.
class WindDownReminderController extends GetxController {
  WindDownReminderController({
    required SleepService sleep,
    required NotesService notes,
    required WindDownReminderStorage settings,
    required NotificationPermission notifications,
    required BandSessionService band,
    required VibrationPatternService patterns,
    required WindDownDeliveryService delivery,
    String Function()? today,
  }) : _sleep = sleep,
       _notes = notes,
       _settings = settings,
       _notifications = notifications,
       _band = band,
       _patterns = patterns,
       _delivery = delivery,
       _today = today ?? todayDayKey;

  /// The row's hand note slot.
  static const String noteSlot = 'sleep.wind-down-reminder';

  /// The leads the screen draws, in minutes before lights out.
  static const List<int> _leadOptionsMin = [15, 30, 45, 60];

  final SleepService _sleep;
  final NotesService _notes;
  final WindDownReminderStorage _settings;
  final NotificationPermission _notifications;
  final BandSessionService _band;
  final VibrationPatternService _patterns;
  final WindDownDeliveryService _delivery;
  final String Function() _today;

  /// Counts lead taps so an older save's reply cannot replace a newer one.
  int _leadWrite = 0;

  /// A lead save is running.
  final RxBool leadSaving = false.obs;

  /// The lead whose save failed, or null.
  final RxnInt failedLeadMin = RxnInt();

  /// The strap test buzz is running, or its last run failed.
  final RxBool testing = false.obs;
  final RxBool testFailed = false.obs;

  /// The plan the reminder counts back from.
  final Rxn<SleepPlan> plan = Rxn<SleepPlan>();

  /// The plan read's own state; the page draws no frame for it.
  final Rx<LoadStatus> planStatus = LoadStatus.loading.obs;

  final Rxn<DayNotes> dayNotes = Rxn<DayNotes>();

  /// The phone's notification switch, true until the read says otherwise.
  final RxBool notificationsGranted = true.obs;

  final RxBool patternSheetOpen = false.obs;
  final Rx<WindDownPattern> draftPattern =
      WindDownReminderStorage.defaultPattern.obs;

  /// True after the pattern save landed, until the next change.
  final RxBool saved = false.obs;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the plan, the note and the notification switch.
  ///
  /// The plan read only fills the times; a failure leaves them blank and logs.
  Future<void> load() async {
    planStatus.value = LoadStatus.loading;
    final notesFuture = _readNotes();
    final permissionFuture = _readPermission();
    try {
      plan.value = await _sleep.fetchPlan();
      planStatus.value = LoadStatus.ready;
    } on ApiException {
      planStatus.value = LoadStatus.failed;
    } catch (error) {
      AppLogger.instance.log(
        'Wind down plan failed',
        tag: 'wind_down',
        error: error,
      );
      planStatus.value = LoadStatus.failed;
    }
    await Future.wait([notesFuture, permissionFuture]);
    // A strap alarm that could not be written earlier is tried again here.
    unawaited(_delivery.sync());
  }

  /// The page state OpenPencil names.
  WindDownPageState get pageState {
    if (saved.value) return WindDownPageState.saved;
    if (patternSheetOpen.value) return WindDownPageState.patternChosen;
    if (!enabled.value) return WindDownPageState.off;
    if (!notificationsGranted.value) {
      return WindDownPageState.notificationsBlocked;
    }
    if (!strapConnected) return WindDownPageState.strapDisconnected;
    return WindDownPageState.on;
  }

  RxBool get enabled => _settings.enabled;

  /// The reminder's lead before lights out, in minutes, from the sleep plan.
  int get leadMin =>
      plan.value?.effectiveWindDownLeadMin ?? SleepPlan.defaultWindDownLeadMin;

  /// The leads the segmented control draws.
  List<int> get leadOptionsMin => _leadOptionsMin;

  RxBool get phoneBuzz => _settings.phoneBuzz;

  RxBool get strapBuzz => _settings.strapBuzz;

  /// The pattern the collapsed row draws.
  Rx<WindDownPattern> get pattern => _settings.pattern;

  /// The phone buzz that can actually fire: on and allowed.
  bool get phoneBuzzOn => phoneBuzz.value && notificationsGranted.value;

  /// The strap buzz that can actually fire: on and connected.
  bool get strapBuzzOn => strapBuzz.value && strapConnected;

  bool get strapConnected => _band.snapshot.value.isConnected;

  /// The plan's lights out time.
  String? get lightsOut => plan.value?.bedtime;

  /// The wake time tonight's sleep ends on, by tomorrow's day type, the same
  /// rule the Sleep plan page uses.
  String? get tonightWake => plan.value?.nextWake(_today());

  /// True when the stored mask leaves tonight off, so the plan has no lights
  /// out time and no reminder for it.
  bool get tonightOff => plan.value?.nextNightOff(_today()) ?? false;

  /// The clock time the reminder fires: lights out minus the lead.
  int? get buzzAtMin {
    return plan.value?.windDownMin;
  }

  String? get buzzAt {
    final minutes = buzzAtMin;
    if (minutes == null) return null;
    final hour = (minutes ~/ 60).toString().padLeft(2, '0');
    final minute = (minutes % 60).toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  /// The server's hand note for the reminder row, or null.
  String? get note => dayNotes.value?.text(noteSlot);

  Future<void> setEnabled(bool value) async {
    _clearSaved();
    await _settings.setEnabled(value);
  }

  /// A lead is saved on the plan, so it needs wake times and nights.
  bool get canSetLead {
    final current = plan.value;
    return current?.wakeWeekday != null &&
        current?.wakeWeekend != null &&
        current?.daysMask != null;
  }

  /// Stores the lead on the server sleep plan and reports the plan change.
  Future<void> setLeadMin(int minutes) async {
    _clearSaved();
    final write = ++_leadWrite;
    final current = plan.value;
    final wakeWeekday = current?.wakeWeekday;
    final wakeWeekend = current?.wakeWeekend;
    final daysMask = current?.daysMask;
    if (current == null ||
        wakeWeekday == null ||
        wakeWeekend == null ||
        daysMask == null) {
      return;
    }
    failedLeadMin.value = null;
    leadSaving.value = true;
    try {
      final saved = await _sleep.savePlan(
        SleepPlanUpdate(
          wakeWeekday: wakeWeekday,
          wakeWeekend: wakeWeekend,
          daysMask: daysMask,
          windDownLeadMin: minutes,
        ),
      );
      // A later tap owns the plan: this older reply must not replace it.
      if (write != _leadWrite) return;
      plan.value = saved;
      _sleep.markChanged(_today());
    } catch (error) {
      AppLogger.instance.log(
        'Wind down lead save failed',
        tag: 'wind_down',
        error: error,
      );
      if (write == _leadWrite) failedLeadMin.value = minutes;
    } finally {
      if (write == _leadWrite) leadSaving.value = false;
    }
  }

  Future<void> setPhoneBuzz(bool value) async {
    _clearSaved();
    await _settings.setPhoneBuzz(value);
  }

  Future<void> setStrapBuzz(bool value) async {
    _clearSaved();
    await _settings.setStrapBuzz(value);
  }

  /// Opens the pattern sheet on the stored pattern.
  void openPatternSheet() {
    draftPattern.value = pattern.value;
    testFailed.value = false;
    patternSheetOpen.value = true;
    _clearSaved();
  }

  void closePatternSheet() => patternSheetOpen.value = false;

  void selectPattern(WindDownPattern value) {
    draftPattern.value = value;
    testFailed.value = false;
    _clearSaved();
  }

  /// Stores the sheet's pattern and reports the save.
  Future<void> savePattern() async {
    await _settings.setPattern(draftPattern.value);
    patternSheetOpen.value = false;
    saved.value = true;
  }

  /// The chosen pattern's steps, with the trailing off the strap needs.
  List<int> get buzzSteps => [...draftPattern.value.barMs, 0];

  /// The test buzz plays only while the strap has a link.
  bool get canTestBuzz => strapConnected;

  /// Plays the chosen pattern once on the strap.
  Future<void> testBuzz() async {
    if (!strapConnected || testing.value) return;
    final buzz = VibrationPattern.forBuzz(draftPattern.value.barMs);
    if (buzz == null) return;
    testing.value = true;
    testFailed.value = false;
    try {
      await _band.withLink(
        BandSessionOp.motorProof,
        (link) =>
            _patterns.buzz(link, slot: VibrationSlot.appAlerts, pattern: buzz),
      );
      await Future<void>.delayed(buzz.playTime);
    } catch (error) {
      AppLogger.instance.log(
        'Wind down test buzz failed',
        tag: 'wind_down',
        error: error,
      );
      testFailed.value = true;
    } finally {
      testing.value = false;
    }
  }

  /// Reads the notification switch again, as after a visit to the phone's
  /// settings.
  Future<void> refreshPermission() async {
    final granted = await _readPermissionGranted();
    if (granted == notificationsGranted.value) return;
    notificationsGranted.value = granted;
    unawaited(_delivery.sync());
  }

  /// Asks the phone for notification permission and reads the answer again.
  Future<void> requestNotifications() async {
    try {
      await _notifications.request();
    } catch (error) {
      AppLogger.instance.log(
        'Notification permission request failed',
        tag: 'wind_down',
        error: error,
      );
    }
    notificationsGranted.value = await _readPermissionGranted();
    // A phone reminder the denied permission held back is set now.
    unawaited(_delivery.sync());
  }

  void _clearSaved() {
    saved.value = false;
  }

  Future<void> _readPermission() async {
    notificationsGranted.value = await _readPermissionGranted();
  }

  Future<bool> _readPermissionGranted() async {
    try {
      return await _notifications.isGranted();
    } catch (error) {
      AppLogger.instance.log(
        'Notification permission read failed',
        tag: 'wind_down',
        error: error,
      );
      return false;
    }
  }

  Future<void> _readNotes() async {
    try {
      dayNotes.value = await _notes.fetchDay(_today());
    } catch (error) {
      AppLogger.instance.log(
        'Wind down notes failed',
        tag: 'wind_down',
        error: error,
      );
    }
  }
}
