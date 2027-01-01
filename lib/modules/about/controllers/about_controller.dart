import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/controllers/load_status.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/services/app/release_service.dart';
import 'package:heliolytics/data/services/app/app_version_service.dart';
import 'package:heliolytics/data/services/app/usage_service.dart';
import 'package:heliolytics/data/services/strap/auth/auth_key_storage.dart';

/// The About states OpenPencil draws, named after its frame.
///
/// OpenPencil draws one state, `00-about`. The page also carries a loading state,
/// shown while the strap name is still being read, and a missing-version
/// state, shown when the installed version is missing. They keep the page
/// from drawing placeholder figures.
enum AboutPageState {
  /// The strap name read is still running.
  loading,

  /// No installed version is known, so the version figures stay hidden.
  noVersion,

  /// The installed version and the strap name are ready.
  about,
}

/// You and settings, About: the app version, the platform and the paired
/// strap, with the way into Updates.
///
/// The version and build come from [AppVersionService], which the app
/// already reads at startup from package metadata. The strap name comes
/// from [AuthKeyStorage], which setup saved when the strap was picked. The
/// platform word is the phone's operating system, passed in by the binding.
///
/// Holds numbers and rules only. The view formats the figures and owns the
/// fixed words.
class AboutController extends GetxController {
  AboutController({
    required AppVersionService version,
    required ReleaseService releases,
    required AuthKeyStorage auth,
    required UsageService usage,
    required String platform,
  }) : _version = version,
       _releases = releases,
       _auth = auth,
       _usage = usage,
       _platform = platform;

  final AppVersionService _version;
  final ReleaseService _releases;
  final AuthKeyStorage _auth;
  final UsageService _usage;
  final String _platform;

  /// How the strap name read stands.
  final Rx<LoadStatus> status = LoadStatus.loading.obs;

  /// The saved strap name, or null before it is read or when none was saved.
  final RxnString strapName = RxnString();

  int _loadGeneration = 0;

  /// The one state OpenPencil draws, from the read's standing.
  ///
  /// Priority: loading while the strap name read runs, then no-version
  /// when the installed version is missing, then the about frame.
  AboutPageState get pageState {
    if (status.value == LoadStatus.loading) return AboutPageState.loading;
    if (_version.version.value.isEmpty) {
      return AboutPageState.noVersion;
    }
    return AboutPageState.about;
  }

  /// Whether this build sends usage counts, so the switch has a job.
  bool get canShareUsage => _usage.available;

  /// Whether the user lets the app send usage counts.
  bool get sharesUsage => _usage.shared.value;

  Future<void> setSharesUsage(bool value) => _usage.setShared(value);

  /// The newer release's version, or null.
  String? get availableVersion => _releases.availableVersion;

  /// The installed version, such as `1.0.2`; empty before the read lands.
  String get version => _version.version.value;

  /// The installed build number, such as `3`; empty before the read lands.
  String get buildNumber => _version.buildNumber.value;

  /// The platform word the row draws, such as `Android`.
  String get platform => _platform;

  /// The saved strap name the row draws, trimmed; empty when none was saved.
  String get strapLabel {
    final name = strapName.value?.trim() ?? '';
    if (name.isEmpty) return '';
    final tail = strapTail;
    if (tail == null) return name;
    return '$name ..$tail';
  }

  /// The last four digits of the saved strap MAC, or null when no MAC is
  /// saved. The strap name the phone saved has no MAC tail, so the row
  /// joins the two the way the Session card in Diagnostics draws it.
  String? get strapTail {
    // The MAC is read alongside the name in load(); null until then.
    return _macTail;
  }

  String? _macTail;

  @override
  void onInit() {
    super.onInit();
    unawaited(load());
  }

  /// Reads the saved strap name and MAC tail.
  ///
  /// A failed read logs and leaves the name empty: the row draws no strap
  /// name instead of a wrong one. A second call supersedes the first, so a
  /// stale reply never replaces the newer one.
  Future<void> load() async {
    final generation = ++_loadGeneration;
    status.value = LoadStatus.loading;
    try {
      final name = await _auth.readName();
      if (generation != _loadGeneration) return;
      final mac = await _auth.readMac();
      if (generation != _loadGeneration) return;
      strapName.value = name;
      _macTail = _tailOf(mac);
      status.value = LoadStatus.ready;
    } catch (error) {
      if (generation != _loadGeneration) return;
      AppLogger.instance.log(
        'About strap read failed',
        tag: 'about',
        error: error,
      );
      strapName.value = null;
      _macTail = null;
      status.value = LoadStatus.failed;
    }
  }

  /// The last four digits of [mac] without colons, or null when the MAC is
  /// missing or too short to carry a tail.
  static String? _tailOf(String? mac) {
    if (mac == null) return null;
    final digits = mac.replaceAll(':', '');
    if (digits.length < 4) return null;
    return digits.substring(digits.length - 4);
  }
}
