import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart' hide Response;

import 'package:heliolytics/app/core/logging/app_logger.dart';
import 'package:heliolytics/app/data/models/user_profile.dart';
import 'package:heliolytics/app/data/models/user_profile_details.dart';
import 'package:heliolytics/app/data/services/api/api_exception.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';
import 'package:heliolytics/app/data/services/api/connectivity_state.dart';
import 'package:heliolytics/app/data/services/profile/user_profile_storage.dart';

/// Profile read and full-replacement write. The write throws on any non-204
/// outcome.
class ProfileService extends ApiService {
  ProfileService(
    super.config, {
    required UserProfileStorage phone,
    super.dio,
    super.policy,
    super.signer,
  }) : _phone = phone;

  final UserProfileStorage _phone;

  /// The upload already running, so a second call joins it instead of
  /// sending the profile twice.
  Future<void>? _uploading;

  static const String profilePath = '/api/profile';

  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// Fires after the server accepted a profile the owner edited. The startup
  /// upload of the phone copy is not an edit and does not fire it.
  Stream<void> get changes => _changes.stream;

  @override
  void onClose() {
    unawaited(_changes.close());
    super.onClose();
  }

  /// A profile read lets every caller reach the server: the newer of two
  /// replies decides whether the copy on screen is live or the phone's, so
  /// reads must not be merged.
  @override
  bool get shareReads => false;

  /// True while the profile on screen is the phone copy, because the last
  /// read could not reach the server. Any later live reply clears it.
  final RxBool showingPhoneCopy = false.obs;

  /// Moves on every read, so a slow earlier reply cannot set
  /// [showingPhoneCopy] over a newer one.
  int _reads = 0;

  /// The served profile and its settings fields. A live reply is
  /// authoritative: a 200 with every field null is an empty profile, and any
  /// other failure is rethrown. Only when the phone cannot reach the server
  /// does the profile saved on the phone stand in, and with no phone profile
  /// the network error is rethrown. A 404 or 405 is an error like any other.
  Future<UserProfileDetails> fetchProfile() async {
    final read = ++_reads;
    final Map<String, dynamic> data;
    try {
      data = await getJsonObject(profilePath);
    } on DioException catch (error) {
      if (!_networkFailure(error)) rethrow;
      final phone = await _phone.readProfile();
      if (phone == null) rethrow;
      if (read == _reads) {
        showingPhoneCopy.value = true;
        if (Get.isRegistered<ConnectivityState>()) {
          Get.find<ConnectivityState>().markPhoneCopy();
        }
      }
      return _phoneDetails(phone);
    }
    final details = parseModel(
      profilePath,
      () => UserProfileDetails.fromJson(data),
    );
    if (read == _reads) showingPhoneCopy.value = false;
    return details;
  }

  static bool _networkFailure(DioException error) =>
      error.response == null &&
      switch (error.type) {
        DioExceptionType.connectionError ||
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout => true,
        _ => false,
      };

  static UserProfileDetails _phoneDetails(UserProfile profile) =>
      UserProfileDetails(
        name: profile.name,
        birthDate: profile.birthDate,
        sex: profile.sex,
        heightCm: profile.heightCm,
        weightKg: profile.weightKg,
      );

  /// Sends the profile saved on the phone once per app start, since the
  /// phone copy is the newest. Every error is logged and swallowed.
  Future<void> uploadPhoneProfile() {
    final running = _uploading;
    if (running != null) return running;
    final upload = _upload();
    _uploading = upload;
    return upload.whenComplete(() => _uploading = null);
  }

  Future<void> _upload() async {
    try {
      final profile = await _phone.readProfile();
      if (profile == null) return;
      await submitProfile(profile, notify: false);
    } catch (error) {
      AppLogger.instance.log(
        'Phone profile upload failed',
        tag: 'profile',
        error: error,
      );
    }
  }

  Future<void> submitProfile(UserProfile profile, {bool notify = true}) async {
    final request = await buildJsonPut(profilePath, profile.toWireJson());
    final response = await send(request);
    if (response.statusCode == 204) {
      if (notify) _announceChange();
      return;
    }
    throw ApiException.forResponse(path: profilePath, response: response);
  }

  void _announceChange() {
    if (!_changes.isClosed) _changes.add(null);
  }

  /// Stores the three preference fields the Preferences screen edits, alone,
  /// so the other profile fields are untouched: `metric` or `imperial`,
  /// `24h` or `12h`, and `monday`, `sunday` or `saturday`. The write throws
  /// on any non-204 outcome for Retry to use.
  Future<void> submitPreferences({
    required String units,
    required String timeFormat,
    required String weekStart,
  }) async {
    final request = await buildJsonPut(profilePath, {
      'units': units,
      'timeFormat': timeFormat,
      'weekStart': weekStart,
    });
    final response = await send(request);
    if (response.statusCode == 204) {
      _announceChange();
      return;
    }
    throw ApiException.forResponse(path: profilePath, response: response);
  }

  /// Stores the sleep need the plan reads, alone, so the other profile fields
  /// are untouched. Null hands the need back to the age default. A 4xx throws
  /// with the server code and message.
  Future<void> submitSleepNeed(int? sleepNeedMin) async {
    final request = await buildJsonPut(profilePath, {
      'sleepNeedMin': sleepNeedMin,
    });
    final response = await send(request);
    if (response.statusCode == 204) {
      _announceChange();
      return;
    }
    throw ApiException.forResponse(path: profilePath, response: response);
  }

  /// Stores the four Profile extras fields, alone, so the other profile
  /// fields are untouched: the activity level, the beta blocker and pregnant
  /// flags, and the sleep need. A null activity level clears the choice and a
  /// null sleep need hands the need back to the age default. A 4xx throws
  /// with the server code and message.
  Future<void> submitProfileExtras({
    required String? activityLevel,
    required bool onBetaBlockers,
    required bool pregnant,
    required int? sleepNeedMin,
  }) async {
    final request = await buildJsonPut(profilePath, {
      'activityLevel': activityLevel,
      'onBetaBlockers': onBetaBlockers,
      'pregnant': pregnant,
      'sleepNeedMin': sleepNeedMin,
    });
    final response = await send(request);
    if (response.statusCode == 204) {
      _announceChange();
      return;
    }
    throw ApiException.forResponse(path: profilePath, response: response);
  }
}
