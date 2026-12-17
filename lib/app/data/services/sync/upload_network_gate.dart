import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:get/get.dart';

import 'package:heliolytics/app/data/services/storage/upload_preferences_storage.dart';

/// How the phone reaches the internet right now.
enum UploadConnection { wifi, mobile }

/// Why an upload is held on the phone instead of sent.
enum UploadHold {
  /// Wi-Fi only is on and the phone is on mobile data.
  waitingForWifi,

  /// Upload after sync is off, so the sync keeps what it fetched.
  afterSyncOff,
}

/// The one place that decides whether an upload may go now: the two upload
/// choices against the connection the phone has. The sync orchestrator asks
/// it; the Upload queue page reads [connection] and the choices from it.
///
/// Connectivity comes from `connectivity_plus`. Only a connection that is
/// mobile data with no Wi-Fi or Ethernet holds an upload; no connection at
/// all is the offline state, which the upload itself reports.
class UploadNetworkGate extends GetxService {
  UploadNetworkGate({
    required UploadPreferencesStorage preferences,
    Future<List<ConnectivityResult>> Function()? check,
    Stream<List<ConnectivityResult>>? changes,
  }) : _preferences = preferences,
       _check = check ?? Connectivity().checkConnectivity,
       _changes = changes ?? Connectivity().onConnectivityChanged;

  final UploadPreferencesStorage _preferences;
  final Future<List<ConnectivityResult>> Function() _check;
  final Stream<List<ConnectivityResult>> _changes;

  StreamSubscription<List<ConnectivityResult>>? _subscription;

  /// The connection the phone has now; null when it has none or before the
  /// first read.
  final Rxn<UploadConnection> connection = Rxn<UploadConnection>();

  /// Wi-Fi only, as saved.
  RxBool get wifiOnly => _preferences.wifiOnly;

  /// Upload after sync, as saved.
  RxBool get afterSync => _preferences.afterSync;

  @override
  void onInit() {
    super.onInit();
    _subscription = _changes.listen(_apply);
  }

  /// True when the phone reported no connection at all at the last read.
  bool get offline => _offline;
  bool _offline = false;

  void _apply(List<ConnectivityResult> results) {
    connection.value = _kind(results);
    _offline = results.every((r) => r == ConnectivityResult.none);
  }

  /// Reads the connection again and returns it.
  Future<UploadConnection?> refresh() async {
    _apply(await _check());
    return connection.value;
  }

  /// Reads the connection again; true when the phone has none at all.
  Future<bool> isOffline() async {
    await refresh();
    return _offline;
  }

  /// True while Wi-Fi only is on and the phone is on mobile data. This is
  /// the only hold an explicit Upload now obeys; the owner can lift it once.
  Future<bool> wifiOnlyHolds() async =>
      wifiOnly.value && await refresh() == UploadConnection.mobile;

  /// Why an automatic upload must wait now; null when it may go.
  Future<UploadHold?> automaticHold() async {
    if (await wifiOnlyHolds()) return UploadHold.waitingForWifi;
    if (!afterSync.value) return UploadHold.afterSyncOff;
    return null;
  }

  static UploadConnection? _kind(List<ConnectivityResult> results) {
    if (results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet)) {
      return UploadConnection.wifi;
    }
    if (results.contains(ConnectivityResult.mobile)) {
      return UploadConnection.mobile;
    }
    return null;
  }

  @override
  void onClose() {
    unawaited(_subscription?.cancel());
    super.onClose();
  }
}
