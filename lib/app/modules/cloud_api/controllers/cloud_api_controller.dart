import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_endpoint_policy.dart';
import 'package:heliolytics/app/data/models/api_key.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';

/// The Cloud API frames OpenPencil draws, in priority order.
enum CloudApiPageState {
  /// The stored origin and key are being read.
  loading,

  /// That read failed.
  loadFailed,

  /// A test probe is running.
  testing,

  /// A save is running.
  saving,

  /// Save or Test rejected the typed URL.
  urlInvalid,

  /// Save or Test rejected the typed key.
  keyInvalid,

  /// The values were saved.
  saved,

  /// The last probe answered.
  testConnected,

  /// The last probe got no answer.
  testFailed,

  /// The form with no attempt yet.
  filled,
}

/// Which of the two typed values `ApiConfig.parse` rejected.
enum CloudApiParseIssue { url, key }

/// The last probe's outcome.
enum CloudApiTestStatus { notTested, testing, connected, failed }

/// The last save's outcome.
enum CloudApiSaveStatus { idle, saving, saved, failed }

/// You & settings › Cloud API: the stored origin and phone key, a test probe
/// that uses the typed values only, and a save that keeps them.
class CloudApiController extends GetxController {
  CloudApiController({
    required ApiConfigStorage storage,
    required ApiService api,
    required HealthDataRefreshCoordinator refresh,
  }) : _storage = storage,
       _api = api,
       _refresh = refresh;

  final ApiConfigStorage _storage;
  final ApiService _api;
  final HealthDataRefreshCoordinator _refresh;

  final Rx<LoadStatus> loadStatus = LoadStatus.loading.obs;
  final RxString url = ''.obs;
  final RxString apiKey = ''.obs;
  final Rxn<CloudApiParseIssue> parseIssue = Rxn<CloudApiParseIssue>();
  final Rx<CloudApiTestStatus> testStatus = CloudApiTestStatus.notTested.obs;
  final Rxn<Duration> probeTime = Rxn<Duration>();
  final Rx<CloudApiSaveStatus> saveStatus = CloudApiSaveStatus.idle.obs;

  /// Bumped by every edit, so an answer for older values is dropped.
  int _probeRun = 0;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the stored origin and key into the editable fields.
  Future<void> load() async {
    loadStatus.value = LoadStatus.loading;
    parseIssue.value = null;
    try {
      url.value = await _storage.read(apiBaseUrlStorageKey) ?? '';
      apiKey.value = await _storage.read(apiKeyStorageKey) ?? '';
      loadStatus.value = LoadStatus.ready;
    } catch (error) {
      AppLogger.instance.log(
        'Cloud API settings failed',
        tag: 'cloud-api',
        error: error,
      );
      loadStatus.value = LoadStatus.failed;
    }
  }

  /// The frame this screen shows. First match wins.
  CloudApiPageState get state {
    if (loadStatus.value == LoadStatus.loading) {
      return CloudApiPageState.loading;
    }
    if (loadStatus.value != LoadStatus.ready) {
      return CloudApiPageState.loadFailed;
    }
    if (testStatus.value == CloudApiTestStatus.testing) {
      return CloudApiPageState.testing;
    }
    if (saveStatus.value == CloudApiSaveStatus.saving) {
      return CloudApiPageState.saving;
    }
    switch (parseIssue.value) {
      case CloudApiParseIssue.url:
        return CloudApiPageState.urlInvalid;
      case CloudApiParseIssue.key:
        return CloudApiPageState.keyInvalid;
      case null:
        break;
    }
    if (saveStatus.value == CloudApiSaveStatus.saved) {
      return CloudApiPageState.saved;
    }
    switch (testStatus.value) {
      case CloudApiTestStatus.connected:
        return CloudApiPageState.testConnected;
      case CloudApiTestStatus.failed:
        return CloudApiPageState.testFailed;
      case CloudApiTestStatus.notTested:
      case CloudApiTestStatus.testing:
        return CloudApiPageState.filled;
    }
  }

  /// The probe's round-trip time, or null before a probe answered.
  int? get latencyMs => probeTime.value?.inMilliseconds;

  void setUrl(String value) {
    url.value = value;
    if (parseIssue.value == CloudApiParseIssue.url) parseIssue.value = null;
    _resetTest();
    _endToastMoment();
  }

  void setApiKey(String value) {
    apiKey.value = value;
    if (parseIssue.value == CloudApiParseIssue.key) parseIssue.value = null;
    _resetTest();
    _endToastMoment();
  }

  /// Probes the typed values without saving them. The last answer stays until
  /// the next probe, so the form keeps showing it through saving and saved.
  Future<void> test() async {
    if (testStatus.value == CloudApiTestStatus.testing) return;
    final config = _parsed();
    if (config == null) return;
    final run = ++_probeRun;
    testStatus.value = CloudApiTestStatus.testing;
    probeTime.value = null;
    _endToastMoment();
    try {
      final elapsed = await _api.probe(config);
      if (run != _probeRun) return;
      probeTime.value = elapsed;
      testStatus.value = CloudApiTestStatus.connected;
    } catch (error) {
      if (run != _probeRun) return;
      AppLogger.instance.log(
        'Cloud API test failed',
        tag: 'cloud-api',
        error: error,
      );
      testStatus.value = CloudApiTestStatus.failed;
    }
  }

  /// Saves the typed values. Unchanged values write nothing and drop no
  /// caches; changed values go through the coordinator like the old screen.
  Future<void> save() async {
    if (saveStatus.value == CloudApiSaveStatus.saving) return;
    final config = _parsed();
    if (config == null) return;
    saveStatus.value = CloudApiSaveStatus.saving;
    try {
      final storedUrl = await _storage.read(apiBaseUrlStorageKey);
      final storedKey = await _storage.read(apiKeyStorageKey);
      if (config.baseUrl != storedUrl?.trim() ||
          config.apiKey != storedKey?.trim()) {
        await _refresh.replaceApiConfiguration(
          save: () => _storage.save(config),
        );
      }
      saveStatus.value = CloudApiSaveStatus.saved;
    } catch (error) {
      AppLogger.instance.log(
        'Cloud API save failed',
        tag: 'cloud-api',
        error: error,
      );
      saveStatus.value = CloudApiSaveStatus.failed;
    }
  }

  /// Parses with the one validator and records which field it rejected. The
  /// URL is checked first, so both bad values report the URL.
  ApiConfig? _parsed() {
    parseIssue.value = null;
    try {
      return ApiConfig.parse(url.value, apiKey.value);
    } on ApiEndpointException {
      parseIssue.value = CloudApiParseIssue.url;
      return null;
    } on ApiKeyFormatException {
      parseIssue.value = CloudApiParseIssue.key;
      return null;
    }
  }

  /// A shown test result belongs to the values on screen, so a change clears
  /// it. Saving or saved values never change, so Connected survives those.
  void _resetTest() {
    _probeRun++;
    testStatus.value = CloudApiTestStatus.notTested;
    probeTime.value = null;
  }

  void _endToastMoment() {
    if (saveStatus.value == CloudApiSaveStatus.saved ||
        saveStatus.value == CloudApiSaveStatus.failed) {
      saveStatus.value = CloudApiSaveStatus.idle;
    }
  }
}
