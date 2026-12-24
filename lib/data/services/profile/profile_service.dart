import 'dart:async';

import 'package:dio/dio.dart';
import 'package:get/get.dart' hide Response;

import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/user_profile.dart';
import 'package:heliolytics/data/models/user_profile_details.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/api_service.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';
import 'package:heliolytics/data/services/profile/user_profile_storage.dart';

/// Profile read and full-replacement write. The write throws on any non-204
/// outcome.
class ProfileService extends ApiService {
  ProfileService(
    super.server, {
    required UserProfileStorage phone,
    super.dio,
    super.policy,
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

  /// The served profile and its settings fields. An edit still owed to the
  /// server is sent first and, until accepted, shown over the served values.
  /// Otherwise a live reply is authoritative: a 200 with every field null is an empty profile, and any
  /// other failure is rethrown. Only when the phone cannot reach the server
  /// does the profile saved on the phone stand in, and with no phone profile
  /// the network error is rethrown. A 404 or 405 is an error like any other.
  Future<UserProfileDetails> fetchProfile() async {
    final read = ++_reads;
    if (_phone.readOwed().isNotEmpty) await uploadPhoneProfile();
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
      () => UserProfileDetails.fromJson(_withOwed(data)),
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

  /// [served] under the edits it has not accepted yet.
  Map<String, dynamic> _withOwed(Map<String, dynamic> served) {
    final owed = _phone.readOwed();
    if (owed.isEmpty) return served;
    return {
      ...served,
      ...owed,
      // An owed sleep need is the owner's own choice; null is the default.
      if (owed.containsKey('sleepNeedMin'))
        'sleepNeedSource': owed['sleepNeedMin'] == null ? null : 'profile',
    };
  }

  /// The profile the server holds, with any owed edit over it, or null when
  /// both hold none of the fields the phone copy carries. The phone copy never
  /// stands in.
  Future<UserProfile?> serverProfile() async =>
      _personal(_withOwed(await getJsonObject(profilePath)));

  UserProfile? _personal(Map<String, dynamic> data) {
    final details = parseModel(
      profilePath,
      () => UserProfileDetails.fromJson(data),
    );
    final profile = UserProfile(
      name: details.name,
      birthDate: details.birthDate,
      sex: details.sex,
      heightCm: details.heightCm,
      weightKg: details.weightKg,
    );
    return profile.toWireJson().values.every((value) => value == null)
        ? null
        : profile;
  }

  /// Sends what the server is owed: the edits it never accepted, and the whole
  /// phone copy when it holds no profile. Without an owed edit a server
  /// profile wins, so an old phone copy never replaces it. Every error is
  /// logged and swallowed, and what was owed stays owed.
  Future<void> uploadPhoneProfile() {
    final running = _uploading;
    if (running != null) return running;
    final upload = _upload();
    _uploading = upload;
    return upload.whenComplete(() => _uploading = null);
  }

  Future<void> _upload() async {
    try {
      final owed = _phone.readOwed();
      final phone = await _phone.readProfile();
      if (owed.isEmpty && phone == null) return;
      final whole =
          phone != null && _personal(await getJsonObject(profilePath)) == null;
      if (!whole && owed.isEmpty) return;
      await _put({if (whole) ...phone.toWireJson(), ...owed});
      await _phone.settle(owed);
    } catch (error) {
      AppLogger.instance.log(
        'Phone profile upload failed',
        tag: 'profile',
        error: error,
      );
    }
  }

  Future<void> _put(Map<String, dynamic> fields) async {
    final request = await buildJsonPut(profilePath, fields);
    final response = await send(request);
    if (response.statusCode != 204) {
      throw ApiException.forResponse(path: profilePath, response: response);
    }
  }

  /// Sends the personal fields. The [edited] ones, all of them when null, are
  /// the owner's own and stay owed until the server accepts them.
  Future<void> submitProfile(UserProfile profile, {Set<String>? edited}) async {
    final fields = profile.toWireJson();
    await _phone.owe({
      for (final key in edited ?? fields.keys) key: fields[key],
    });
    await _put(fields);
    await _phone.settle(fields);
    _announceChange();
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
    await _put({
      'units': units,
      'timeFormat': timeFormat,
      'weekStart': weekStart,
    });
    _announceChange();
  }

  /// Stores the sleep need the plan reads, alone, so the other profile fields
  /// are untouched. Null hands the need back to the age default. A 4xx throws
  /// with the server code and message.
  Future<void> submitSleepNeed(int? sleepNeedMin) async {
    await _put({'sleepNeedMin': sleepNeedMin});
    // A newer need replaces one still owed.
    final owed = _phone.readOwed();
    if (owed.containsKey('sleepNeedMin')) {
      await _phone.settle({'sleepNeedMin': owed['sleepNeedMin']});
    }
    _announceChange();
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
    final fields = <String, dynamic>{
      'activityLevel': activityLevel,
      'onBetaBlockers': onBetaBlockers,
      'pregnant': pregnant,
      'sleepNeedMin': sleepNeedMin,
    };
    await _phone.owe(fields);
    try {
      await _put(fields);
    } on ApiException catch (error) {
      // The page shows why it was refused and keeps no copy of these fields,
      // so there is nothing left to send later.
      if (error.type == ApiFailureType.clientError) await _phone.settle(fields);
      rethrow;
    }
    await _phone.settle(fields);
    _announceChange();
  }
}
