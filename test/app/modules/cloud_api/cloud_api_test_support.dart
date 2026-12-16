import 'dart:async';

import 'package:get/get.dart';
import 'package:mocktail/mocktail.dart';

import 'package:heliolytics/app/data/models/api_config.dart';
import 'package:heliolytics/app/data/services/api/api_config_storage.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/health/health_data_refresh_coordinator.dart';
import 'package:heliolytics/app/modules/cloud_api/controllers/cloud_api_controller.dart';

const String cloudApiStoredUrl = 'https://api.heliolytics.app';
const String cloudApiStoredKey =
    'phone.000102030405060708090a0b0c0d0e0f101112131415161718191a1b1c1d1e1f';

/// The OpenPencil frames' values: the origin and a key whose mask is `phone.9f2c…`.
const String cloudApiOpenPencilKey =
    'phone.9f2c000000000000000000000000000000000000000000000000000000000000';

/// Registers the values mocktail needs for the controller's matchers.
void registerCloudApiFallbacks() {
  registerFallbackValue(ApiConfig.parse(cloudApiStoredUrl, cloudApiStoredKey));
  registerFallbackValue(() async {});
}

class MockApiConfigStorage extends Mock implements ApiConfigStorage {}

class MockApiService extends Mock implements ApiService {}

class MockHealthDataRefreshCoordinator extends Mock
    implements HealthDataRefreshCoordinator {}

/// One OpenPencil frame's worth of Cloud API state over mock services.
///
/// Build it, call [put], then pump the view. Async work (the load, the probe,
/// the save) finishes during the harness's `pumpAndSettle`.
class CloudApiFixture {
  CloudApiFixture._({
    this.state = CloudApiStateFixture.filled,
    String? url,
    String? key,
    String? storedUrl,
    String? storedKey,
  }) : url = url ?? cloudApiStoredUrl,
       key = key ?? cloudApiStoredKey,
       storedUrl = storedUrl ?? url ?? cloudApiStoredUrl,
       storedKey = storedKey ?? key ?? cloudApiStoredKey;

  /// The first load never answers.
  factory CloudApiFixture.loading() =>
      CloudApiFixture._(state: CloudApiStateFixture.loading);

  /// The first load fails.
  factory CloudApiFixture.loadFailed() =>
      CloudApiFixture._(state: CloudApiStateFixture.loadFailed);

  factory CloudApiFixture.filled({String? url, String? key}) =>
      CloudApiFixture._(
        url: url ?? cloudApiStoredUrl,
        key: key ?? cloudApiStoredKey,
      );

  /// A key the validator rejects.
  factory CloudApiFixture.keyInvalid() => CloudApiFixture._(
    state: CloudApiStateFixture.keyInvalid,
    key: 'phone.9f2czz',
  );

  /// An origin the validator rejects.
  factory CloudApiFixture.urlInvalid() => CloudApiFixture._(
    state: CloudApiStateFixture.urlInvalid,
    url: 'api.heliolytics.app',
  );

  /// The probe never answers.
  factory CloudApiFixture.testing({String? key}) =>
      CloudApiFixture._(state: CloudApiStateFixture.testing, key: key);

  factory CloudApiFixture.connected({String? key}) =>
      CloudApiFixture._(state: CloudApiStateFixture.connected, key: key);

  factory CloudApiFixture.testFailed({String? key}) =>
      CloudApiFixture._(state: CloudApiStateFixture.testFailed, key: key);

  /// A connected save that never finishes.
  factory CloudApiFixture.saving({String? key}) =>
      CloudApiFixture._(state: CloudApiStateFixture.saving, key: key);

  /// A connected save that finishes.
  factory CloudApiFixture.saved({String? key}) =>
      CloudApiFixture._(state: CloudApiStateFixture.saved, key: key);

  /// A save whose store throws.
  factory CloudApiFixture.saveFailed() =>
      CloudApiFixture._(state: CloudApiStateFixture.saveFailed);

  final CloudApiStateFixture state;
  final String url;
  final String key;
  final String storedUrl;
  final String storedKey;
  static const Duration probeTime = Duration(milliseconds: 128);

  final MockApiConfigStorage storage = MockApiConfigStorage();
  final MockApiService api = MockApiService();
  final MockHealthDataRefreshCoordinator refresh =
      MockHealthDataRefreshCoordinator();

  CloudApiController? _controller;
  bool _gateReads = false;

  /// The controller [put] registered.
  CloudApiController get controller => _controller!;

  CloudApiController put() {
    _stub();
    final controller = CloudApiController(
      storage: storage,
      api: api,
      refresh: refresh,
    );
    _controller = controller;
    Get.put(controller);
    if (state != CloudApiStateFixture.loading) {
      unawaited(controller.load().then((_) => _drive(controller)));
    }
    return controller;
  }

  void _drive(CloudApiController controller) {
    switch (state) {
      case CloudApiStateFixture.keyInvalid:
      case CloudApiStateFixture.urlInvalid:
        controller.test();
      case CloudApiStateFixture.testing:
      case CloudApiStateFixture.connected:
      case CloudApiStateFixture.testFailed:
        controller.test();
      case CloudApiStateFixture.saved:
        controller.test();
        controller.save();
      case CloudApiStateFixture.saving:
        controller.test();
        _gateReads = true;
        controller.save();
      case CloudApiStateFixture.saveFailed:
        controller.setUrl('https://api.heliolytics.dev');
        controller.save();
      case CloudApiStateFixture.loading:
      case CloudApiStateFixture.loadFailed:
      case CloudApiStateFixture.filled:
        break;
    }
  }

  void _stub() {
    when(() => storage.read(any())).thenAnswer((invocation) {
      if (state == CloudApiStateFixture.loading) {
        return Completer<String?>().future;
      }
      if (state == CloudApiStateFixture.loadFailed) {
        return Future<String?>.error(StateError('store unavailable'));
      }
      if (_gateReads) return Completer<String?>().future;
      final name = invocation.positionalArguments.first as String;
      return Future<String?>.value(
        name == apiBaseUrlStorageKey ? storedUrl : storedKey,
      );
    });
    when(() => api.probe(any())).thenAnswer(
      (_) => switch (state) {
        CloudApiStateFixture.testing => Completer<Duration>().future,
        CloudApiStateFixture.testFailed => Future<Duration>.error(
          StateError('probe failed'),
        ),
        CloudApiStateFixture.keyInvalid ||
        CloudApiStateFixture.urlInvalid ||
        CloudApiStateFixture.filled ||
        CloudApiStateFixture.loading ||
        CloudApiStateFixture.loadFailed => Future<Duration>.value(probeTime),
        _ => Future<Duration>.value(probeTime),
      },
    );
    when(
      () => refresh.replaceApiConfiguration(save: any(named: 'save')),
    ).thenAnswer((invocation) async {
      if (state == CloudApiStateFixture.saveFailed) {
        throw StateError('store unavailable');
      }
      final save = invocation.namedArguments[#save] as Future<void> Function();
      await save();
    });
    when(() => storage.save(any())).thenAnswer((_) async {});
  }
}

/// The state a [CloudApiFixture] drives the controller into.
enum CloudApiStateFixture {
  loading,
  loadFailed,
  filled,
  keyInvalid,
  urlInvalid,
  testing,
  connected,
  testFailed,
  saving,
  saved,
  saveFailed,
}
