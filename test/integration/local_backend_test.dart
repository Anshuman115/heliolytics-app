// Local-only integration suite. It needs a docker backend seeded by
// tool/integration.sh and is skipped by the default run (dart_test.yaml), so
// CI never runs it.
//
//   tool/integration.sh
//
// The defines name the seeded origin and the dump window the seed covered.
@Tags(['local-backend'])
library;

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:heliolytics/app/core/day_key.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/app/data/services/health/activities_service.dart';
import 'package:heliolytics/app/data/services/health/daily_metrics_service.dart';
import 'package:heliolytics/app/data/services/health/sleep_service.dart';
import 'package:heliolytics/app/data/services/storage/auth_key_store.dart';

const _url = String.fromEnvironment('HELIOLYTICS_TEST_API_URL');
const _apiKey = String.fromEnvironment('HELIOLYTICS_TEST_API_KEY');
const _seedFrom = String.fromEnvironment('HELIOLYTICS_TEST_SEED_FROM');
const _seedTo = String.fromEnvironment('HELIOLYTICS_TEST_SEED_TO');

void main() {
  final prerequisites = _prerequisiteError();
  if (prerequisites != null) {
    test('local backend prerequisites', () => fail(prerequisites));
    return;
  }

  const policy = ApiEndpointPolicy.development;
  final config = ApiConfigStorage(
    _MemoryStore({'api_base_url': _url, 'api_key': _apiKey}),
  );
  final dio = Dio(BaseOptions(validateStatus: (_) => true));
  final dailyMetrics = DailyMetricsService(config, dio: dio, policy: policy);
  final sleep = SleepService(config, dio: dio, policy: policy);
  final activities = ActivitiesService(config, dio: dio, policy: policy);
  final windowDays = _daysBetween(_seedFrom, _seedTo);

  test('daily metrics come back for the seeded days', () async {
    final days = await dailyMetrics.fetchRange(from: _seedFrom, to: _seedTo);

    expect(days, isNotEmpty, reason: 'No daily metrics were served.');
    expect(
      days.map((day) => day.dayKey),
      everyElement(isIn(windowDays)),
      reason: 'A daily metric fell outside the seeded window.',
    );
    expect(
      days.any(
        (day) =>
            day.steps != null ||
            day.avgHr != null ||
            day.sleepMins != null ||
            day.paiScore != null,
      ),
      isTrue,
      reason: 'Daily rows exist but carry no measured value.',
    );
  });

  test('sleep comes back for a seeded day', () async {
    final nights = await Future.wait(windowDays.map(sleep.fetchDay));
    final present = nights.nonNulls.toList();

    expect(present, isNotEmpty, reason: 'No sleep day was served.');
    expect(
      present.map((day) => day.dayKey),
      everyElement(isIn(windowDays)),
      reason: 'A sleep day fell outside the seeded window.',
    );
    final session = present.first.main;
    expect(session, isNotNull, reason: 'The served night has no main sleep.');
    expect(session!.totalMins, greaterThan(0));
    expect(session.stages, isNotEmpty);
  });

  test('activities come back for the seeded days', () async {
    final list = await activities.fetchRange(_seedFrom, _seedTo);

    expect(list, isNotEmpty, reason: 'No activity was served.');
    expect(
      list.map((activity) => activity.dayKey),
      everyElement(isIn(windowDays)),
      reason: 'An activity fell outside the seeded window.',
    );
    expect(list.any((activity) => activity.durationSec > 0), isTrue);
  });
}

String? _prerequisiteError() {
  if (_url.isEmpty) return 'HELIOLYTICS_TEST_API_URL is required.';
  if (_seedFrom.isEmpty || _seedTo.isEmpty) {
    return 'HELIOLYTICS_TEST_SEED_FROM/TO are required.';
  }
  final uri = Uri.tryParse(_url);
  if (uri == null || uri.host.isEmpty) {
    return 'HELIOLYTICS_TEST_API_URL is not a valid URL.';
  }
  const loopback = {'127.0.0.1', 'localhost', '::1'};
  if (!loopback.contains(uri.host)) {
    return 'The local backend suite runs only against a loopback API URL.';
  }
  if (_apiKey.isEmpty) return 'HELIOLYTICS_TEST_API_KEY is required.';
  return null;
}

/// Inclusive day keys from [from] to [to].
List<String> _daysBetween(String from, String to) {
  final out = <String>[];
  var key = from;
  while (key.compareTo(to) <= 0) {
    out.add(key);
    key = shiftDayKey(key, 1);
  }
  return out;
}

class _MemoryStore implements AuthKeyStore {
  _MemoryStore(this.values);

  final Map<String, String> values;

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}
