import 'package:heliolytics/app/data/models/morning_summary.dart';
import 'package:heliolytics/app/data/models/sleep_day.dart';
import 'package:heliolytics/app/data/models/sleep_plan.dart';
import 'package:heliolytics/app/data/models/strap_wake_alarm.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// Sleep days from `GET /api/sleep`, the sleep plan from
/// `GET /api/sleep-plan`, which the wake time sheet writes back, and one
/// night's summary from `GET /api/morning-summary`.
///
/// The plan and morning summary routes are not registered on the server yet,
/// so a 404 without an error body returns the bundled fixture for that route.
class SleepService extends ApiService {
  SleepService(super.config, {super.dio, super.policy, super.signer});

  static const String planPath = '/api/sleep-plan';
  static const String planFixture = 'sleep-plan';

  static const String morningSummaryPath = '/api/morning-summary';
  static const String morningSummaryFixture = 'morning-summary';

  /// The strap alarm switch, a capability the app does not have yet.
  static const String wakeAlarmCapability = 'strap-wake-alarm';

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

  /// The plan the Evening row counts down to.
  Future<SleepPlan> fetchPlan() async {
    final data = await getJsonObjectOrFixture(planPath, fixture: planFixture);
    return parseModel(planPath, () => SleepPlan.fromJson(data));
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
}
