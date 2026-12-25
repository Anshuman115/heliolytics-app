import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/hr_zones.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/health/hr_zones_service.dart';
import 'package:heliolytics/data/services/profile/display_prefs_service.dart';
import 'package:heliolytics/data/services/profile/profile_service.dart';

/// The Settings hub states OpenPencil draws, in priority order.
enum SettingsHubPageState { loading, offline, warning, list }

/// You & settings › Settings hub: the five area rows.
///
/// The Preferences row reads the profile, and only that read can need a fix.
/// The Help row is static.
class SettingsHubController extends GetxController {
  SettingsHubController({
    required ProfileService profile,
    required AppVersionService version,
    required ConnectivityState connectivity,
    required DisplayPrefsService display,
    required HrZonesService hrZones,
  }) : _profileService = profile,
       _version = version,
       _connectivity = connectivity,
       _display = display,
       _hrZones = hrZones;

  final ProfileService _profileService;
  final AppVersionService _version;
  final ConnectivityState _connectivity;
  final DisplayPrefsService _display;
  final HrZonesService _hrZones;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<HrZoneProfile> hrZones = Rxn<HrZoneProfile>();

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the profile behind the Preferences row and the heart-rate zones. A
  /// saved copy served after a network failure keeps the row's labels and marks the page offline.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    final zonesRead = _loadHrZones();
    Object? error;
    try {
      await _profileService.fetchProfile();
    } catch (caught) {
      error = caught;
    }
    await zonesRead;
    if (error != null) {
      status.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Settings hub load failed',
        tag: 'settings',
        error: error,
      );
      return;
    }
    status.value = LoadStatus.ready;
  }

  /// Reads the heart-rate zones profile behind the Heart-rate zones row from
  /// the one provider. A failure leaves the row without a summary.
  Future<void> _loadHrZones() async {
    try {
      hrZones.value = await _hrZones.resolve();
    } catch (error) {
      AppLogger.instance.log(
        'Settings hub heart-rate zones read failed',
        tag: 'settings',
        error: error,
      );
    }
  }

  /// The page state OpenPencil names, in a fixed priority order: the load, then the
  /// saved copy, then a failed Preferences read, then the usual list.
  SettingsHubPageState get pageState {
    if (status.value == LoadStatus.loading) {
      return SettingsHubPageState.loading;
    }
    if (offline) return SettingsHubPageState.offline;
    if (preferencesFailed) return SettingsHubPageState.warning;
    return SettingsHubPageState.list;
  }

  /// The phone is showing saved labels after a network failure.
  bool get offline => _connectivity.offline.value;

  /// True when the profile read failed, which is the Preferences row failing.
  bool get preferencesFailed => status.value == LoadStatus.failed;

  /// The installed version the About row draws, such as `1.0.2`.
  String get version => _version.version.value;

  /// The Preferences row's values, for the view's summary line: the choices
  /// the app applies, so a save on Preferences shows here at once.
  String get units => _display.units.value.wireName;

  String get timeFormat => _display.hour24.value ? '24h' : '12h';

  String get weekStart => _display.weekStart.value.wireName;
}
