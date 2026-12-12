import 'dart:async';

import 'package:dio/dio.dart';

import 'package:heliolytics/app/data/models/deleted_sleep.dart';
import 'package:heliolytics/app/data/models/morning_summary.dart';
import 'package:heliolytics/app/data/models/night_vitals.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/sleep_score.dart';
import 'package:heliolytics/app/data/models/sleep_times.dart';
import 'package:heliolytics/app/data/models/strap_wake_alarm.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_path.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Sleep days from `GET /api/sleep`, the sleep plan from
/// `GET /api/sleep-plan`, which the wake time sheet writes back, one night's
/// summary from `GET /api/morning-summary`, and the trimmed times and soft
/// deletes of the Sleep times and Deleted sleep screens.
///
/// The plan, morning summary, session, delete and deleted list routes are not
/// registered on the server yet, so a 404 without an error body returns their
/// bundled fixture. Writes never fall back to a fixture.
class SleepService extends ApiService {
  SleepService(super.config, {super.dio, super.policy, super.signer});

  static const String planPath = '/api/sleep-plan';
  static const String planFixture = 'sleep-plan';

  static const String morningSummaryPath = '/api/morning-summary';
  static const String morningSummaryFixture = 'morning-summary';

  /// The night's vitals, from `GET /api/nights/{date}/vitals`.
  static const String nightVitalsPath = '/api/nights';
  static const String nightVitalsFixture = 'night-vitals';

  /// One session's times, from `GET /api/sleep/{id}`.
  static const String sessionFixture = 'sleep-id';

  /// The soft deleted sessions, from `GET /api/sleep/deleted`.
  static const String deletedPath = '/api/sleep/deleted';
  static const String deletedFixture = 'sleep-deleted';

  /// The factors behind one night's score, from
  /// `GET /api/sleep/{date}/score`.
  static const String scoreFixture = 'sleep-score';

  /// The strap alarm switch, a capability the app does not have yet.
  static const String wakeAlarmCapability = 'strap-wake-alarm';

  static String sessionPath(String id) =>
      '/api/sleep/${ApiPath.segment(id)}';
  static String scorePath(String dayKey) =>
      '/api/sleep/${ApiPath.day(dayKey)}/score';

  final StreamController<String> _changes = StreamController<String>.broadcast();

  /// The days whose sleep changed: one event per day after a save, a delete,
  /// an undo or a restore lands, so open pages can read that day again.
  Stream<String> get changes => _changes.stream;

  /// Reports a change on [dayKey] for writes that do not answer with it.
  void markChanged(String dayKey) {
    if (_changes.isClosed) return;
    _changes.add(dayKey);
  }

  @override
  void onClose() {
    unawaited(_changes.close());
    super.onClose();
  }


  Future<SleepDay?> fetchDay(String dayKey) async {
    const path = '/api/sleep';
    final data = await getJsonObject(
      path,
      query: {'from': dayKey, 'to': dayKey},
    );
    return parseModel(path, () {
      final days = requireList(data, 'days', path);
      if (days.isEmpty) return null;
      return SleepDay.fromJson(Map<String, dynamic>.from(days.first as Map));
    });
  }

  /// The night's lowest and average asleep heart rate, its HRV and the
  /// heart rate and breathing lines. The route is not served yet, so a 404
  /// without an error body returns the bundled fixture.
  Future<NightVitals> fetchNightVitals(String dayKey) async {
    final path = '$nightVitalsPath/${ApiPath.day(dayKey)}/vitals';
    final data = await getJsonObjectOrFixture(
      path,
      fixture: nightVitalsFixture,
    );
    return parseModel(path, () => NightVitals.fromJson(data));
  }

  /// The plan the Evening row counts down to.
  Future<SleepPlan> fetchPlan() async {
    final data = await getJsonObjectOrFixture(planPath, fixture: planFixture);
    return parseModel(planPath, () => SleepPlan.fromJson(data));
  }

  /// The factors that shaped one night's score, with their ratings and the
  /// bounds behind them. The route is not served yet, so its fixture stands in
  /// on a 404 without an error body.
  Future<SleepScore> fetchScore(String dayKey) async {
    final path = scorePath(dayKey);
    final data = await getJsonObjectOrFixture(path, fixture: scoreFixture);
    return parseModel(path, () => SleepScore.fromJson(data));
  }

  /// The morning summary for one night: the plan, what happened, the deltas
  /// and what the strap alarm did.
  Future<MorningSummary> fetchMorningSummary(String dayKey) async {
    final data = await getJsonObjectOrFixture(
      morningSummaryPath,
      query: {'date': dayKey},
      fixture: morningSummaryFixture,
    );
    return parseModel(morningSummaryPath, () => MorningSummary.fromJson(data));
  }

  /// The strap's wake alarm the Wake buzz row draws. The app cannot read or
  /// write strap alarms yet, so this reads the capability fixture until that
  /// source exists.
  Future<StrapWakeAlarm> fetchWakeAlarm() async {
    final data = await capabilityFixture(wakeAlarmCapability);
    return parseModel(
      wakeAlarmCapability,
      () => StrapWakeAlarm.fromJson(data),
    );
  }

  /// Stores the wake times and the nights the plan runs, and returns the plan
  /// the server stored. A validation failure throws its [ApiException] with
  /// the server code, and never falls back to the fixture.
  Future<SleepPlan> savePlan(SleepPlanUpdate update) async {
    final request = await buildJsonPut(planPath, update.toJson());
    final response = await send(request, await requireApiKey());
    final data = decodeJsonObject(planPath, response);
    return parseModel(planPath, () => SleepPlan.fromJson(data));
  }

  /// One session's times and its recomputed figures. The route is not served
  /// yet, so its fixture stands in on a 404 without an error body.
  Future<SleepTimes> fetchTimes(String id) async {
    final path = sessionPath(id);
    final data = await getJsonObjectOrFixture(path, fixture: sessionFixture);
    return parseModel(path, () => SleepTimes.fromJson(data));
  }

  /// Stores the trimmed times and returns the session the server recomputed.
  /// Invalid times throw their [ApiException] with the server code and
  /// message, and never fall back to the fixture.
  Future<SleepTimes> saveTimes(String id, SleepTimesUpdate update) async {
    final path = sessionPath(id);
    final request = await buildWrite(
      path,
      method: 'PATCH',
      body: update.toJson(),
    );
    final response = await send(request, await requireApiKey());
    final data = decodeJsonObject(path, response);
    final saved = parseModel(path, () => SleepTimes.fromJson(data));
    final key = saved.dayKey;
    if (key != null) markChanged(key);
    return saved;
  }

  /// Soft deletes one session. It leaves totals and scores, keeps its heart
  /// rate, and can be restored for seven days.
  Future<void> deleteSession(String id) async {
    final path = sessionPath(id);
    final request = await buildWrite(path, method: 'DELETE');
    _requireAccepted(path, await send(request, await requireApiKey()));
  }

  /// Puts a soft deleted session back into totals and scores.
  Future<void> restoreSession(String id) async {
    final path = '${sessionPath(id)}/restore';
    final request = await buildWrite(path, method: 'POST');
    _requireAccepted(path, await send(request, await requireApiKey()));
  }

  /// The sessions waiting to be restored. The route is not served yet, so its
  /// fixture stands in on a 404 without an error body.
  Future<DeletedSleepList> fetchDeleted() async {
    final data = await getJsonObjectOrFixture(
      deletedPath,
      fixture: deletedFixture,
    );
    return parseModel(deletedPath, () => DeletedSleepList.fromJson(data));
  }

  /// A write that answers no body succeeds on any 2xx status.
  void _requireAccepted(String path, Response<dynamic> response) {
    final status = response.statusCode;
    if (status != null && status >= 200 && status < 300) return;
    throw ApiException.forResponse(path: path, response: response);
  }
}
