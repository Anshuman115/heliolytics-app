import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/app/core/controllers/load_status.dart';
import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/app/app_version_service.dart';
import 'package:heliolytics/app/data/services/profile/profile_service.dart';

/// The Settings hub states Pen draws, in priority order.
enum SettingsHubPageState { loading, offline, warning, list }

/// You & settings › Settings hub: the four area rows and the number that
/// need fixing.
///
/// Only the Preferences row can fail today: its label comes from the profile
/// read. The Data row's backup status (ticket 065) and the About row's update
/// status (ticket 066) join [fixCount] through [additionalFixes]. The Help
/// row is static and never counts.
class SettingsHubController extends GetxController {
  SettingsHubController({
    required ProfileService profile,
    required AppVersionService version,
    required ConnectivityState connectivity,
    int additionalFixes = 0,
  }) : _profileService = profile,
       _version = version,
       _connectivity = connectivity,
       _additionalFixes = additionalFixes;

  final ProfileService _profileService;
  final AppVersionService _version;
  final ConnectivityState _connectivity;
  final int _additionalFixes;

  final Rx<LoadStatus> status = LoadStatus.loading.obs;
  final Rxn<UserProfileDetails> profile = Rxn<UserProfileDetails>();

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the profile behind the Preferences row. A saved copy served after
  /// a network failure keeps the row's labels and marks the page offline.
  Future<void> load() async {
    status.value = LoadStatus.loading;
    try {
      profile.value = await _profileService.fetchProfile();
      status.value = LoadStatus.ready;
    } on ApiException catch (error) {
      status.value = error.type == ApiFailureType.notConfigured
          ? LoadStatus.notConfigured
          : LoadStatus.failed;
      AppLogger.instance.log(
        'Settings hub load failed',
        tag: 'settings',
        error: error,
      );
    } catch (error) {
      status.value = LoadStatus.failed;
      AppLogger.instance.log(
        'Settings hub load failed',
        tag: 'settings',
        error: error,
      );
    }
  }

  /// The page state Pen names, in a fixed priority order: the load, then the
  /// saved copy, then the count of failing rows, then the usual list.
  SettingsHubPageState get pageState {
    if (status.value == LoadStatus.loading) {
      return SettingsHubPageState.loading;
    }
    if (offline) return SettingsHubPageState.offline;
    if (fixCount > 0) return SettingsHubPageState.warning;
    return SettingsHubPageState.list;
  }

  /// The phone is showing saved labels after a network failure.
  bool get offline => _connectivity.offline.value;

  /// True when the profile read failed, which is the Preferences row failing.
  bool get preferencesFailed =>
      status.value == LoadStatus.failed ||
      status.value == LoadStatus.notConfigured;

  /// The rows that need fixing: the Preferences row plus the rows wired by
  /// later tickets.
  int get fixCount => (preferencesFailed ? 1 : 0) + _additionalFixes;

  /// The fixes the rows wired by later tickets report; the Data row draws
  /// Pen's warning treatment while one is pending.
  int get additionalFixes => _additionalFixes;

  /// The installed version the About row draws, such as `1.0.2`.
  String get version => _version.version.value;

  /// The Preferences row's stored values, for the view's summary line.
  String? get units => profile.value?.units;

  String? get timeFormat => profile.value?.timeFormat;

  String? get weekStart => profile.value?.weekStart;
}
